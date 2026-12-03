enum StaffRole {
  cashier,
  manager,
  owner;

  String get label => switch (this) {
    StaffRole.cashier => 'Cashier',
    StaffRole.manager => 'Manager',
    StaffRole.owner => 'Owner',
  };

  bool canReach(StaffRole required) => index >= required.index;

  static StaffRole fromName(String name) => StaffRole.values.where((StaffRole role) => role.name == name).firstOrNull ?? StaffRole.cashier;
}
