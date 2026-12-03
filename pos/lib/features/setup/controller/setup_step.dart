enum SetupStep {
  shopName,
  address,
  phones,
  tradePacks,
  numbering,
  pin,
  recoveryCode;

  static int get count => SetupStep.values.length;

  static SetupStep get first => SetupStep.values.first;
  static SetupStep get last => SetupStep.values.last;

  bool get isFirst => this == first;
  bool get isLast => this == last;
  bool get opensKeyboard => this != SetupStep.tradePacks && this != SetupStep.recoveryCode;

  int get position => index + 1;

  String get hint => switch (this) {
    SetupStep.shopName => 'Printed at the top of every bill',
    SetupStep.address => 'Printed under the shop name',
    SetupStep.phones => 'Up to three lines, printed side by side on the bill',
    SetupStep.tradePacks => 'Pick everything your shop needs. Each one adds its own fields, so the screens stay simple',
    SetupStep.numbering => 'Each tablet needs its own letter, so two counters never share a bill number',
    SetupStep.pin => 'The owner PIN protects prices, stock and settings',
    SetupStep.recoveryCode => 'The only way to reset a forgotten PIN. It is shown once and cannot be recovered later',
  };

  String get title => switch (this) {
    SetupStep.shopName => 'Shop Name',
    SetupStep.address => 'Address',
    SetupStep.phones => 'Phone Numbers',
    SetupStep.tradePacks => 'What Do You Sell?',
    SetupStep.numbering => 'Bill Numbering',
    SetupStep.pin => 'Set an Owner PIN',
    SetupStep.recoveryCode => 'Write This Down',
  };

  SetupStep get next => isLast ? this : SetupStep.values[index + 1];
  SetupStep get previous => isFirst ? this : SetupStep.values[index - 1];
}
