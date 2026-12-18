import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:hatbodol/Services/StorageService.dart';
import 'package:hatbodol/Services/location_api.dart';
import 'package:hatbodol/Services/location_session.dart';
import 'package:hatbodol/core/utils/app_error.dart';
import 'package:hatbodol/core/utils/app_snackbar.dart';
import 'package:hatbodol/modules/location/location_picker_sheet.dart';


import '../models/geo_models.dart';


class _Near {
  final GeoItem division;
  final GeoItem district;
  const _Near(this.division, this.district);
}

class LocationController extends GetxController {
  static const stepTitles = [
    'বিভাগ বাছুন',
    'জেলা বাছুন',
    'উপজেলা বাছুন',
    'ইউনিয়ন বাছুন',
  ];

  /// GPS দিয়ে জেলা ধরতে এই দূরত্বের (কিমি) মধ্যে কোনো জেলা না পেলে "বাংলাদেশের বাইরে" ধরা হবে
  static const _maxKm = 80.0;

  // ধাপ: 0 বিভাগ, 1 জেলা, 2 উপজেলা, 3 ইউনিয়ন
  final step = 0.obs;
  final chosen = List<GeoItem?>.filled(4, null).obs;
  final items = <GeoItem>[].obs;
  final query = ''.obs;
  final listLoading = false.obs;
  final listError = ''.obs;
  final saving = false.obs;

  bool _gpsBusy = false;
  bool _pickerOpen = false;
  int _loadToken = 0;

  /// খোঁজার লেখা মিলিয়ে ছাঁটা তালিকা (Obx এর ভেতর থেকে ডাকতে হবে)
  List<GeoItem> get visibleItems {
    final q = query.value.trim().toLowerCase();
    final all = items.toList();
    if (q.isEmpty) return all;
    return all
        .where((e) =>
    e.bnName.toLowerCase().contains(q) ||
        e.name.toLowerCase().contains(q))
        .toList();
  }

  // ─── হাতে বাছাই ───
  void chooseManually() => openPicker();

  /// division ও district দিলে সরাসরি উপজেলার ধাপ থেকে শুরু হয় (GPS এর পর)
  void openPicker({GeoItem? division, GeoItem? district}) {
    for (var i = 0; i < 4; i++) {
      chosen[i] = null;
    }
    saving.value = false;
    _pickerOpen = true;

    if (division != null && district != null) {
      chosen[0] = division;
      chosen[1] = district;
      loadStep(2);
    } else {
      loadStep(0);
    }

    Get.bottomSheet(
      const LocationPickerSheet(),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    ).whenComplete(() {
      _pickerOpen = false;
      _loadToken++; // বাকি থাকা লোড আর কিছু করবে না
    });
  }

  /// একটি ধাপের তালিকা সার্ভার থেকে আনে
  Future<void> loadStep(int s) async {
    step.value = s;
    query.value = '';
    items.clear();
    listError.value = '';
    listLoading.value = true;
    final token = ++_loadToken;

    try {
      List<GeoItem> list;
      if (s == 0) {
        list = await LocationApi.divisions();
      } else if (s == 1) {
        list = await LocationApi.districts(chosen[0]!.id);
      } else if (s == 2) {
        list = await LocationApi.upazilas(chosen[1]!.id);
      } else {
        list = await LocationApi.unions(chosen[2]!.id);
      }
      if (token != _loadToken) return; // এর মধ্যে অন্য ধাপে চলে গেছে বা শিট বন্ধ

      items.assignAll(list);

      // নিচে আর কিছু নেই (যেমন শহরের উপজেলায় ইউনিয়ন নেই), যা বাছা হয়েছে তাই সেভ
      if (list.isEmpty && s >= 2 && _pickerOpen) {
        await _save();
      }
    } catch (e) {
      if (token != _loadToken) return;
      if (_status(e) == 401) {
        _sessionExpired();
      } else {
        listError.value =
            apiErrorMessage(e, fallback: 'তালিকা আনা যায়নি, আবার চেষ্টা করুন');
      }
    } finally {
      if (token == _loadToken) listLoading.value = false;
    }
  }

  /// তালিকার একটি সারিতে চাপলে
  void pick(GeoItem item) {
    if (saving.value) return;
    final s = step.value;
    chosen[s] = item;
    for (var i = s + 1; i < 4; i++) {
      chosen[i] = null;
    }
    if (s < 3) {
      loadStep(s + 1);
    } else {
      _save(); // ইউনিয়ন বাছা হলেই শেষ
    }
  }

