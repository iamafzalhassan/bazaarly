import '../../../models/catalogue_entry.dart';
import '../../items/view/item_row.dart';

class CounterTile {
  final List<CatalogueEntry> variants;

  final CatalogueEntry entry;

  const CounterTile({this.variants = const <CatalogueEntry>[], required this.entry});

  static List<CounterTile> build(List<CatalogueEntry> visible) {
    final Map<String, List<CatalogueEntry>> groups = ItemRow.groupsOf(visible);
    final Set<String> placed = <String>{};
    final List<CounterTile> tiles = <CounterTile>[];
    for (final CatalogueEntry entry in visible) {
      final List<CatalogueEntry> members = groups[entry.item.groupId] ?? <CatalogueEntry>[];
      if (members.length < 2) {
        tiles.add(CounterTile(entry: entry));
      } else if (placed.add(entry.item.groupId)) {
        tiles.add(CounterTile(variants: members, entry: entry));
      }
    }
    return tiles;
  }
}
