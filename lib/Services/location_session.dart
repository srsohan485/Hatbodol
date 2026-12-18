import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// বাছাই করা এলাকা, যা পুরো অ্যাপ থেকে পড়া যায় (অ্যাপ বন্ধ করলেও থাকে)
class LocationSession {
  LocationSession._();

  static final _box = GetStorage();

  static final areaName = ((_box.read('area_name') as String?) ?? '').obs;
  static final areaId = ((_box.read('area_id') as num?)?.toInt() ?? 0).obs;

  static double? get latitude => (_box.read('area_lat') as num?)?.toDouble();
  static double? get longitude => (_box.read('area_lng') as num?)?.toDouble();

  static bool get hasArea => areaId.value != 0;

  /// id এখন কোনো সার্ভার আইডি নয়। এটা জেলা, উপজেলা ও ইউনিয়ন মিলিয়ে একটা মিশ্র সংখ্যা,
  /// শুধু "এলাকা বদলেছে কিনা" ধরার জন্য (হোম ফিড এটা দেখে নতুন করে লোড হয়)
  static Future<void> save({
    required int id,
    required String name,
    double? latitude,
    double? longitude,
  }) async {
    await _box.write('area_id', id);
    await _box.write('area_name', name);
    if (latitude != null && longitude != null) {
      await _box.write('area_lat', latitude);
      await _box.write('area_lng', longitude);
    } else {
      await _box.remove('area_lat');
      await _box.remove('area_lng');
    }
    // শেষে Rx বদলাই, যাতে যারা শুনছে তারা পুরো তথ্য পায়
    areaName.value = name;
    areaId.value = id;
  }

  static Future<void> clear() async {
    areaId.value = 0;
    areaName.value = '';
    await _box.remove('area_id');
    await _box.remove('area_name');
    await _box.remove('area_lat');
    await _box.remove('area_lng');
  }
}