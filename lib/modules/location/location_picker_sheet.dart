import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:hatbodol/modules/location/controllers/location_controller.dart';
import '../../../core/theme/app_colors.dart';


class LocationPickerSheet extends GetView<LocationController> {
  const LocationPickerSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: keyboard),
      child: Container(
        height: 0.78.sh,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: Column(
          children: [
            SizedBox(height: 10.h),
            Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            SizedBox(height: 14.h),
            Obx(
                  () => Text(
                LocationController.stepTitles[controller.step.value],
                style: TextStyle(
                  fontSize: 17.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ),
            _crumbs(),
            _search(),
            Expanded(child: _list()),
          ],
        ),
      ),
    );
  }

  /// আগের ধাপের বাছাইগুলো। চাপলে ওই ধাপে ফেরা যায়
  Widget _crumbs() {
    return Obx(() {
      final chosen = controller.chosen.toList();
      final chips = <Widget>[];
      for (var i = 0; i < chosen.length; i++) {
        final c = chosen[i];
        if (c == null) continue;
        chips.add(
          GestureDetector(
            onTap: () => controller.goTo(i),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(14.r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.bnName,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                  SizedBox(width: 4.w),
                  Icon(Icons.close, size: 14.sp, color: AppColors.primary),
                ],
              ),
            ),
          ),
        );
      }
      if (chips.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Wrap(spacing: 6.w, runSpacing: 6.h, children: chips),
        ),
      );
    });
  }

  Widget _search() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 6.h),
      child: TextField(
        onChanged: (v) => controller.query.value = v,
        style: TextStyle(fontSize: 14.sp, color: AppColors.textDark),
        decoration: InputDecoration(
          isDense: true,
          hintText: 'খুঁজুন',
          hintStyle: TextStyle(fontSize: 13.sp, color: AppColors.textGrey),
          prefixIcon: Icon(Icons.search, size: 20.sp),
          filled: true,
          fillColor: AppColors.background,
          contentPadding: EdgeInsets.symmetric(vertical: 10.h),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.r),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _list() {
    return Obx(() {
      // সব observable আগে পড়ে নিই, যাতে যেকোনোটা বদলালে আবার আঁকা হয়
      final saving = controller.saving.value;
      final loading = controller.listLoading.value;
      final error = controller.listError.value;
      final step = controller.step.value;
      final list = controller.visibleItems;

      if (saving) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              SizedBox(height: 12.h),
              Text(
                'সংরক্ষণ হচ্ছে...',
                style: TextStyle(fontSize: 13.sp, color: AppColors.textGrey),
              ),
            ],
          ),
        );
      }
      if (loading) return const Center(child: CircularProgressIndicator());
      if (error.isNotEmpty) {
        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.sp, color: AppColors.textGrey),
                ),
                SizedBox(height: 12.h),
                ElevatedButton(
                  onPressed: () => controller.loadStep(step),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }
      if (list.isEmpty) {
        return Center(
          child: Text(
            'কিছু পাওয়া যায়নি',
            style: TextStyle(fontSize: 13.sp, color: AppColors.textGrey),
          ),
        );
      }

      return ListView.separated(
        padding: EdgeInsets.only(bottom: 16.h),
        itemCount: list.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final it = list[i];
          final showEnglish = it.name.isNotEmpty && it.name != it.bnName;
          return ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 20.w),
            title: Text(
              it.bnName,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            subtitle: showEnglish
                ? Text(
              it.name,
              style: TextStyle(fontSize: 11.sp, color: AppColors.textGrey),
            )
                : null,
            trailing: step < 3
                ? Icon(Icons.chevron_right,
                size: 20.sp, color: AppColors.textGrey)
                : null,
            onTap: () => controller.pick(it),
          );
        },
      );
    });
  }
}