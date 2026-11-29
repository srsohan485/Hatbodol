import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';
import 'package:hatbodol/Services/StorageService.dart';
import 'package:hatbodol/Services/location_session.dart';
import 'package:hatbodol/modules/profile/models/user_profile.dart';

/// লগআউট ও অ্যাকাউন্ট মোছার পর ফোনের ভেতরের অবস্থা পরিষ্কার করা
class AuthSession {
  AuthSession._();

  /// ফোনের ভেতরের টোকেন, এলাকা ও প্রোফাইল-সেশন মুছে ফেলে
  static Future<void> clearLocal() async {
    await StorageService.clearToken();
    await LocationSession.clear();
    resetProfileSession();
  }

  /// সার্ভারে টোকেন বাতিল করে, তারপর ফোন থেকে মুছে সাইন-ইনে পাঠায়।
  /// সার্ভারে ব্যর্থ হলেও (যেমন নেট নেই) ফোন থেকে সাইন-আউট হয়ে যায়
  static Future<void> logout() async {
    final refresh = StorageService.refreshToken;
    if (refresh != null && refresh.isNotEmpty) {
      try {
        await Get.find<ApiServices>().post(
          '/profile/settings/logout/',
          headers: {'Authorization': 'Bearer ${StorageService.accessToken}'},
          body: {'refresh': refresh},
        );
      } catch (_) {
        // টোকেন আগেই বাতিল বা নেট নেই, তবুও লগআউট চলবে
      }
    }
    await clearLocal();
    Get.offAllNamed('/sign-in');
  }
}