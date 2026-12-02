import 'package:hatbodol/core/utils/bn_number.dart';
import 'package:hatbodol/core/utils/media_url.dart';

int _int(dynamic v) => (v as num?)?.toInt() ?? 0;
String _str(dynamic v) => (v ?? '').toString();

/// সার্ভার কখনো সময় Z ছাড়া পাঠায় (message send এর রেসপন্সে দেখেছি)।
/// Z বা অফসেট না থাকলে UTC ধরি
DateTime? _parseTime(dynamic v) {
  final s = _str(v);
  if (s.isEmpty) return null;
  final hasZone = s.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(s);
  return DateTime.tryParse(hasZone ? s : '${s}Z');
}

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// চ্যাটের অপর পক্ষ
class ChatUser {
  final int id;
  final String name;
  final String photo;
  final String area;
  final bool phoneVerified;

  const ChatUser({
    this.id = 0,
    this.name = '',
    this.photo = '',
    this.area = '',
    this.phoneVerified = false,
  });

  factory ChatUser.fromJson(Map<String, dynamic> j) => ChatUser(
    id: _int(j['id']),
    name: _str(j['name']),
    photo: absoluteMediaUrl(_str(j['photo'])),
    area: _str(j['area']),
    phoneVerified: j['phone_verified'] == true,
  );

  /// ছবি না থাকলে বৃত্তে এই অক্ষর দেখায়
  String get initial {
    final n = name.trim();
    if (n.isEmpty) return '?';
    return String.fromCharCode(n.runes.first).toUpperCase();
  }
}

class ChatProduct {
  final int id;
  final String title;
  final num price;
  final String status;
  final String thumbnail;

  const ChatProduct({
    this.id = 0,
    this.title = '',
    this.price = 0,
    this.status = '',
    this.thumbnail = '',
  });

  factory ChatProduct.fromJson(Map<String, dynamic> j) => ChatProduct(
    id: _int(j['id']),
    title: _str(j['title']),
    price: num.tryParse('${j['price']}') ?? 0,
    status: _str(j['status']),
    thumbnail: absoluteMediaUrl(_str(j['thumbnail'])),
  );

  String get priceText => '৳ ${bnPrice(price)}';
  bool get isSold => status == 'sold';
}

class ChatLastMessage {
  final String text;
  final bool isMine;
  final DateTime? createdAt;

  const ChatLastMessage({
    this.text = '',
    this.isMine = false,
    this.createdAt,
  });

  factory ChatLastMessage.fromJson(Map<String, dynamic> j) => ChatLastMessage(
    text: _str(j['text']),
    isMine: j['is_mine'] == true,
    createdAt: _parseTime(j['created_at']),
  );
}

/// একটি কথোপকথন (তালিকার সারি ও চ্যাট পেজের মাথার তথ্য)
class Conversation {
  final int id;
  final String role; // buying বা selling
  final ChatUser otherUser;
  final ChatProduct product;
  final ChatLastMessage? lastMessage;
  final int unreadCount;
  final DateTime? updatedAt;

  const Conversation({
    required this.id,
    required this.role,
    required this.otherUser,
    required this.product,
    this.lastMessage,
    this.unreadCount = 0,
    this.updatedAt,
  });

  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
    id: _int(j['id']),
    role: _str(j['role']),
    otherUser: ChatUser.fromJson(_map(j['other_user'])),
    product: ChatProduct.fromJson(_map(j['product'])),
    lastMessage: j['last_message'] is Map
        ? ChatLastMessage.fromJson(_map(j['last_message']))
        : null,
    unreadCount: _int(j['unread_count']),
    updatedAt: _parseTime(j['updated_at']),
  );

  bool get isBuying => role == 'buying';
}

class ChatMessage {
  final int id;
  final String text;
  final String imageUrl;
  final bool isMine;
  final bool isRead;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.text,
    required this.imageUrl,
    required this.isMine,
    required this.isRead,
    required this.createdAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: _int(j['id']),
    text: _str(j['text']),
    imageUrl: absoluteMediaUrl(_str(j['image'])),
    isMine: j['is_mine'] == true,
    isRead: j['is_read'] == true,
    createdAt: _parseTime(j['created_at']) ?? DateTime.now(),
  );
}

// ─── সময়ের লেখা ───

const _weekdays = [
  'সোমবার', 'মঙ্গলবার', 'বুধবার', 'বৃহস্পতিবার',
  'শুক্রবার', 'শনিবার', 'রবিবার',
];

String _dateText(DateTime d) =>
    '${toBn(d.day)}/${toBn(d.month)}/${toBn(d.year)}';

int _daysAgo(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return today.difference(DateTime(d.year, d.month, d.day)).inDays;
}

/// "৫:১৫" (১২ ঘণ্টার ঘড়ি, বাংলা সংখ্যা)
String chatClock(DateTime t) {
  final d = t.toLocal();
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return toBn('$h:$m');
}

/// তালিকার সময়: আজ হলে ঘড়ি, গতকাল, এ সপ্তাহে বারের নাম, নইলে তারিখ
String chatListTime(DateTime t) {
  final d = t.toLocal();
  final ago = _daysAgo(d);
  if (ago <= 0) return chatClock(d);
  if (ago == 1) return 'গতকাল';
  if (ago < 7) return _weekdays[d.weekday - 1];
  return _dateText(d);
}

/// চ্যাটের ভেতরে দিন আলাদা করার লেবেল
String chatDayLabel(DateTime t) {
  final d = t.toLocal();
  final ago = _daysAgo(d);
  if (ago <= 0) return 'আজ';
  if (ago == 1) return 'গতকাল';
  return _dateText(d);
}