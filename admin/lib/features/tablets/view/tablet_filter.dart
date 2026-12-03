import '../../../models/tablet.dart';

enum TabletFilter {
  all,
  silent,
  locked;

  String get label => switch (this) {
    TabletFilter.all => 'All',
    TabletFilter.silent => 'Silent',
    TabletFilter.locked => 'Locked',
  };

  bool accepts(Tablet tablet) => switch (this) {
    TabletFilter.all => true,
    TabletFilter.silent => tablet.isSilent,
    TabletFilter.locked => tablet.isLocked,
  };
}
