import 'package:get/get.dart';
import 'package:hatbodol/Services/ApiService.dart';

/// সার্ভার "/media/..." ধরনের আংশিক ঠিকানা পাঠালে সার্ভারের ঠিকানা জুড়ে পুরো করে
String absoluteMediaUrl(String url) {
  if (url.isEmpty || url.startsWith('http')) return url;
  final base = Uri.parse(Get.find<ApiServices>().baseUrl);
  return Uri(
    scheme: base.scheme,
    host: base.host,
    port: base.hasPort ? base.port : null,
    path: url.startsWith('/') ? url : '/$url',
  ).toString();
}