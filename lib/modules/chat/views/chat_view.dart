import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../controllers/chat_controller.dart';
import '../models/chat_models.dart';
import '../widgets/chat_avatar.dart';

class ChatView extends GetView<ChatController> {
  const ChatView({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: _appBar(),
        body: Obx(() {
          final c = controller.conversation.value;

          if (c == null) {
            if (controller.isLoading.value) {
              return const Center(child: CircularProgressIndicator());
            }
            return Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      controller.errorMessage.value.isEmpty
                          ? 'চ্যাটটি খুঁজে পাওয়া যায়নি'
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

          final blocked = controller.isBlocked.value;
          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 0),
                child: Column(
                  children: [
                    _ProductBar(product: c.product),
                    SizedBox(height: 10.h),
                    _SafetyBanner(text: controller.safetyNotice.value),
                  ],
                ),
              ),
              SizedBox(height: 8.h),
              Expanded(child: _messages()),
              if (!blocked) _quickReplies(),
              blocked ? _blockedBar() : _inputBar(),
            ],
          );
        }),
      ),
    );
  }

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: AppColors.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: AppColors.textDark),
        onPressed: Get.back,
      ),
      title: Obx(() {
        final c = controller.conversation.value;
        if (c == null) return const SizedBox.shrink();
        final u = c.otherUser;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Get.toNamed('/seller-profile', arguments: {'id': u.id}),
          child: Row(
            children: [
              ChatAvatar(user: u, radius: 18.r),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    if (u.area.isNotEmpty)
                      Text(
                        u.area,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: AppColors.textGrey,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
      actions: [
        Obx(() {
          // সরাসরি এখানে পড়তে হয়। itemBuilder এর ভেতরে পড়লে Obx টের পায় না
          final blocked = controller.isBlocked.value;
          return PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: AppColors.textDark),
            onSelected: controller.onMenu,
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'report',
                child: Text('পণ্য রিপোর্ট করুন'),
              ),
              if (blocked)
                const PopupMenuItem(
                  value: 'unblock',
                  child: Text('আনব্লক করুন'),
                )
              else
                const PopupMenuItem(
                  value: 'block',
                  child: Text('ব্লক করুন'),
                ),
            ],
          );
        }),
      ],
    );
  }

  Widget _messages() {
    return Obx(() {
      final items = controller.entries;
      if (items.isEmpty) {
        return Center(
          child: Text(
            'আপনার প্রথম মেসেজ পাঠান',
            style: TextStyle(fontSize: 13.sp, color: AppColors.textGrey),
          ),
        );
      }
      return ListView.builder(
        controller: controller.scrollCtrl,
        padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 8.h),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final it = items[i];
          if (it is String) return _DateChip(label: it);
          return _Bubble(msg: it as ChatMessage);
        },
      );
    });
  }

  Widget _quickReplies() {
    return Obx(() {
      final replies = controller.quickReplies.toList();
      return SizedBox(
        height: 38.h,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          itemCount: replies.length,
          separatorBuilder: (_, __) => SizedBox(width: 8.w),
          itemBuilder: (_, i) {
            final text = replies[i];
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => controller.send(text),
              child: Container(
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: 14.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18.r),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            );
          },
        ),
      );
    });
  }

  Widget _blockedBar() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Text(
          'এই চ্যাটে মেসেজ পাঠানো যাবে না',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.sp, color: AppColors.textGrey),
        ),
      ),
    );
  }

  Widget _inputBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 8.h),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: controller.sendImage,
              child: Padding(
                padding: EdgeInsets.all(4.w),
                child: Icon(Icons.attach_file,
                    size: 24.sp, color: AppColors.textGrey),
              ),
            ),
            SizedBox(width: 4.w),
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(22.r),
                ),
                child: TextField(
                  controller: controller.inputCtrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => controller.send(),
                  style:
                  TextStyle(fontSize: 14.sp, color: AppColors.textDark),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'মেসেজ লিখুন...',
                    hintStyle: TextStyle(
                      fontSize: 14.sp,
                      color: AppColors.textGrey,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(width: 8.w),
            Obx(() {
              final sending = controller.isSending.value;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: sending ? null : () => controller.send(),
                child: Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    color: sending
                        ? AppColors.primary.withOpacity(0.6)
                        : AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: sending
                      ? Padding(
                    padding: EdgeInsets.all(12.w),
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : Icon(Icons.send, size: 20.sp, color: Colors.white),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _ProductBar extends StatelessWidget {
  final ChatProduct product;
  const _ProductBar({required this.product});

  Widget _thumb() {
    Widget box(IconData icon) => Container(
      width: 54.w,
      height: 54.w,
      color: Colors.grey.shade200,
      child: Icon(icon),
    );
    if (product.thumbnail.isEmpty) return box(Icons.image_outlined);
    return Image.network(
      product.thumbnail,
      width: 54.w,
      height: 54.w,
      fit: BoxFit.cover,
      cacheWidth: 200,
      errorBuilder: (_, __, ___) => box(Icons.image_not_supported_outlined),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: _thumb(),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  product.priceText,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => Get.toNamed(
                        '/product-details',
                        arguments: {'id': product.id},
                      ),
                      child: Text(
                        'বিস্তারিত দেখুন',
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    if (product.isSold) ...[
                      SizedBox(width: 8.w),
                      Text(
                        'বিক্রি হয়ে গেছে',
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w600,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SafetyBanner extends StatelessWidget {
  final String text;
  const _SafetyBanner({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined,
              size: 18.sp, color: AppColors.primary),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.sp,
                height: 1.4,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  final String label;
  const _DateChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 11.sp, color: AppColors.textGrey),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage msg;
  const _Bubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final mine = msg.isMine;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 10.h),
        constraints: BoxConstraints(maxWidth: 0.72.sw),
        padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 6.h),
        decoration: BoxDecoration(
          color: mine ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(14.r),
            topRight: Radius.circular(14.r),
            bottomLeft: Radius.circular(mine ? 14.r : 4.r),
            bottomRight: Radius.circular(mine ? 4.r : 14.r),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
          mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (msg.imageUrl.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10.r),
                child: Image.network(
                  msg.imageUrl,
                  width: 0.5.sw,
                  fit: BoxFit.cover,
                  cacheWidth: 500,
                  errorBuilder: (_, __, ___) => Container(
                    width: 0.5.sw,
                    height: 100.h,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.image_not_supported_outlined),
                  ),
                ),
              ),
              SizedBox(height: 6.h),
            ],
            if (msg.text.isNotEmpty)
              Text(
                msg.text,
                style: TextStyle(
                  fontSize: 14.sp,
                  height: 1.35,
                  color: mine ? Colors.white : AppColors.textDark,
                ),
              ),
            SizedBox(height: 4.h),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  chatClock(msg.createdAt),
                  style: TextStyle(
                    fontSize: 10.sp,
                    color: mine ? Colors.white70 : AppColors.textGrey,
                  ),
                ),
                if (mine) ...[
                  SizedBox(width: 4.w),
                  Icon(
                    msg.isRead ? Icons.done_all : Icons.done,
                    size: 13.sp,
                    color: msg.isRead ? Colors.white : Colors.white70,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}