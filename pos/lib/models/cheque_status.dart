enum ChequeStatus {
  holding,
  deposited,
  cleared,
  bounced;

  bool get isOpen => this == ChequeStatus.holding || this == ChequeStatus.deposited;

  String get label => switch (this) {
    ChequeStatus.holding => 'Holding',
    ChequeStatus.deposited => 'Deposited',
    ChequeStatus.cleared => 'Cleared',
    ChequeStatus.bounced => 'Bounced',
  };

  static ChequeStatus fromName(String name) => ChequeStatus.values.where((ChequeStatus status) => status.name == name).firstOrNull ?? ChequeStatus.holding;
}
