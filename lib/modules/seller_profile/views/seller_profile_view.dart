import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/bn_number.dart';
import '../../home/widgets/product_card.dart';
import '../controllers/seller_profile_controller.dart';

class SellerProfileView extends GetView<SellerProfileController> {
  const SellerProfileView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textDark),
          onPressed: Get.back,
        ),
        title: Text(
          'বিক্রেতার প্রোফাইল',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        actions: [
          Obx(() {
            final s = controller.seller.value;
            if (s == null) return const SizedBox.shrink();
            return PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, color: AppColors.textDark),
              onSelected: (v) {
                if (v == 'block') {
                  controller.confirmBlock();
                } else {
                  controller.unblock();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: s.isBlockedByMe ? 'unblock' : 'block',
                  child: Text(s.isBlockedByMe ? 'আনব্লক করুন' : 'ব্লক করুন'),
                ),
              ],
            );
          }),
        ],
      ),
      body: Obx(() {
        final s = controller.seller.value;

        if (controller.isLoading.value && s == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (s == null) {
          return Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    controller.errorMessage.value.isEmpty
                        ? 'বিক্রেতাকে খুঁজে পাওয়া যায়নি'
                        : controller.errorMessage.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: AppColors.textGrey,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  ElevatedButton(
                    onPressed: controller.load,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: controller.load,
          child: CustomScrollView(
            controller: controller.scrollCtrl,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    SizedBox(height: 8.h),
                    _SellerInfo(seller: s),
                    SizedBox(height: 14.h),
                    _AreaBar(seller: s),
                    if (s.isBlockedByMe) ...[
                      SizedBox(height: 12.h),
                      _BlockedBanner(onUnblock: controller.unblock),
                    ],
                    SizedBox(height: 18.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'বিক্রেতার বিজ্ঞাপন',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        Text(
                          'নতুন আগে',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),
                  ]),
                ),
              ),
              Obx(() {
                final items = controller.products.toList();
                if (items.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40.h),
                      child: Center(
                        child: Text(
                          s.isBlockedByMe
                              ? 'এই বিক্রেতাকে ব্লক করা আছে'
                              : 'কোনো বিজ্ঞাপন নেই',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return SliverPadding(
                  padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                  sliver: SliverGrid.builder(
                    itemCount: items.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12.w,
                      mainAxisSpacing: 12.h,
                      childAspectRatio: 0.78,
                    ),
                    itemBuilder: (_, i) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Get.toNamed(
                        '/product-details',
                        arguments: {'id': items[i].id},
                      ),
                      child: ProductCard(product: items[i]),
                    ),
                  ),
                );
              }),
              // পরের পেজ লোড হওয়ার স্পিনার
              Obx(
                    () => SliverToBoxAdapter(
                  child: controller.isLoadingMore.value
                      ? Padding(
                    padding: EdgeInsets.only(bottom: 16.h),
                    child: const Center(
                      child: CircularProgressIndicator(),
                    ),
                  )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _SellerInfo extends StatelessWidget {
  final SellerProfile seller;
  const _SellerInfo({required this.seller});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Avatar(photo: seller.photo),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                seller.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 19.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
              SizedBox(height: 4.h),
              if (seller.phoneVerified) ...[
                Container(
                  padding:
                  EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_user_outlined,
                          size: 12.sp, color: AppColors.primary),
                      SizedBox(width: 4.w),
                      Text(
                        'ফোন নম্বর যাচাইকৃত',
                        style: TextStyle(
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 4.h),
              ],
              if (seller.joinedText.isNotEmpty)
                Text(
                  'যোগ দিয়েছেন ${seller.joinedText}',
                  style: TextStyle(fontSize: 12.sp, color: AppColors.textGrey),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  final String photo;
  const _Avatar({required this.photo});

  Widget _fallback() =>
      Center(child: Icon(Icons.person, size: 34.sp, color: AppColors.primary));

  /// "/media/..." ধরনের আংশিক ঠিকানা হলে সার্ভারের ঠিকানা জুড়ে পুরো করে
  String _absolute(String url) {
    if (url.isEmpty || url.startsWith('http')) return url;
    final base = Uri.parse(Get.find<ApiServices>().baseUrl);
    return Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.hasPort ? base.port : null,
      path: url.startsWith('/') ? url : '/$url',
    ).toString();
  }

  @override
  Widget build(BuildContext context) {
    final url = _absolute(photo);
    return Container(
      width: 68.r,
      height: 68.r,
      decoration: const BoxDecoration(
        color: AppColors.primaryLight,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: url.isEmpty
          ? _fallback()
          : Image.network(
        url,
        fit: BoxFit.cover,
        cacheWidth: 200,
        errorBuilder: (_, __, ___) => _fallback(),
        loadingBuilder: (context, child, progress) =>
        progress == null ? child : _fallback(),
      ),
    );
  }
}

class _AreaBar extends StatelessWidget {
  final SellerProfile seller;
  const _AreaBar({required this.seller});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Icon(Icons.location_on_outlined,
              size: 18.sp, color: AppColors.primary),
          SizedBox(width: 6.w),
          Expanded(
            child: Text(
              seller.area.isEmpty ? 'এলাকা জানানো হয়নি' : seller.area,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
          ),
          Text(
            '${toBn(seller.productsCount)}টি পোস্ট',
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _BlockedBanner extends StatelessWidget {
  final VoidCallback onUnblock;
  const _BlockedBanner({required this.onUnblock});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'আপনি এই বিক্রেতাকে ব্লক করেছেন',
              style: TextStyle(fontSize: 12.sp, color: AppColors.textGrey),
            ),
          ),
          TextButton(
            onPressed: onUnblock,
            child: Text(
              'আনব্লক',
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}