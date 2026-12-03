enum RepairStatus {
  received,
  repairing,
  ready,
  collected,
  cancelled,
  returnedUnrepaired;

  bool get isClosed => this == RepairStatus.collected || this == RepairStatus.cancelled || this == RepairStatus.returnedUnrepaired;

  String get label => switch (this) {
    RepairStatus.received => 'Received',
    RepairStatus.repairing => 'Repairing',
    RepairStatus.ready => 'Ready',
    RepairStatus.collected => 'Collected',
    RepairStatus.cancelled => 'Cancelled',
    RepairStatus.returnedUnrepaired => 'Returned Unrepaired',
  };

  RepairStatus? get next => switch (this) {
    RepairStatus.received => RepairStatus.repairing,
    RepairStatus.repairing => RepairStatus.ready,
    RepairStatus.ready => RepairStatus.collected,
    _ => null,
  };

  static RepairStatus fromName(String name) => RepairStatus.values.where((RepairStatus status) => status.name == name).firstOrNull ?? RepairStatus.received;
}
