import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';
import 'package:hatbodol/Services/StorageService.dart';
import 'package:hatbodol/core/utils/app_error.dart';
import 'package:hatbodol/core/utils/app_snackbar.dart';
import 'package:image_picker/image_picker.dart';

import '../models/chat_models.dart';

/// রিপোর্টের একটি কারণ: value সার্ভারে যায়, label ইউজার দেখে
class _Reason {
  final String value;
  final String label;
  const _Reason(this.value, this.label);
}

class ChatController extends GetxController {
  final _api = Get.find<ApiServices>();
  final _picker = ImagePicker();

  final inputCtrl = TextEditingController();
  final scrollCtrl = ScrollController();

  final conversation = Rxn<Conversation>();
  final messages = <ChatMessage>[].obs;
  final safetyNotice =
      'নিরাপত্তার জন্য দেখা না করে অগ্রিম টাকা পাঠাবেন না।'.obs;
  final isBlocked = false.obs;
  final isLoading = false.obs;
  final isSending = false.obs;
  final errorMessage = ''.obs;

  /// শুরুতে ডিফল্ট, সার্ভার থেকে আসলে বদলে যায়
  final quickReplies =
      <String>['এখনো আছে?', 'দাম কমবে?', 'কোথায় পাবো?'].obs;

  int? _id;
  Timer? _timer;
  bool _polling = false;
  List<_Reason> _reasons = [];

