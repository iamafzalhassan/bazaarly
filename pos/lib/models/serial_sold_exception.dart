class SerialSoldException implements Exception {
  final String saleNumber;
  final String serial;

  const SerialSoldException({required this.saleNumber, required this.serial});

  String get message => '$serial is already sold on bill $saleNumber. Return it first or check the number.';

  @override
  String toString() => 'SerialSoldException($serial $saleNumber)';
}
