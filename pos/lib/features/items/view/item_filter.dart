import '../../../models/catalogue_entry.dart';

enum ItemFilter {
  active,
  lowStock,
  expiring,
  archived;

  String get label => switch (this) {
    ItemFilter.active => 'In Use',
    ItemFilter.lowStock => 'Running Low',
    ItemFilter.expiring => 'Expiring',
    ItemFilter.archived => 'Archived',
  };

  bool accepts(CatalogueEntry entry) => switch (this) {
    ItemFilter.active => !entry.item.isArchived,
    ItemFilter.lowStock => !entry.item.isArchived && (entry.isOut || entry.isLow),
    ItemFilter.expiring => !entry.item.isArchived && entry.isExpiringSoon,
    ItemFilter.archived => entry.item.isArchived,
  };
}
