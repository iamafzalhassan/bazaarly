enum DayCloseKind {
  close,
  reopen;

  String get label => switch (this) {
    DayCloseKind.close => 'Closed',
    DayCloseKind.reopen => 'Reopened',
  };

  static DayCloseKind fromName(String name) => DayCloseKind.values.where((DayCloseKind kind) => kind.name == name).firstOrNull ?? DayCloseKind.reopen;
}
