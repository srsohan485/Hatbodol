import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/theme/app_colors.dart';
import '../models/chat_models.dart';

/// ছবি থাকলে ছবি, না থাকলে (বা লোড ফেল করলে) নামের প্রথম অক্ষর
class ChatAvatar extends StatelessWidget {
  final ChatUser user;
  final double radius;
  const ChatAvatar({super.key, required this.user, required this.radius});

  Widget _initial() => Center(
    child: Text(
      user.initial,
      style: TextStyle(
        fontSize: radius * 0.7,
        fontWeight: FontWeight.w700,
        color: AppColors.primary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(
        color: AppColors.primaryLight,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: user.photo.isEmpty
          ? _initial()
          : Image.network(
        user.photo,
        fit: BoxFit.cover,
        cacheWidth: 150,
        errorBuilder: (_, __, ___) => _initial(),
      ),
    );
  }
}