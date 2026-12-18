String _s(dynamic v) => (v ?? '').toString().trim();

/// বিভাগ, জেলা, উপজেলা বা ইউনিয়নের একটি সারি
class GeoItem {
  final int id;
  final String name;
  final String bnName;
  final double? lat;
  final double? lng;

  const GeoItem({
    required this.id,
    required this.name,
    required this.bnName,
    this.lat,
    this.lng,
  });

  factory GeoItem.fromJson(Map<String, dynamic> j) {
    final name = _s(j['name']);
    final bn = _s(j['bn_name']); // কিছু নামের শুরুতে ফাঁকা থাকে, তাই trim
    return GeoItem(
      id: (j['id'] as num?)?.toInt() ?? 0,
      name: name,
      bnName: bn.isNotEmpty ? bn : name,
      lat: double.tryParse('${j['latitude']}'),
      lng: double.tryParse('${j['longitude']}'),
    );
  }
}

/// GET/PUT /locations/me/ এর রেসপন্স
class MyLocation {
  final bool isSet;
  final GeoItem? division;
  final GeoItem? district;
  final GeoItem? upazila;
  final GeoItem? union;
  final String label;

  const MyLocation({
    this.isSet = false,
    this.division,
    this.district,
    this.upazila,
    this.union,
    this.label = '',
  });

  static GeoItem? _item(dynamic v) =>
      v is Map ? GeoItem.fromJson(Map<String, dynamic>.from(v)) : null;

  factory MyLocation.fromJson(Map<String, dynamic> j) => MyLocation(
    isSet: j['is_set'] == true,
    division: _item(j['division']),
    district: _item(j['district']),
    upazila: _item(j['upazila']),
    union: _item(j['union']),
    label: _s(j['label']),
  );

  int get sessionId => locationSessionId(
    district: district?.id,
    upazila: upazila?.id,
    union: union?.id,
  );

  /// "কলাগাছিয়া, বন্দর, নারায়ণগঞ্জ" (সার্ভারের label, না থাকলে নিজে জুড়ি)
  String get displayLabel {
    if (label.isNotEmpty) return label;
    return [union, upazila, district]
        .whereType<GeoItem>()
        .map((e) => e.bnName)
        .join(', ');
  }
}

/// LocationSession এর areaId হিসেবে রাখা মিশ্র সংখ্যা
int locationSessionId({int? district, int? upazila, int? union}) =>
    (district ?? 0) * 1000000000 + (upazila ?? 0) * 100000 + (union ?? 0);