import 'tax_mode.dart';
import 'trade_pack.dart';

class ShopProfile {
  static const int defaultSsclThresholdCents = 3600000000;
  static const int defaultVatThresholdCents = 6000000000;
  static const int maxPhones = 3;

  static const ShopProfile empty = ShopProfile(addressBuilding: '', addressCity: '', addressNo: '', addressStreet: '', deviceId: 'A', invoicePrefix: 'INV', name: '', phones: <String>[], tradePacks: <TradePack>[]);

  final int ssclThresholdCents;
  final int vatThresholdCents;

  final String addressBuilding;
  final String addressCity;
  final String addressNo;
  final String addressStreet;
  final String deviceId;
  final String invoicePrefix;
  final String name;
  final String tin;
  final String vatNumber;

  final List<String> phones;
  final List<TradePack> tradePacks;

  final TaxMode taxMode;

  const ShopProfile({
    this.ssclThresholdCents = defaultSsclThresholdCents,
    this.vatThresholdCents = defaultVatThresholdCents,
    required this.addressBuilding,
    required this.addressCity,
    required this.addressNo,
    required this.addressStreet,
    required this.deviceId,
    required this.invoicePrefix,
    required this.name,
    this.tin = '',
    this.vatNumber = '',
    required this.phones,
    required this.tradePacks,
    this.taxMode = TaxMode.none,
  });

  factory ShopProfile.fromJson(Map<String, dynamic> json) => ShopProfile(
    ssclThresholdCents: json['ssclThresholdCents'] as int? ?? defaultSsclThresholdCents,
    vatThresholdCents: json['vatThresholdCents'] as int? ?? defaultVatThresholdCents,
    addressBuilding: json['addressBuilding'] as String? ?? '',
    addressCity: json['addressCity'] as String? ?? '',
    addressNo: json['addressNo'] as String? ?? '',
    addressStreet: json['addressStreet'] as String? ?? '',
    deviceId: json['deviceId'] as String? ?? 'A',
    invoicePrefix: json['invoicePrefix'] as String? ?? 'INV',
    name: json['name'] as String? ?? '',
    tin: json['tin'] as String? ?? '',
    vatNumber: json['vatNumber'] as String? ?? '',
    phones: (json['phones'] as List<dynamic>? ?? <dynamic>[]).map((dynamic e) => e as String).toList(),
    tradePacks: (json['tradePacks'] as List<dynamic>? ?? <dynamic>[]).map((dynamic e) => TradePack.fromName(e as String)).whereType<TradePack>().toList(),
    taxMode: TaxMode.fromName(json['taxMode'] as String? ?? ''),
  );

  bool get allowsDecimalQuantity => tradePacks.any((TradePack pack) => pack.allowsDecimalQuantity);
  bool get takesDeliveryNote => hasPack(TradePack.delivery);

  String get addressLine => <String>[addressNo, addressStreet, addressCity, addressBuilding].map((String part) => part.trim()).where((String part) => part.isNotEmpty).join(', ');

  String? get lineNoteLabel {
    final List<String> parts = <String>[if (hasPack(TradePack.sizeColour)) 'Size and Colour', if (hasPack(TradePack.serialWarranty)) 'Serial or IMEI and Warranty', if (hasPack(TradePack.expiryBatch)) 'Batch and Expiry'];
    return parts.isEmpty ? null : parts.join(', ');
  }

  List<String> get printablePhones => phones.map((String phone) => phone.trim()).where((String phone) => phone.isNotEmpty).take(maxPhones).toList();

  ShopProfile copyWith({int? ssclThresholdCents, int? vatThresholdCents, String? deviceId, String? tin, String? vatNumber, List<TradePack>? tradePacks, TaxMode? taxMode}) => ShopProfile(
    ssclThresholdCents: ssclThresholdCents ?? this.ssclThresholdCents,
    vatThresholdCents: vatThresholdCents ?? this.vatThresholdCents,
    addressBuilding: addressBuilding,
    addressCity: addressCity,
    addressNo: addressNo,
    addressStreet: addressStreet,
    deviceId: deviceId ?? this.deviceId,
    invoicePrefix: invoicePrefix,
    name: name,
    tin: tin ?? this.tin,
    vatNumber: vatNumber ?? this.vatNumber,
    phones: phones,
    tradePacks: tradePacks ?? this.tradePacks,
    taxMode: taxMode ?? this.taxMode,
  );

  bool hasPack(TradePack pack) => tradePacks.contains(pack);

  ShopProfile withDetails(ShopProfile details) => ShopProfile(
    ssclThresholdCents: ssclThresholdCents,
    vatThresholdCents: vatThresholdCents,
    addressBuilding: details.addressBuilding,
    addressCity: details.addressCity,
    addressNo: details.addressNo,
    addressStreet: details.addressStreet,
    deviceId: details.deviceId,
    invoicePrefix: details.invoicePrefix,
    name: details.name,
    tin: tin,
    vatNumber: vatNumber,
    phones: details.phones,
    tradePacks: tradePacks,
    taxMode: taxMode,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'ssclThresholdCents': ssclThresholdCents,
    'vatThresholdCents': vatThresholdCents,
    'addressBuilding': addressBuilding,
    'addressCity': addressCity,
    'addressNo': addressNo,
    'addressStreet': addressStreet,
    'deviceId': deviceId,
    'invoicePrefix': invoicePrefix,
    'name': name,
    'tin': tin,
    'vatNumber': vatNumber,
    'phones': phones,
    'tradePacks': tradePacks.map((TradePack pack) => pack.name).toList(),
    'taxMode': taxMode.name,
  };

  @override
  String toString() => 'ShopProfile($name, $invoicePrefix-$deviceId)';
}
