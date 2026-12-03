import 'package:flutter/material.dart';

import '../../../models/staff_role.dart';

enum ShellDestination {
  counter,
  bills,
  customers,
  suppliers,
  cheques,
  repairs,
  items,
  today,
  reports,
  settings;

  String get label => switch (this) {
    ShellDestination.counter => 'Counter',
    ShellDestination.bills => 'Bills',
    ShellDestination.customers => 'Customers',
    ShellDestination.suppliers => 'Suppliers',
    ShellDestination.cheques => 'Cheques',
    ShellDestination.repairs => 'Repairs',
    ShellDestination.items => 'Items',
    ShellDestination.today => 'Today',
    ShellDestination.reports => 'Reports',
    ShellDestination.settings => 'Settings',
  };

  IconData get icon => switch (this) {
    ShellDestination.counter => Icons.point_of_sale_outlined,
    ShellDestination.bills => Icons.receipt_long_outlined,
    ShellDestination.customers => Icons.people_outline,
    ShellDestination.suppliers => Icons.local_shipping_outlined,
    ShellDestination.cheques => Icons.payments_outlined,
    ShellDestination.repairs => Icons.build_outlined,
    ShellDestination.items => Icons.inventory_2_outlined,
    ShellDestination.today => Icons.today_outlined,
    ShellDestination.reports => Icons.insights_outlined,
    ShellDestination.settings => Icons.settings_outlined,
  };

  IconData get selectedIcon => switch (this) {
    ShellDestination.counter => Icons.point_of_sale,
    ShellDestination.bills => Icons.receipt_long,
    ShellDestination.customers => Icons.people,
    ShellDestination.suppliers => Icons.local_shipping,
    ShellDestination.cheques => Icons.payments,
    ShellDestination.repairs => Icons.build,
    ShellDestination.items => Icons.inventory_2,
    ShellDestination.today => Icons.today,
    ShellDestination.reports => Icons.insights,
    ShellDestination.settings => Icons.settings,
  };

  StaffRole get requiredRole => switch (this) {
    ShellDestination.counter || ShellDestination.repairs => StaffRole.cashier,
    ShellDestination.reports || ShellDestination.settings => StaffRole.owner,
    _ => StaffRole.manager,
  };
}
