enum JoinStep {
  account,
  letter,
  pin,
  recoveryCode;

  bool get isLast => this == JoinStep.recoveryCode;

  int get position => index + 1;

  String get hint => switch (this) {
    JoinStep.account => 'Use the shop account email and password. Everything the shop has is downloaded to this tablet',
    JoinStep.letter => 'Each tablet needs its own letter, so two counters never share a bill number',
    JoinStep.pin => 'The owner PIN is kept on this tablet only. It can be the same PIN you use on your other tablets',
    JoinStep.recoveryCode => 'The only way to reset a forgotten PIN on this tablet. It is shown once and cannot be recovered later',
  };

  String get title => switch (this) {
    JoinStep.account => 'Sign In',
    JoinStep.letter => 'Tablet Letter',
    JoinStep.pin => 'Set an Owner PIN',
    JoinStep.recoveryCode => 'Write This Down',
  };
}
