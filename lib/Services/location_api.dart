import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';
import 'package:hatbodol/Services/StorageService.dart';
import 'package:hatbodol/Services/location_session.dart';
import 'package:hatbodol/modules/location/models/geo_models.dart';

class GeoPoint {
  final double lat;
  final double lng;
  const GeoPoint(this.lat, this.lng);
}

class LocationApi {
  LocationApi._();

  static ApiServices get _api => Get.find<ApiServices>();

  static Map<String, String> get _auth =>
      {'Authorization': 'Bearer ${StorageService.accessToken}'};

  static Future<List<GeoItem>> _list(String path) async {
    final res = await _api.get(path, headers: _auth);
    final items = ((res as List?) ?? [])
        .map((e) => GeoItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    items.sort((a, b) => a.bnName.compareTo(b.bnName));
    return items;
  }

  static Future<List<GeoItem>> divisions() => _list('/locations/divisions/');

  static Future<List<GeoItem>> districts(int divisionId) =>
      _list('/locations/districts/?division=$divisionId');

  static Future<List<GeoItem>> upazilas(int districtId) =>
      _list('/locations/upazilas/?district=$districtId');

  static Future<List<GeoItem>> unions(int upazilaId) =>
      _list('/locations/unions/?upazila=$upazilaId');

  static Future<MyLocation> mine() async {
    final res = await _api.get('/locations/me/', headers: _auth)
    as Map<String, dynamic>;
    return MyLocation.fromJson(res);
  }

  static Future<MyLocation> saveMine({
    required int division,
    required int district,
    int? upazila,
    int? union,
  }) async {
    final res = await _api.put(
      '/locations/me/',
      headers: _auth,
      body: {
        'division': division,
        'district': district,
        if (upazila != null) 'upazila': upazila,
        if (union != null) 'union': union,
      },
    ) as Map<String, dynamic>;
    return MyLocation.fromJson(res);
  }

  /// অ্যাপ খুললে সার্ভারে সেভ করা এলাকা ফোনে মেলায়। অ্যাপ নতুন করে বসালেও এলাকা ফেরে।
  /// ফোনে কিছু বদলালে true
  static Future<bool> syncSession() async {
    if (!StorageService.hasToken) return false;
    try {
      final me = await mine();
      if (!me.isSet || me.sessionId == 0) return false;
      if (LocationSession.areaId.value == me.sessionId &&
          LocationSession.latitude != null) {
        return false; // আগেই মিলে আছে
      }

      // /locations/me/ এ স্থানাঙ্ক আসে না, তাই জেলার তালিকা থেকে নিই
      GeoPoint? point;
      final div = me.division;
      final dist = me.district;
      if (div != null && dist != null) {
        for (final d in await districts(div.id)) {
          if (d.id == dist.id && d.lat != null && d.lng != null) {
            point = GeoPoint(d.lat!, d.lng!);
            break;
          }
        }
      }

      await LocationSession.save(
        id: me.sessionId,
        name: me.displayLabel,
        latitude: point?.lat,
        longitude: point?.lng,
      );
      return true;
    } catch (_) {
      return false; // নীরবে বাদ, ফোনের আগের এলাকাই থাকবে
    }
  }
}