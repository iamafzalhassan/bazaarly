import '../../../models/shop.dart';

enum ShopFilter {
  all,
  overdue,
  suspended;

  String get label => switch (this) {
    ShopFilter.all => 'All',
    ShopFilter.overdue => 'Overdue',
    ShopFilter.suspended => 'Suspended',
  };

  bool accepts(Shop shop) => switch (this) {
    ShopFilter.all => true,
    ShopFilter.overdue => shop.isOverdue,
    ShopFilter.suspended => shop.isSuspended,
  };
}
