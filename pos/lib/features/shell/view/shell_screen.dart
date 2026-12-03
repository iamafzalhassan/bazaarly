import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../models/shop_profile.dart';
import '../../../models/staff_member.dart';
import '../../../models/staff_role.dart';
import '../../../models/trade_pack.dart';
import '../../bills/view/bills_screen.dart';
import '../../cheques/view/cheques_screen.dart';
import '../../counter/view/counter_screen.dart';
import '../../customers/view/customers_screen.dart';
import '../../items/view/items_screen.dart';
import '../../repairs/view/repairs_screen.dart';
import '../../reports/view/reports_screen.dart';
import '../../settings/controller/cloud_state.dart';
import '../../settings/view/settings_screen.dart';
import '../../suppliers/view/suppliers_screen.dart';
import '../../today/view/today_screen.dart';
import '../widgets/owner_gate.dart';
import '../widgets/shell_rail.dart';
import 'shell_destination.dart';

class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  static const Duration _backgroundGrace = Duration(minutes: 1);
  static const Duration _idleCheckInterval = Duration(minutes: 1);
  static const Duration _syncInterval = Duration(minutes: 5);

  static final DateFormat _dayFormat = DateFormat('dd MMM yyyy');

  late final AppLifecycleListener _lifecycle;

  ShellDestination _selected = ShellDestination.counter;

  DateTime? _backgroundedAt;

  Timer? _idleTimer;
  Timer? _syncTimer;

  void _select(ShellDestination destination) => setState(() => _selected = destination);

  void _lock() {
    ref.read(ownerSessionControllerProvider.notifier).lock();
    setState(() => _selected = ShellDestination.counter);
  }

  Future<bool> _signIn(String pin) async {
    final StaffMember? member = await ref.read(ownerSessionControllerProvider.notifier).signIn(pin);
    if (member == null) return false;
    if (member.role.canReach(_selected.requiredRole)) return true;
    if (mounted) context.showErrorSnackBar('${member.name} is signed in, but ${_selected.label} needs a ${_selected.requiredRole.label.toLowerCase()} PIN.');
    return true;
  }

  void _startTimers() {
    _syncTimer?.cancel();
    _idleTimer?.cancel();
    _syncTimer = Timer.periodic(_syncInterval, (Timer _) => _sync());
    _idleTimer = Timer.periodic(_idleCheckInterval, (Timer _) => ref.read(ownerSessionControllerProvider.notifier).lockIfIdle());
  }

  void _sync() => unawaited(ref.read(cloudControllerProvider.notifier).sync());

  void _onBackground() {
    _backgroundedAt ??= DateTime.now();
    _syncTimer?.cancel();
    _idleTimer?.cancel();
  }

  void _onResume() {
    final DateTime? backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (backgroundedAt != null && DateTime.now().difference(backgroundedAt) >= _backgroundGrace) ref.read(ownerSessionControllerProvider.notifier).lock();
    ref.read(ownerSessionControllerProvider.notifier).lockIfIdle();
    _startTimers();
    _sync();
  }

  void _onSessionChanged(StaffMember? previous, StaffMember? next) {
    if (previous == null || !previous.role.canReach(StaffRole.manager)) return;
    if (next != null && next.role.canReach(previous.role)) return;
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  void _onRevokedChanged(bool? wasRevoked, bool isRevoked) {
    if (!isRevoked) return;
    ref.read(ownerSessionControllerProvider.notifier).lock();
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  }

  bool _canOpen(ShellDestination destination, StaffMember? member, bool hasStaff) {
    if (destination.requiredRole == StaffRole.cashier) return !hasStaff || member != null;
    return member != null && member.role.canReach(destination.requiredRole);
  }

  Widget _content(ShellDestination destination, StaffMember? member, bool? hasStaff) {
    if (hasStaff == null) return const Center(child: AppLoader());
    if (!_canOpen(destination, member, hasStaff)) {
      return OwnerGate(
        key: ValueKey<String>('${destination.name}-${member?.id}'),
        lockSecondsLeft: () => ref.read(ownerSessionControllerProvider.notifier).lockSecondsLeft,
        onRecover: (String code, String newPin) => ref.read(ownerSessionControllerProvider.notifier).resetWithRecoveryCode(code: code, newPin: newPin),
        onSubmit: _signIn,
        subtitle: destination.requiredRole == StaffRole.cashier ? 'SIGN IN TO START BILLING' : '${destination.requiredRole.label.toUpperCase()} PIN NEEDED',
        title: destination.label,
      );
    }
    return switch (destination) {
      ShellDestination.counter => const CounterScreen(),
      ShellDestination.bills => const BillsScreen(),
      ShellDestination.customers => const CustomersScreen(),
      ShellDestination.suppliers => const SuppliersScreen(),
      ShellDestination.cheques => const ChequesScreen(),
      ShellDestination.repairs => const RepairsScreen(),
      ShellDestination.items => const ItemsScreen(),
      ShellDestination.today => const TodayScreen(),
      ShellDestination.reports => const ReportsScreen(),
      ShellDestination.settings => const SettingsScreen(),
    };
  }

  Widget _banner(String text, Color color) => Container(
    color: color,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding, vertical: AppSpacing.sm),
    child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.snack),
  );

  Widget _revoked(CloudState cloud) {
    final String? error = cloud.error;
    return Scaffold(
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            cloud.isSuspended
                ? const EmptyState(icon: Icons.pause_circle_outline, message: 'Bazaarly has paused this shop account, so the tablets cannot be used. Call Bazaarly to switch it back on, then check again.', title: 'This shop is paused')
                : const EmptyState(icon: Icons.lock_outline, message: 'This tablet was locked, by the owner from another tablet or by Bazaarly. Ask for it to be unlocked, then check again.', title: 'This tablet is locked'),
            if (error != null) ...<Widget>[Text(error, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint, textAlign: TextAlign.center), const SizedBox(height: AppSpacing.md)],
            SizedBox(
              width: AppSpacing.actionButtonWidth,
              child: FilledButton(
                onPressed: cloud.isSyncing ? null : _sync,
                child: cloud.isSyncing ? const AppLoader(color: AppColors.textSecondary) : const Text('Check Again', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _onBackground, onPause: _onBackground, onResume: _onResume);
    _startTimers();
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _idleTimer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<StaffMember?>(ownerSessionControllerProvider, _onSessionChanged);
    ref.listen<bool>(cloudControllerProvider.select((CloudState cloud) => cloud.isRevoked || cloud.isSuspended), _onRevokedChanged);
    final CloudState cloud = ref.watch(cloudControllerProvider);
    if (cloud.isRevoked || cloud.isSuspended) return _revoked(cloud);
    final DateTime? paidUntil = cloud.paidUntil;
    final StaffMember? member = ref.watch(ownerSessionControllerProvider);
    final bool? hasStaff = ref.watch(staffControllerProvider.select((AsyncValue<List<StaffMember>> staff) => staff.hasError ? true : staff.valueOrNull?.any((StaffMember entry) => entry.isActive)));
    final bool hasRepairs = ref.watch(settingsControllerProvider.select((ShopProfile profile) => profile.hasPack(TradePack.repairs)));
    final List<ShellDestination> destinations = ShellDestination.values.where((ShellDestination destination) => destination != ShellDestination.repairs || hasRepairs).toList();
    final ShellDestination selected = destinations.contains(_selected) ? _selected : ShellDestination.counter;
    return Scaffold(
      body: SafeArea(
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (PointerDownEvent _) => ref.read(ownerSessionControllerProvider.notifier).touch(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ShellRail(destinations: destinations, onLock: _lock, onSelected: _select, selected: selected, signedInName: member?.name),
              const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (cloud.isOverdue && paidUntil != null) _banner('BAZAARLY SUBSCRIPTION WAS PAID UNTIL ${_dayFormat.format(paidUntil).toUpperCase()}  ·  PLEASE PAY TO KEEP THE TABLETS RUNNING', AppColors.danger),
                    if (ref.watch(dayClosedProvider).valueOrNull ?? false) _banner('TODAY IS CLOSED  ·  NO SALES OR CASH MOVES UNTIL A MANAGER REOPENS IT ON THE TODAY SCREEN', AppColors.surfaceInverse),
                    Expanded(child: _content(selected, member, hasStaff)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
