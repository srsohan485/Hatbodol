import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';
import 'package:hatbodol/Services/StorageService.dart';
import 'package:hatbodol/Services/location_session.dart';
import 'package:hatbodol/Services/phone_api.dart';
import 'package:hatbodol/core/utils/app_error.dart';
import 'package:hatbodol/core/utils/app_snackbar.dart';
import 'package:hatbodol/core/utils/bn_number.dart';
import 'package:hatbodol/modules/profile/models/user_profile.dart';
import 'package:image_picker/image_picker.dart';

class CreateProfileController extends GetxController {
  final _api = Get.find<ApiServices>();
  final _picker = ImagePicker();

  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final phoneFocus = FocusNode();

  final area = ''.obs;
  final photoPath = RxnString(); // নতুন বাছাই করা ছবির ফাইল
  final photoUrl = RxnString(); // সার্ভারে থাকা ছবি (সম্পাদনার সময়)
  final isLoading = false.obs;

  bool isEdit = false;
  double? _lat;
  double? _lng;
  bool _areaChanged = false;
  bool _photoRemoved = false;
  bool _profileReady = false; // প্রোফাইল সার্ভারে তৈরি আছে

  bool get hasPhoto => photoPath.value != null || photoUrl.value != null;

  Map<String, String> get _auth =>
      {'Authorization': 'Bearer ${StorageService.accessToken}'};

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args is Map && args['edit'] == true && args['profile'] is UserProfile) {
      isEdit = true;
      final p = args['profile'] as UserProfile;
      nameCtrl.text = p.fullName;
      area.value = p.area;
      photoUrl.value = p.photo.isEmpty ? null : p.photo;
    } else {
      // আগে এলাকা বাছাই করা থাকলে সেটাই শুরুতে বসবে
      area.value = LocationSession.areaName.value;
      _lat = LocationSession.latitude;
      _lng = LocationSession.longitude;
    }
  }

  Future<void> pickPhoto() async {
    try {
      final x = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (x == null) return;
      photoPath.value = x.path;
      _photoRemoved = false;
    } catch (_) {
      showError('ছবি নেওয়া যায়নি, আবার চেষ্টা করুন');
    }
  }

  void removePhoto() {
    photoPath.value = null;
    if (photoUrl.value != null) {
      photoUrl.value = null;
      _photoRemoved = true; // সম্পাদনায় সংরক্ষণের সময় সার্ভার থেকে মুছবে
    }
  }

  Future<void> changeArea() async {
    final result = await Get.toNamed('/location-permission');
    if (result is String && result.isNotEmpty) {
      area.value = result;
      _areaChanged = true;
      _lat = LocationSession.latitude;
      _lng = LocationSession.longitude;
    }
  }

  Future<void> start() async {
    if (isLoading.value) return;

    final name = nameCtrl.text.trim();
    final areaText = area.value.trim();

    if (name.length < 2) {
      showError('আপনার নাম লিখুন');
      return;
    }
    if (areaText.isEmpty) {
      showError('আপনার এলাকা বাছাই করুন');
      return;
    }

    // তৈরির সময় ফোন নম্বর বাধ্যতামূলক। বাংলাদেশি মোবাইল: ০১ দিয়ে শুরু, ১১ সংখ্যা
    var phone = '';
    if (!isEdit) {
      phone = toEn(phoneCtrl.text.trim());
      if (!RegExp(r'^01[3-9]\d{8}$').hasMatch(phone)) {
        showError('সঠিক ১১ সংখ্যার মোবাইল নম্বর দিন');
        return;
      }
    }

    isLoading.value = true;
    try {
      if (isEdit) {
        await _saveChanges(name, areaText);
      } else {
        if (!_profileReady) await _createProfile(name, areaText);
        final ok = await _verifyPhone(phone);
        if (!ok) {
          showError('ফোন নম্বর যাচাই ছাড়া প্রোফাইল সম্পূর্ণ হবে না');
          return;
        }
      }
      await _finish();
    } catch (e) {
      if (httpStatusOf(e) == 401) {
        StorageService.clearToken();
        Get.offAllNamed('/sign-in');
        showError('Session expired. Please sign in again.');
      } else {
        showError(apiErrorMessage(
          e,
          fallback: isEdit
              ? 'প্রোফাইল আপডেট করা যায়নি'
              : 'প্রোফাইল সম্পূর্ণ করা যায়নি, আবার চেষ্টা করুন',
        ));
      }
    } finally {
      isLoading.value = false;
    }
  }

  // ─── সার্ভারের error থেকে লেখা বের করা ───

  /// সার্ভারের error বডির সব লেখা একটা String এ (JSON ডিকোড করে)
  String _serverText(Object e) {
    try {
      final body = (e as dynamic).body;
      if (body is! String) return '';
      return jsonDecode(body).toString();
    } catch (_) {
      return '';
    }
  }

  /// সার্ভার "প্রোফাইল আগেই তৈরি করা আছে" বললে true
  bool _alreadyExists(Object e) =>
      httpStatusOf(e) == 400 && _serverText(e).contains('আগেই');

  // ─── ধাপ ১: প্রোফাইল তৈরি ───

  /// প্রোফাইল তৈরি। আগেই তৈরি থাকলে (যেমন নম্বর যাচাই অসম্পূর্ণ রেখে
  /// বেরিয়ে গিয়েছিল) নাম ও এলাকা হালনাগাদ করে এগিয়ে যায়
  Future<void> _createProfile(String name, String areaText) async {
    try {
      await _api.postMultipart(
        '/profile/create/',
        headers: _auth,
        fields: {
          'full_name': name,
          'area': areaText,
          if (_lat != null) 'latitude': '$_lat',
          if (_lng != null) 'longitude': '$_lng',
        },
        fileField: 'image',
        filePath: photoPath.value,
      );
      _profileReady = true;
    } catch (e) {
      if (!_alreadyExists(e)) rethrow;
      _profileReady = true;
      await _saveChanges(name, areaText);
    }
  }

  // ─── ধাপ ২ ও ৩: ফোনে OTP পাঠিয়ে যাচাই ───

  /// OTP পাঠিয়ে OTP পেজ খোলে। যাচাই হলে true
  Future<bool> _verifyPhone(String phone) async {
    try {
      await PhoneApi.requestOtp(phone);
    } catch (e) {
      final code = httpStatusOf(e);
      if (code == 429) {
        // ১ মিনিটের মধ্যে আবার চাওয়া হয়েছে, আগে পাঠানো OTP এখনো চলবে
      } else if (code == 400 && _serverText(e).contains('বর্তমান নম্বর')) {
        return true; // এই নম্বর আগেই OTP দিয়ে বসে গেছে
      } else {
        rethrow;
      }
    }

    final result = await Get.toNamed(
      '/otp',
      arguments: {'phone': phone, 'flow': 'profile'},
    );
    return result == true;
  }

  // ─── নাম, এলাকা ও ছবির পরিবর্তন ───

  Future<Map<String, dynamic>> _saveChanges(
      String name,
      String areaText,
      ) async {
    final sendLocation = _areaChanged || !isEdit;
    var res = await _api.patch(
      '/profile/me/',
      headers: _auth,
      body: {
        'full_name': name,
        'area': areaText,
        if (sendLocation && _lat != null) 'latitude': _lat,
        if (sendLocation && _lng != null) 'longitude': _lng,
      },
    ) as Map<String, dynamic>;

    if (photoPath.value != null) {
      res = await _api.postMultipart(
        '/profile/me/photo/',
        headers: _auth,
        fileField: 'photo',
        filePath: photoPath.value,
      ) as Map<String, dynamic>;
    } else if (_photoRemoved) {
      res = await _api.delete('/profile/me/photo/', headers: _auth)
      as Map<String, dynamic>;
    }
    return res;
  }

  // ─── শেষ ধাপ ───

  /// সার্ভার থেকে সর্বশেষ প্রোফাইল এনে সেশনে বসায়, তারপর পেজ বদলায়
  Future<void> _finish() async {
    final res = await _api.get('/profile/me/', headers: _auth)
    as Map<String, dynamic>;
    final p = UserProfile.fromJson(res);
    syncProfileSession(p);

    if (isEdit) {
      Get.back(result: p);
      showSuccess('প্রোফাইল আপডেট হয়েছে');
    } else {
      // প্রোফাইল পেজ খোলে, নিচে হোম থাকে
      Get.offNamedUntil('/profile', (route) => route.settings.name == '/home');
      showSuccess('প্রোফাইল তৈরি হয়েছে');
    }
  }

  @override
  void onClose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    phoneFocus.dispose();
    super.onClose();
  }
}