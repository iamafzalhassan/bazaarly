class ItemUnit {
  static const int _basisPointsPerRupee = _basisPointsPerUnit * _centsPerRupee;
  static const int _basisPointsPerUnit = 10000;
  static const int _centsPerRupee = 100;

  final int costCents;
  final int factor;
  final int minCents;
  final int retailCents;
  final int wholesaleCents;

  final String name;

  const ItemUnit({this.costCents = 0, required this.factor, required this.minCents, required this.retailCents, required this.wholesaleCents, required this.name});

  factory ItemUnit.fromJson(Map<String, dynamic> json) => ItemUnit(
    costCents: json['costCents'] as int? ?? 0,
    factor: json['factor'] as int? ?? 1,
    minCents: json['minCents'] as int? ?? 0,
    retailCents: json['retailCents'] as int? ?? 0,
    wholesaleCents: json['wholesaleCents'] as int? ?? 0,
    name: json['name'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => <String, dynamic>{'costCents': costCents, 'factor': factor, 'minCents': minCents, 'retailCents': retailCents, 'wholesaleCents': wholesaleCents, 'name': name};

  ItemUnit scaled(int basisPoints) => ItemUnit(costCents: costCents, factor: factor, minCents: _scale(minCents, basisPoints), retailCents: _scale(retailCents, basisPoints), wholesaleCents: _scale(wholesaleCents, basisPoints), name: name);

  static int _scale(int cents, int basisPoints) {
    if (cents <= 0) return cents;
    final int scaled = cents * (_basisPointsPerUnit + basisPoints);
    final int rupees = scaled < 0 ? -((-scaled + _basisPointsPerRupee ~/ 2) ~/ _basisPointsPerRupee) : (scaled + _basisPointsPerRupee ~/ 2) ~/ _basisPointsPerRupee;
    return rupees > 0 ? rupees * _centsPerRupee : cents;
  }

  @override
  String toString() => 'ItemUnit($name x$factor)';
}