  Map<String, String> get _auth =>
      {'Authorization': 'Bearer ${StorageService.accessToken}'};

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args is Map) _id = (args['conversation_id'] as num?)?.toInt();
    load();
    _loadQuickReplies();
  }

  /// দিন আলাদা করার লেবেলসহ মেসেজের তালিকা (Obx এর ভেতর থেকে ডাকতে হবে)
  List<Object> get entries {
    final list = messages.toList();
    final out = <Object>[];
    DateTime? lastDay;
    for (final m in list) {
      final d = m.createdAt.toLocal();
      final day = DateTime(d.year, d.month, d.day);
      if (lastDay == null || day != lastDay) {
        out.add(chatDayLabel(d));
        lastDay = day;
      }
      out.add(m);
    }
    return out;
  }

  // ─── লোড ও নতুন মেসেজ আনা ───
  Future<void> load() async {
    final id = _id;
    if (id == null || id == 0) {
      errorMessage.value = 'চ্যাটটি খুঁজে পাওয়া যায়নি';
      return;
    }
    if (isLoading.value) return;

    isLoading.value = true;
    errorMessage.value = '';
    try {
      final res = await _api.get('/chat/conversations/$id/messages/',
          headers: _auth) as Map<String, dynamic>;
      _applyHeader(res);
      messages.assignAll(_parseMessages(res['messages']));
      _jumpToEnd();
      _startPolling();
    } catch (e) {
      final code = _statusOf(e);
      if (code == 401) {
        _sessionExpired();
      } else if (code == 404) {
        errorMessage.value = 'চ্যাটটি খুঁজে পাওয়া যায়নি';
      } else {
        errorMessage.value =
            apiErrorMessage(e, fallback: 'মেসেজ লোড করা যায়নি');
      }
    } finally {
      isLoading.value = false;
    }
  }

  void _applyHeader(Map<String, dynamic> res) {
    if (res['conversation'] is Map) {
      conversation.value = Conversation.fromJson(
        Map<String, dynamic>.from(res['conversation'] as Map),
      );
    }
    final notice = (res['safety_notice'] ?? '').toString();
    if (notice.isNotEmpty) safetyNotice.value = notice;
    isBlocked.value = res['is_blocked'] == true;
  }

  List<ChatMessage> _parseMessages(dynamic raw) {
    final list = ((raw as List?) ?? [])
        .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    list.sort((a, b) => a.id.compareTo(b.id));
    return list;
  }

  void _startPolling() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _poll());
  }

  /// শেষ মেসেজের পরের নতুন মেসেজ আনে
  Future<void> _poll() async {
    final id = _id;
    if (id == null || _polling || isLoading.value) return;
    _polling = true;
    try {
      final lastId = messages.isEmpty ? 0 : messages.last.id;
      final res = await _api.get(
        '/chat/conversations/$id/messages/?after=$lastId',
        headers: _auth,
      ) as Map<String, dynamic>;
      _applyHeader(res);
      final fresh = _parseMessages(res['messages']);
      if (fresh.isNotEmpty) {
        final nearBottom = _nearBottom();
        _append(fresh);
        if (nearBottom) _scrollToEnd();
      }
    } catch (e) {
      if (_statusOf(e) == 401) _sessionExpired();
      // বাকি error নীরবে বাদ, পরের বার আবার চেষ্টা হবে
    } finally {
      _polling = false;
    }
  }

  /// যেগুলো আগে নেই শুধু সেগুলো যোগ করে (পাঠানো মেসেজ আবার এলে দুবার দেখায় না)
  void _append(List<ChatMessage> items) {
    final known = messages.map((m) => m.id).toSet();
    final fresh = items.where((m) => !known.contains(m.id)).toList();
    if (fresh.isNotEmpty) messages.addAll(fresh);
  }

  Future<void> _loadQuickReplies() async {
    try {
      final res = await _api.get('/chat/quick-replies/', headers: _auth);
      final list = (((res as Map)['replies'] as List?) ?? [])
          .map((e) => e.toString())
          .where((e) => e.trim().isNotEmpty)
          .toList();
      if (list.isNotEmpty) quickReplies.assignAll(list);
    } catch (_) {
      // ডিফল্ট উত্তর দিয়েই চলবে
    }
  }

  // ─── পাঠানো ───
  /// preset দিলে সেটাই পাঠায় (কুইক রিপ্লাই), না দিলে ইনপুট বক্সের লেখা
  Future<void> send([String? preset]) async {
    final id = _id;
    if (id == null || isSending.value || isBlocked.value) return;
    final text = (preset ?? inputCtrl.text).trim();
    if (text.isEmpty) return;

    isSending.value = true;
    try {
      final res = await _api.post(
        '/chat/conversations/$id/messages/',
        headers: _auth,
        body: {'text': text},
      ) as Map<String, dynamic>;
      _append([ChatMessage.fromJson(res)]);
      if (preset == null) inputCtrl.clear();
      _scrollToEnd();
    } catch (e) {
      _showApiError(e, 'মেসেজ পাঠানো যায়নি, আবার চেষ্টা করুন');
    } finally {
      isSending.value = false;
    }
  }

  Future<void> sendImage() async {
    final id = _id;
    if (id == null || isSending.value || isBlocked.value) return;

    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      showError('ছবি নেওয়া যায়নি, আবার চেষ্টা করুন');
      return;
    }
    if (picked == null) return;

    isSending.value = true;
    try {
      // ⚠️ ছবির field এর নাম "image" ধরেছি
      final res = await _api.postMultipart(
        '/chat/conversations/$id/messages/',
        headers: _auth,
        fileField: 'image',
        filePath: picked.path,
      ) as Map<String, dynamic>;
      _append([ChatMessage.fromJson(res)]);
      _scrollToEnd();
    } catch (e) {
      _showApiError(e, 'ছবি পাঠানো যায়নি, আবার চেষ্টা করুন');
    } finally {
      isSending.value = false;
    }
  }

  // ─── মেনু: রিপোর্ট, ব্লক, আনব্লক ───
  void onMenu(String value) {
    if (value == 'report') {
      _chooseReport();
    } else if (value == 'block') {
      _confirmBlock();
    } else if (value == 'unblock') {
      _unblock();
    }
  }

  Future<void> _loadReasons() async {
    try {
      final res =
      await _api.get('/products/report-reasons/', headers: _auth);
      _reasons = ((res as List?) ?? [])
          .map((e) {
        final m = e as Map;
        return _Reason('${m['value'] ?? ''}', '${m['label'] ?? ''}');
      })
          .where((r) => r.value.isNotEmpty && r.label.isNotEmpty)
          .toList();
    } catch (_) {}
    if (_reasons.isEmpty) {
      _reasons = const [
        _Reason('fake', 'ভুয়া পোস্ট'),
        _Reason('fraud', 'প্রতারণা'),
        _Reason('inappropriate', 'আপত্তিকর কনটেন্ট'),
        _Reason('other', 'অন্যান্য'),
      ];
    }
  }

  /// চ্যাটের পণ্যটি রিপোর্ট করে (রিপোর্ট পণ্যের ওপর যায়)
  Future<void> _chooseReport() async {
    final c = conversation.value;
    if (c == null) return;
    if (_reasons.isEmpty) await _loadReasons();

    final picked = await Get.dialog<_Reason>(
      SimpleDialog(
        backgroundColor: Colors.white,
        title: const Text('পণ্যটি কেন রিপোর্ট করছেন?'),
        children: [
          for (final r in _reasons)
            SimpleDialogOption(
              onPressed: () => Get.back(result: r),
              child: Text(r.label),
            ),
        ],
      ),
    );
    if (picked == null) return;

    try {
      await _api.post(
        '/products/${c.product.id}/report/',
        headers: _auth,
        body: {'reason': picked.value},
      );
      showSuccess('আপনার রিপোর্ট পাঠানো হয়েছে। ধন্যবাদ');
    } catch (e) {
      _showApiError(e, 'রিপোর্ট পাঠানো যায়নি, আবার চেষ্টা করুন');
    }
  }

  void _confirmBlock() {
    final c = conversation.value;
    if (c == null) return;
    Get.dialog(
      AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('ব্লক করবেন?'),
        content: Text(
          '${c.otherUser.name} কে ব্লক করলে আর মেসেজ চালাচালি করা যাবে না। '
              'পরে চাইলে আনব্লক করা যাবে।',
        ),
        actions: [
          TextButton(onPressed: Get.back, child: const Text('না')),
          TextButton(
            onPressed: () {
              Get.back();
              _block(c.otherUser);
            },
            child: const Text('ব্লক করুন'),
          ),
        ],
      ),
    );
  }

  Future<void> _block(ChatUser u) async {
    try {
      await _api.post('/products/block/${u.id}/', headers: _auth);
      Get.back(); // চ্যাট থেকে বেরিয়ে যাই
      Get.snackbar(
        'ব্লক করা হয়েছে',
        '${u.name} কে ব্লক করা হয়েছে',
        duration: const Duration(seconds: 6),
        mainButton: TextButton(
          onPressed: () => _unblockUser(u.id),
          child: const Text('আনব্লক'),
        ),
      );
    } catch (e) {
      _showApiError(e, 'ব্লক করা যায়নি, আবার চেষ্টা করুন');
    }
  }

  Future<void> _unblock() async {
    final c = conversation.value;
    if (c == null) return;
    await _unblockUser(c.otherUser.id);
    await _poll(); // সার্ভারের আসল অবস্থা (is_blocked) আনে
  }

  Future<void> _unblockUser(int userId) async {
    try {
      await _api.delete('/products/block/$userId/', headers: _auth);
      showSuccess('আনব্লক করা হয়েছে');
    } catch (e) {
      _showApiError(e, 'আনব্লক করা যায়নি');
    }
  }

  // ─── স্ক্রল ───
  bool _nearBottom() =>
      scrollCtrl.hasClients &&
          scrollCtrl.position.maxScrollExtent - scrollCtrl.position.pixels < 200;

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollCtrl.hasClients) {
        scrollCtrl.animateTo(
          scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// প্রথমবার লোডে সরাসরি শেষে নেয়। মেসেজের উচ্চতা ভিন্ন হওয়ায় দুই ধাপে
  void _jumpToEnd() {
    void jump() {
      if (scrollCtrl.hasClients) {
        scrollCtrl.jumpTo(scrollCtrl.position.maxScrollExtent);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      jump();
      WidgetsBinding.instance.addPostFrameCallback((_) => jump());
    });
  }

  // ─── error ───
  int? _statusOf(Object e) {
    try {
      return (e as dynamic).statusCode as int?;
    } catch (_) {
      return null;
    }
  }

  void _sessionExpired() {
    StorageService.clearToken();
    Get.offAllNamed('/sign-in');
    showError('Session expired. Please sign in again.');
  }

  void _showApiError(Object e, String fallback) {
    if (_statusOf(e) == 401) {
      _sessionExpired();
    } else {
      showError(apiErrorMessage(e, fallback: fallback));
    }
  }

  @override
  void onClose() {
    _timer?.cancel();
    inputCtrl.dispose();
    scrollCtrl.dispose();
    super.onClose();
  }
}