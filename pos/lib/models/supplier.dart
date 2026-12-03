class Supplier {
  final bool isArchived;

  final String id;
  final String name;
  final String phone;

  const Supplier({this.isArchived = false, required this.id, required this.name, required this.phone});

  bool matches(String query) {
    final String needle = query.trim().toUpperCase();
    return needle.isEmpty || name.contains(needle) || phone.contains(needle);
  }
}
