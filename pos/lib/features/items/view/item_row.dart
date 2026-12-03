import '../../../models/catalogue_entry.dart';

class ItemRow {
  final bool isVariant;

  final int variantCount;

  final String title;

  final CatalogueEntry? entry;

  const ItemRow.entry(CatalogueEntry this.entry, {this.isVariant = false}) : variantCount = 0, title = '';

  const ItemRow.group({required this.variantCount, required this.title}) : isVariant = false, entry = null;

  static List<ItemRow> build(List<CatalogueEntry> visible) {
    final Map<String, List<CatalogueEntry>> groups = groupsOf(visible);
    final Set<String> placed = <String>{};
    final List<ItemRow> rows = <ItemRow>[];
    for (final CatalogueEntry entry in visible) {
      final List<CatalogueEntry> members = groups[entry.item.groupId] ?? <CatalogueEntry>[];
      if (members.length < 2) {
        rows.add(ItemRow.entry(entry));
      } else if (placed.add(entry.item.groupId)) {
        rows.add(ItemRow.group(variantCount: members.length, title: shortestName(members)));
        rows.addAll(members.map((CatalogueEntry member) => ItemRow.entry(member, isVariant: true)));
      }
    }
    return rows;
  }

  static Map<String, List<CatalogueEntry>> groupsOf(List<CatalogueEntry> visible) {
    final Map<String, List<CatalogueEntry>> groups = <String, List<CatalogueEntry>>{};
    for (final CatalogueEntry entry in visible) {
      if (entry.item.hasGroup) groups.putIfAbsent(entry.item.groupId, () => <CatalogueEntry>[]).add(entry);
    }
    return groups;
  }

  static String shortestName(List<CatalogueEntry> members) => members.map((CatalogueEntry member) => member.item.name).reduce((String shortest, String name) => name.length < shortest.length ? name : shortest);
}
