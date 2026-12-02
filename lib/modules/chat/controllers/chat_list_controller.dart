import 'dart:async';

import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';
import 'package:hatbodol/Services/StorageService.dart';
import 'package:hatbodol/core/utils/app_error.dart';
import 'package:hatbodol/core/utils/app_snackbar.dart';

import '../models/chat_models.dart';

class ChatListController extends GetxController {
  final _api = Get.find<ApiServices>();

  final tabs = const ['সব', 'কেনা', 'বেচা'];
  static const _tabKeys = ['all', 'buying', 'selling'];
  final tabIndex = 0.obs;

  final chats = <Conversation>[].obs;
  final isLoading = false.obs;
  final errorMessage = ''.obs;

  Timer? _timer;

  Map<String, String> get _auth =>
      {'Authorization': 'Bearer ${StorageService.accessToken}'};

  @override
  void onInit() {
    super.onInit();
    fetch();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 10),
          (_) => fetch(silent: true),
    );
  }

  void changeTab(int i) {
    if (tabIndex.value == i) return;
    tabIndex.value = i;
    chats.clear(); // অন্য ট্যাবের তালিকা যেন না দেখায়
    fetch();
  }

  /// silent = true হলে লোডিং বা error দেখায় না (ঘুরে ঘুরে নতুন তথ্য আনার সময়)
  Future<void> fetch({bool silent = false}) async {
    final tab = _tabKeys[tabIndex.value];
    if (!silent) {
      isLoading.value = true;
      errorMessage.value = '';
    }
    try {
      final res = await _api.get('/chat/conversations/?tab=$tab',
          headers: _auth) as Map<String, dynamic>;
      if (tab != _tabKeys[tabIndex.value]) return; // এর মধ্যে ট্যাব বদলে গেছে
      chats.assignAll(
        ((res['results'] as List?) ?? [])
            .map((e) => Conversation.fromJson(e as Map<String, dynamic>)),
      );
    } catch (e) {
      if (_statusOf(e) == 401) {
        _sessionExpired();
      } else if (!silent) {
        errorMessage.value =
            apiErrorMessage(e, fallback: 'মেসেজ লোড করা যায়নি');
      }
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  /// চ্যাট খোলে। ফিরে এলে পড়া-না-পড়া মেলাতে তালিকা নতুন করে আনে
  Future<void> open(Conversation c) async {
    _timer?.cancel();
    await Get.toNamed('/chat', arguments: {'conversation_id': c.id});
    if (isClosed) return;
    fetch(silent: true);
    _startTimer();
  }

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

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }
}