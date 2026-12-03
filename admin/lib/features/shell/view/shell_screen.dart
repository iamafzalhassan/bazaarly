import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../admins/view/admins_screen.dart';
import '../../overview/view/overview_screen.dart';
import '../../payments/view/payments_screen.dart';
import '../../shops/view/shops_screen.dart';
import '../../tablets/view/tablets_screen.dart';
import '../widgets/shell_rail.dart';
import 'shell_destination.dart';

class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  ShellDestination _selected = ShellDestination.overview;

  String? _openShopId;

  void _select(ShellDestination destination) => setState(() {
    _openShopId = null;
    _selected = destination;
  });

  void _openShop(String shopId) => setState(() {
    _openShopId = shopId;
    _selected = ShellDestination.shops;
  });

  Future<void> _signOut() async {
    final bool isConfirmed = await ConfirmDialog.show(
      context,
      cancelLabel: 'Stay Signed In',
      confirmLabel: 'Sign Out',
      isDanger: true,
      message: 'You will need the admin email and password to come back.',
      title: 'Sign out of Bazaarly Admin?',
    );
    if (isConfirmed) await ref.read(authControllerProvider.notifier).signOut();
  }

  Widget _content() => switch (_selected) {
    ShellDestination.overview => OverviewScreen(onOpenShop: _openShop),
    ShellDestination.shops => ShopsScreen(key: ValueKey<String?>(_openShopId), initialShopId: _openShopId),
    ShellDestination.tablets => TabletsScreen(onOpenShop: _openShop),
    ShellDestination.payments => PaymentsScreen(onOpenShop: _openShop),
    ShellDestination.admins => const AdminsScreen(),
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ShellRail(onRefresh: () => refreshAll(ref.invalidate), onSelected: _select, onSignOut: () => unawaited(_signOut()), selected: _selected),
          const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
          Expanded(child: _content()),
        ],
      ),
    ),
  );
}
