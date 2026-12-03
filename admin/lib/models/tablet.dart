class Tablet {
  static const int silentDays = 7;

  final bool isAdminLocked;
  final bool isOwnerLocked;

  final String id;
  final String name;
  final String shopId;

  final DateTime lastSeen;

  const Tablet({required this.isAdminLocked, required this.isOwnerLocked, required this.id, required this.name, required this.shopId, required this.lastSeen});

  factory Tablet.fromJson(Map<String, dynamic> json) => Tablet(
    isAdminLocked: json['admin_locked'] == true,
    isOwnerLocked: json['revoked'] == true,
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    shopId: json['shop_id'] as String? ?? '',
    lastSeen: DateTime.tryParse(json['last_seen'] as String? ?? '')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
  );

  bool get isLocked => isAdminLocked || isOwnerLocked;
  bool get isSilent => DateTime.now().difference(lastSeen).inDays >= silentDays;

  String get lockLabel => isAdminLocked ? 'LOCKED BY BAZAARLY' : (isOwnerLocked ? 'LOCKED BY THE OWNER' : '');
}
