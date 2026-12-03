class BackupFile {
  final Map<String, dynamic>? shop;

  final Map<String, List<Map<String, dynamic>>> tables;

  final DateTime? exportedAt;

  const BackupFile({required this.shop, required this.tables, required this.exportedAt});

  factory BackupFile.fromJson(Map<String, dynamic> json) {
    final Object? tables = json['tables'];
    if (tables is! Map<String, dynamic>) throw const FormatException('No tables in this file');
    return BackupFile(
      shop: json['shop'] as Map<String, dynamic>?,
      tables: <String, List<Map<String, dynamic>>>{
        for (final MapEntry<String, dynamic> entry in tables.entries)
          if (entry.value is List<dynamic>)
            entry.key: <Map<String, dynamic>>[
              for (final dynamic row in entry.value as List<dynamic>)
                if (row is Map<String, dynamic>) row,
            ],
      },
      exportedAt: DateTime.tryParse(json['exportedAt'] as String? ?? ''),
    );
  }

  int get rowCount => tables.values.fold(0, (int sum, List<Map<String, dynamic>> rows) => sum + rows.length);

  int countOf(String table) => tables[table]?.length ?? 0;
}
