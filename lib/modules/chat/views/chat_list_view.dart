import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/bn_number.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../controllers/chat_list_controller.dart';
import '../models/chat_models.dart';
import '../widgets/chat_avatar.dart';

class ChatListView extends GetView<ChatListController> {
  const ChatListView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
              child: Text(
                'মেসেজ',
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
              ),
            ),
            SizedBox(height: 14.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: const _Tabs(),
            ),
            SizedBox(height: 12.h),
            Expanded(
              child: Obx(() {
                final items = controller.chats.toList();

                if (controller.isLoading.value && items.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (controller.errorMessage.value.isNotEmpty &&
                    items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24.w),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            controller.errorMessage.value,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: AppColors.textGrey,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          ElevatedButton(
                            onPressed: controller.fetch,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      'কোনো মেসেজ নেই',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppColors.textGrey,
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: controller.fetch,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => SizedBox(height: 10.h),
                    itemBuilder: (_, i) => _ChatTile(
                      chat: items[i],
                      onTap: () => controller.open(items[i]),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: 0,
        onTap: (i) {
          if (i == 0) Get.offAllNamed('/home');
          if (i == 1) Get.toNamed('/search');
          if (i == 2) Get.toNamed('/new-post');
          if (i == 3) Get.toNamed('/profile');
        },
      ),
    );
  }
}

class _Tabs extends GetView<ChatListController> {
  const _Tabs();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Obx(() {
        final current = controller.tabIndex.value;
        return Row(
          children: [
            for (var i = 0; i < controller.tabs.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => controller.changeTab(i),
                  child: Container(
                    height: 38.h,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: current == i
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9.r),
                    ),
                    child: Text(
                      controller.tabs[i],
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w700,
                        color:
                        current == i ? Colors.white : AppColors.textDark,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}

class _ChatTile extends StatelessWidget {
  final Conversation chat;
  final VoidCallback onTap;
  const _ChatTile({required this.chat, required this.onTap});

  String get _preview {
    final m = chat.lastMessage;
    if (m == null) return 'এখনো কোনো মেসেজ নেই';
    final t = m.text.isEmpty ? 'ছবি পাঠানো হয়েছে' : m.text;
    return m.isMine ? 'আপনি: $t' : t;
  }

  Widget _thumb() {
    final img = chat.product.thumbnail;
    Widget box(IconData icon) => Container(
      width: 22.w,
      height: 22.w,
      color: Colors.grey.shade200,
      child: Icon(icon, size: 12.sp),
    );
    if (img.isEmpty) return box(Icons.image_outlined);
    return Image.network(
      img,
      width: 22.w,
      height: 22.w,
      fit: BoxFit.cover,
      cacheWidth: 100,
      errorBuilder: (_, __, ___) => box(Icons.image_not_supported_outlined),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = chat.unreadCount > 0;
    final when = chat.lastMessage?.createdAt ?? chat.updatedAt;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChatAvatar(user: chat.otherUser, radius: 22.r),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          chat.otherUser.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      if (when != null)
                        Text(
                          chatListTime(when),
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight:
                            hasUnread ? FontWeight.w700 : FontWeight.w500,
                            color: hasUnread
                                ? AppColors.primary
                                : AppColors.textGrey,
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4.r),
                        child: _thumb(),
                      ),
                      SizedBox(width: 6.w),
                      Expanded(
                        child: Text(
                          chat.product.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight:
                            hasUnread ? FontWeight.w700 : FontWeight.w500,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      if (hasUnread) ...[
                        SizedBox(width: 8.w),
                        Container(
                          constraints: BoxConstraints(minWidth: 20.w),
                          height: 20.w,
                          padding: EdgeInsets.symmetric(horizontal: 5.w),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Text(
                            toBn(chat.unreadCount),
                            style: TextStyle(
                              fontSize: 10.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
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
      ),
    );
  }
}