import '../../../models/repair_status.dart';

enum RepairFilter {
  received,
  repairing,
  ready,
  closed;

  String get label => switch (this) {
    RepairFilter.received => 'Received',
    RepairFilter.repairing => 'Repairing',
    RepairFilter.ready => 'Ready',
    RepairFilter.closed => 'Closed',
  };

  bool accepts(RepairStatus status) => switch (this) {
    RepairFilter.received => status == RepairStatus.received,
    RepairFilter.repairing => status == RepairStatus.repairing,
    RepairFilter.ready => status == RepairStatus.ready,
    RepairFilter.closed => status.isClosed,
  };
}
