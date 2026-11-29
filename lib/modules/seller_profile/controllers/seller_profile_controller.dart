import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';
import 'package:hatbodol/Services/StorageService.dart';
import 'package:hatbodol/core/utils/app_error.dart';
import 'package:hatbodol/core/utils/app_snackbar.dart';
import 'package:hatbodol/core/utils/bn_number.dart';
import 'package:hatbodol/modules/home/controllers/home_controller.dart';
import 'package:hatbodol/modules/home/models/product_model.dart';
import 'package:hatbodol/modules/profile/views/saved_products.dart';

/// বিক্রেতার তথ্য (/products/sellers/{id}/ থেকে)
class SellerProfile {
  final int id;
  final String name;
  final String photo;
  final String area;
  final bool phoneVerified;
  final DateTime? joinedAt;
  final int productsCount;
  final bool isBlockedByMe;

  const SellerProfile({
    this.id = 0,
    this.name = '',
    this.photo = '',
    this.area = '',
    this.phoneVerified = false,
    this.joinedAt,
    this.productsCount = 0,
    this.isBlockedByMe = false,
  });

  factory SellerProfile.fromJson(Map<String, dynamic> j) => SellerProfile(
    id: (j['id'] as num?)?.toInt() ?? 0,
    name: (j['name'] ?? '').toString(),
    photo: (j['photo'] ?? '').toString(),
    area: (j['area'] ?? '').toString(),
    phoneVerified: j['phone_verified'] == true,
    joinedAt: DateTime.tryParse((j['joined_at'] ?? '').toString())
        ?.toLocal(),
    productsCount: (j['products_count'] as num?)?.toInt() ?? 0,
    isBlockedByMe: j['is_blocked_by_me'] == true,
  );

  static const _months = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  /// "নভেম্বর ২০২৬" ধরনের লেখা
  String get joinedText {
    final d = joinedAt;
    if (d == null) return '';
    return '${_months[d.month - 1]} ${toBn(d.year)}';
  }
}

class SellerProfileController extends GetxController {
  final _api = Get.find<ApiServices>();

  final seller = Rxn<SellerProfile>();
  final products = <ProductModel>[].obs;
  final isLoading = false.obs;
  final isLoadingMore = false.obs;
  final isBusy = false.obs; // ব্লক/আনব্লক চলছে
  final errorMessage = ''.obs;

  final scrollCtrl = ScrollController();
  int _page = 1;
  bool _hasNext = false;
  int? _id;

  Map<String, String> get _auth =>
      {'Authorization': 'Bearer ${StorageService.accessToken}'};

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args is Map) _id = (args['id'] as num?)?.toInt();
    scrollCtrl.addListener(_onScroll);
    load();
  }

  String _productsUrl(int page) => '/products/?seller=$_id&page=$page';

  /// বিক্রেতার তথ্য ও প্রথম পেজের পণ্য একসাথে আনে (রিফ্রেশেও এটাই)
  Future<void> load() async {
    final id = _id;
    if (id == null || id == 0) {
      errorMessage.value = 'বিক্রেতাকে খুঁজে পাওয়া যায়নি';
      return;
    }
    if (isLoading.value) return;

    isLoading.value = true;
    errorMessage.value = '';
    try {
      final res = await Future.wait([
        _api.get('/products/sellers/$id/', headers: _auth),
        _api.get(_productsUrl(1), headers: _auth),
      ]);
      seller.value = SellerProfile.fromJson(res[0] as Map<String, dynamic>);

      final page = res[1] as Map<String, dynamic>;
      final items = ((page['results'] as List?) ?? [])
          .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
          .toList();
      products.assignAll(items);
      SavedProducts.syncAll(items); // হার্টের অবস্থা সার্ভারের সাথে মেলে
      _page = (page['page'] as num?)?.toInt() ?? 1;
      _hasNext = page['has_next'] == true;
    } catch (e) {
      final code = _statusOf(e);
      if (code == 401) {
        _sessionExpired();
      } else {
        final msg = code == 404
            ? 'বিক্রেতাকে খুঁজে পাওয়া যায়নি'
            : apiErrorMessage(e, fallback: 'প্রোফাইল লোড করা যায়নি');
        // আগের তথ্য দেখানো থাকলে শুধু বার্তা, নইলে পুরো পেজে error
        if (seller.value == null) {
          errorMessage.value = msg;
        } else {
          showError(msg);
        }
      }
    } finally {
      isLoading.value = false;
    }
  }

  void _onScroll() {
    if (!scrollCtrl.hasClients) return;
    final pos = scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) loadMore();
  }

  Future<void> loadMore() async {
    if (!_hasNext || isLoading.value || isLoadingMore.value) return;
    isLoadingMore.value = true;
    try {
      final page = await _api.get(_productsUrl(_page + 1), headers: _auth)
      as Map<String, dynamic>;
      final items = ((page['results'] as List?) ?? [])
          .map((e) => ProductModel.fromJson(e as Map<String, dynamic>))
          .toList();
      products.addAll(items);
      SavedProducts.syncAll(items);
      _page = (page['page'] as num?)?.toInt() ?? _page + 1;
      _hasNext = page['has_next'] == true;
    } catch (e) {
      if (_statusOf(e) == 401) {
        _sessionExpired();
      } else {
        showError(apiErrorMessage(e, fallback: 'আরও পণ্য আনা যায়নি'));
      }
    } finally {
      isLoadingMore.value = false;
    }
  }

  // ─── ব্লক / আনব্লক ───
  void confirmBlock() {
    final s = seller.value;
    if (s == null) return;
    Get.dialog(
      AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('বিক্রেতাকে ব্লক করবেন?'),
        content: Text(
          '${s.name} কে ব্লক করলে তার পোস্ট আপনার কাছে আর দেখানো হবে না। '
              'পরে চাইলে আনব্লক করা যাবে।',
        ),
        actions: [
          TextButton(onPressed: Get.back, child: const Text('না')),
          TextButton(
            onPressed: () {
              Get.back();
              _setBlocked(true);
            },
            child: const Text('ব্লক করুন'),
          ),
        ],
      ),
    );
  }

  Future<void> unblock() => _setBlocked(false);

  Future<void> _setBlocked(bool block) async {
    final id = _id;
    if (id == null || id == 0 || isBusy.value) return;

    isBusy.value = true;
    try {
      if (block) {
        await _api.post('/products/block/$id/', headers: _auth);
      } else {
        await _api.delete('/products/block/$id/', headers: _auth);
      }
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().fetchProducts(); // হোম ফিডও বদলায়
      }
      showSuccess(block ? 'ব্লক করা হয়েছে' : 'আনব্লক করা হয়েছে');
      isBusy.value = false;
      await load(); // সার্ভারের আসল অবস্থা দেখাতে নতুন করে আনি
    } catch (e) {
      if (_statusOf(e) == 401) {
        _sessionExpired();
      } else {
        showError(apiErrorMessage(
          e,
          fallback: block ? 'ব্লক করা যায়নি' : 'আনব্লক করা যায়নি',
        ));
      }
    } finally {
      isBusy.value = false;
    }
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
    scrollCtrl.dispose();
    super.onClose();
  }
}