  /// ওপরের চিপে চাপলে ওই ধাপে ফিরে আবার বাছাই
  void goTo(int s) {
    if (saving.value) return;
    for (var i = s; i < 4; i++) {
      chosen[i] = null;
    }
    loadStep(s);
  }

  Future<void> _save() async {
    if (saving.value) return;
    final division = chosen[0];
    final district = chosen[1];
    if (division == null || district == null) return;
    final upazila = chosen[2];
    final union = chosen[3];

    saving.value = true;
    try {
      final me = await LocationApi.saveMine(
        division: division.id,
        district: district.id,
        upazila: upazila?.id,
        union: union?.id,
      );

      // স্থানাঙ্ক: সবচেয়ে নিচের যে স্তরের আছে সেটা (এখন শুধু জেলার আছে)
      GeoPoint? point;
      for (var i = 3; i >= 0; i--) {
        final it = chosen[i];
        if (it != null && it.lat != null && it.lng != null) {
          point = GeoPoint(it.lat!, it.lng!);
          break;
        }
      }

      final label = me.displayLabel.isNotEmpty
          ? me.displayLabel
          : [union, upazila, district]
          .whereType<GeoItem>()
          .map((e) => e.bnName)
          .join(', ');

      await LocationSession.save(
        id: locationSessionId(
          district: district.id,
          upazila: upazila?.id,
          union: union?.id,
        ),
        name: label,
        latitude: point?.lat,
        longitude: point?.lng,
      );

      if (Get.isBottomSheetOpen == true) Get.back(); // শিট বন্ধ
      _finish(label);
    } catch (e) {
      if (_status(e) == 401) {
        _sessionExpired();
      } else {
        showError(apiErrorMessage(
          e,
          fallback: 'এলাকা সংরক্ষণ করা যায়নি, আবার চেষ্টা করুন',
        ));
      }
    } finally {
      saving.value = false;
    }
  }

  /// আগের পেজে নাম ফেরত দেয়, নইলে হোমে যায়
  void _finish(String label) {
    if (Get.key.currentState?.canPop() == true) {
      Get.back(result: label);
    } else {
      Get.offAllNamed('/home');
    }
    showSuccess('এলাকা: $label');
  }

  // ─── GPS ───
  /// ফোনের অবস্থান থেকে সবচেয়ে কাছের জেলা ধরে, তারপর উপজেলা থেকে বাছাই চলে
  Future<void> enableLocation() async {
    if (_gpsBusy) return;
    _gpsBusy = true;
    Get.dialog(
      const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );

    String? problem;
    _Near? near;
    try {
      problem = await _ensurePermission();
      if (problem == null) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 15),
          ),
        );
        near = await _nearestDistrict(pos);
        if (near == null) {
          problem = 'আপনি কোনো জেলার কাছে নেই। হাতে এলাকা বেছে নিন';
        }
      }
    } catch (_) {
      problem = 'লোকেশন পাওয়া যায়নি, আবার চেষ্টা করুন';
    } finally {
      if (Get.isDialogOpen == true) Get.back(); // লোডিং বন্ধ
      _gpsBusy = false;
    }

    if (near != null) {
      showSuccess('আপনার কাছের জেলা: ${near.district.bnName}। এবার উপজেলা বাছুন');
      openPicker(division: near.division, district: near.district);
    } else if (problem != null) {
      showError(problem);
    }
  }

  Future<String?> _ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return 'ফোনের লোকেশন (GPS) বন্ধ আছে, চালু করুন';
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      return 'লোকেশনের অনুমতি দেওয়া হয়নি';
    }
    if (perm == LocationPermission.deniedForever) {
      return 'অনুমতি বন্ধ করা আছে, ফোনের সেটিংস থেকে চালু করুন';
    }
    return null;
  }

  /// সব বিভাগের জেলা এনে সবচেয়ে কাছেরটা খোঁজে
  Future<_Near?> _nearestDistrict(Position p) async {
    final divisions = await LocationApi.divisions();
    final lists = await Future.wait(
      divisions.map((d) => LocationApi.districts(d.id)),
    );

    _Near? best;
    var bestMeters = double.infinity;
    for (var i = 0; i < divisions.length; i++) {
      for (final dist in lists[i]) {
        if (dist.lat == null || dist.lng == null) continue;
        final m = Geolocator.distanceBetween(
          p.latitude,
          p.longitude,
          dist.lat!,
          dist.lng!,
        );
        if (m < bestMeters) {
          bestMeters = m;
          best = _Near(divisions[i], dist);
        }
      }
    }
    return bestMeters <= _maxKm * 1000 ? best : null;
  }

  int? _status(Object e) {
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
}