class SerialRecord {
  final bool isReturned;

  final int warrantyMonths;

  final String customerName;
  final String itemName;
  final String saleId;
  final String saleNumber;
  final String serial;

  final DateTime soldAt;

  const SerialRecord({required this.isReturned, required this.warrantyMonths, required this.customerName, required this.itemName, required this.saleId, required this.saleNumber, required this.serial, required this.soldAt});

  bool get hasWarranty => warrantyMonths > 0;

  DateTime get warrantyEndsAt => DateTime(soldAt.year, soldAt.month + warrantyMonths, soldAt.day);

  bool isInWarrantyAt(DateTime now) => !isReturned && hasWarranty && now.isBefore(warrantyEndsAt);

  @override
  String toString() => 'SerialRecord($serial $saleNumber)';
}
