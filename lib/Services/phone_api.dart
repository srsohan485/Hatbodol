import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';
import 'package:hatbodol/Services/StorageService.dart';

/// ফোন নম্বর যাচাইয়ের দুটো API। ঠিকানা urls.py থেকে নেওয়া।
/// ⚠️ বডির key নাম (phone, otp) আমি settings_views.py না দেখে বসিয়েছি।
/// আলাদা হলে শুধু নিচের দুটো ধ্রুবক বদলালেই হবে।
class PhoneApi {
  PhoneApi._();

  static const requestPath = '/profile/settings/phone/request/';
  static const confirmPath = '/profile/settings/phone/confirm/';
  static const phoneKey = 'phone';
  static const otpKey = 'otp';

  static Map<String, String> get _auth =>
      {'Authorization': 'Bearer ${StorageService.accessToken}'};

  /// নম্বরে OTP পাঠায়
  static Future<void> requestOtp(String phone) async {
    await Get.find<ApiServices>().post(
      requestPath,
      headers: _auth,
      body: {phoneKey: phone},
    );
  }

  /// OTP মিললে নম্বর যাচাই হয়
  static Future<void> confirm(String phone, String otp) async {
    await Get.find<ApiServices>().post(
      confirmPath,
      headers: _auth,
      body: {phoneKey: phone, otpKey: otp},
    );
  }
}