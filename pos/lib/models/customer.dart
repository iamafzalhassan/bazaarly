import 'price_tier.dart';

class Customer {
  final bool isArchived;

  final int creditLimitCents;

  final String address;
  final String id;
  final String name;
  final String phone;

  final PriceTier tier;

  const Customer({this.isArchived = false, required this.creditLimitCents, this.address = '', required this.id, required this.name, required this.phone, required this.tier});

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
    isArchived: json['isArchived'] as bool? ?? false,
    creditLimitCents: json['creditLimitCents'] as int? ?? 0,
    address: json['address'] as String? ?? '',
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    tier: PriceTier.fromName(json['tier'] as String? ?? ''),
  );

  bool get hasCreditLimit => creditLimitCents > 0;

  Customer withArchived(bool value) => Customer(isArchived: value, creditLimitCents: creditLimitCents, address: address, id: id, name: name, phone: phone, tier: tier);

  bool matches(String query) {
    final String needle = query.trim().toUpperCase();
    return needle.isEmpty || name.contains(needle) || phone.contains(needle);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'isArchived': isArchived, 'creditLimitCents': creditLimitCents, 'address': address, 'id': id, 'name': name, 'phone': phone, 'tier': tier.name};

  @override
  String toString() => 'Customer($name)';
}
