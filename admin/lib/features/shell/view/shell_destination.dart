import 'package:flutter/material.dart';

enum ShellDestination {
  overview,
  shops,
  tablets,
  payments,
  admins;

  String get label => switch (this) {
    ShellDestination.overview => 'Overview',
    ShellDestination.shops => 'Shops',
    ShellDestination.tablets => 'Tablets',
    ShellDestination.payments => 'Payments',
    ShellDestination.admins => 'Admins',
  };

  IconData get icon => switch (this) {
    ShellDestination.overview => Icons.space_dashboard_outlined,
    ShellDestination.shops => Icons.storefront_outlined,
    ShellDestination.tablets => Icons.tablet_android_outlined,
    ShellDestination.payments => Icons.payments_outlined,
    ShellDestination.admins => Icons.admin_panel_settings_outlined,
  };

  IconData get selectedIcon => switch (this) {
    ShellDestination.overview => Icons.space_dashboard,
    ShellDestination.shops => Icons.storefront,
    ShellDestination.tablets => Icons.tablet_android,
    ShellDestination.payments => Icons.payments,
    ShellDestination.admins => Icons.admin_panel_settings,
  };
}
