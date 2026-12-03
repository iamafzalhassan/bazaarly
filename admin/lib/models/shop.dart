import 'shop_status.dart';

class Shop {
  static const int silentDays = 7;

  final int bills30d;
  final int lockedTablets;
  final int monthlyFeeCents;
  final int records;
  final int sales30dCents;
  final int tablets;

  final String address;
  final String email;
  final String id;
  final String invoicePrefix;
  final String name;
  final String note;
  final String plan;
  final String taxMode;
  final String tin;
  final String vatNumber;

  final List<String> phones;
  final List<String> tradePacks;

  final DateTime joinedAt;
  final DateTime? lastSeen;
  final DateTime? lastSignInAt;
  final DateTime? paidUntil;

  final ShopStatus status;

  const Shop({
    required this.bills30d,
    required this.lockedTablets,
    required this.monthlyFeeCents,
    required this.records,
    required this.sales30dCents,
    required this.tablets,
    required this.address,
    required this.email,
    required this.id,
    required this.invoicePrefix,
    required this.name,
    required this.note,
    required this.plan,
    required this.taxMode,
    required this.tin,
    required this.vatNumber,
    required this.phones,
    required this.tradePacks,
    required this.joinedAt,
    this.lastSeen,
    this.lastSignInAt,
    this.paidUntil,
    required this.status,
  });

  factory Shop.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> profile = json['profile'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final String name = (profile['name'] as String? ?? '').trim();
    return Shop(
      bills30d: (json['bills_30d'] as num?)?.toInt() ?? 0,
      lockedTablets: (json['locked_tablets'] as num?)?.toInt() ?? 0,
      monthlyFeeCents: (json['monthly_fee_cents'] as num?)?.toInt() ?? 0,
      records: (json['records'] as num?)?.toInt() ?? 0,
      sales30dCents: (json['sales_30d_cents'] as num?)?.toInt() ?? 0,
      tablets: (json['tablets'] as num?)?.toInt() ?? 0,
      address: <String?>[
        profile['addressNo'] as String?,
        profile['addressStreet'] as String?,
        profile['addressCity'] as String?,
        profile['addressBuilding'] as String?,
      ].map((String? part) => (part ?? '').trim()).where((String part) => part.isNotEmpty).join(', '),
      email: json['email'] as String? ?? '',
      id: json['shop_id'] as String? ?? '',
      invoicePrefix: profile['invoicePrefix'] as String? ?? '',
      name: name,
      note: json['note'] as String? ?? '',
      plan: json['plan'] as String? ?? '',
      taxMode: profile['taxMode'] as String? ?? '',
      tin: profile['tin'] as String? ?? '',
      vatNumber: profile['vatNumber'] as String? ?? '',
      phones: (profile['phones'] as List<dynamic>? ?? <dynamic>[]).map((dynamic phone) => '$phone'.trim()).where((String phone) => phone.isNotEmpty).toList(),
      tradePacks: (profile['tradePacks'] as List<dynamic>? ?? <dynamic>[]).map((dynamic pack) => '$pack').toList(),
      joinedAt: DateTime.tryParse(json['joined_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      lastSeen: DateTime.tryParse(json['last_seen'] as String? ?? '')?.toLocal(),
      lastSignInAt: DateTime.tryParse(json['last_sign_in_at'] as String? ?? '')?.toLocal(),
      paidUntil: DateTime.tryParse(json['paid_until'] as String? ?? ''),
      status: ShopStatus.fromName(json['status'] as String? ?? ''),
    );
  }

  bool get hasProfile => name.isNotEmpty;

  bool get isOverdue {
    final DateTime? until = paidUntil;
    if (monthlyFeeCents <= 0) return false;
    if (until == null) return true;
    final DateTime now = DateTime.now();
    return until.isBefore(DateTime(now.year, now.month, now.day));
  }

  bool get isSilent {
    final DateTime? seen = lastSeen;
    return seen == null || DateTime.now().difference(seen).inDays >= silentDays;
  }

  bool get isSuspended => status == ShopStatus.suspended;

  String get displayName => hasProfile ? name : 'NO SHOP DETAILS YET';

  bool matches(String query) {
    final String needle = query.trim().toUpperCase();
    return needle.isEmpty || name.toUpperCase().contains(needle) || email.toUpperCase().contains(needle) || phones.any((String phone) => phone.contains(needle));
  }
}
