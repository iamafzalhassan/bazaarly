enum IssuedChequeStatus {
  issued,
  presented,
  cleared,
  bounced;

  bool get isOpen => this == IssuedChequeStatus.issued || this == IssuedChequeStatus.presented;

  String get label => switch (this) {
    IssuedChequeStatus.issued => 'Issued',
    IssuedChequeStatus.presented => 'Presented',
    IssuedChequeStatus.cleared => 'Cleared',
    IssuedChequeStatus.bounced => 'Bounced',
  };

  bool canMoveTo(IssuedChequeStatus next) => switch (this) {
    IssuedChequeStatus.issued => next == IssuedChequeStatus.presented || next == IssuedChequeStatus.cleared || next == IssuedChequeStatus.bounced,
    IssuedChequeStatus.presented => next == IssuedChequeStatus.cleared || next == IssuedChequeStatus.bounced,
    IssuedChequeStatus.cleared || IssuedChequeStatus.bounced => false,
  };

  static IssuedChequeStatus fromName(String name) => IssuedChequeStatus.values.where((IssuedChequeStatus status) => status.name == name).firstOrNull ?? IssuedChequeStatus.issued;
}
