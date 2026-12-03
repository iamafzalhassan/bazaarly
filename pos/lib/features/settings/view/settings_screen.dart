import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../models/shop_profile.dart';
import '../../../models/staff_member.dart';
import '../../../models/thermal_paper.dart';
import '../../../models/trade_pack.dart';
import '../../../printing/print_outcome.dart';
import '../controller/printer_setup_state.dart';
import '../widgets/change_pin_sheet.dart';
import '../widgets/cloud_section.dart';
import '../widgets/data_section.dart';
import '../widgets/printer_section.dart';
import '../widgets/shop_details_section.dart';
import '../widgets/staff_section.dart';
import '../widgets/staff_sheet.dart';
import '../widgets/tax_section.dart';
import '../widgets/trade_packs_section.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Future<void> _refresh() async {
    if (kIsWeb) return;
    final bool isReady = await ref.read(printerControllerProvider.notifier).refreshDevices();
    if (!isReady && mounted) context.showErrorSnackBar('Bluetooth is off or not allowed. Turn it on to see paired printers.');
  }

  void _selectDevice(BluetoothInfo device) => unawaited(ref.read(printerControllerProvider.notifier).selectDevice(device));

  void _selectPaper(ThermalPaper paper) => unawaited(ref.read(printerControllerProvider.notifier).selectPaper(paper));

  void _togglePack(TradePack pack) => unawaited(ref.read(settingsControllerProvider.notifier).toggleTradePack(pack));

  Future<void> _testPrint() async {
    final PrintOutcome outcome = await ref.read(printerControllerProvider.notifier).printTest();
    if (!mounted) return;
    outcome.isSent ? context.showSuccessSnackBar(outcome.testMessage) : context.showErrorSnackBar(outcome.testMessage);
  }

  Future<bool> _saveDetails(ShopProfile profile) async {
    try {
      await ref.read(settingsControllerProvider.notifier).saveDetails(profile);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The shop details could not be saved. Try again.');
      return false;
    }
    if (mounted) context.showSuccessSnackBar('Shop details saved');
    return true;
  }

  Future<bool> _saveTax(ShopProfile profile) async {
    try {
      await ref.read(settingsControllerProvider.notifier).save(profile);
    } catch (_) {
      if (mounted) context.showErrorSnackBar('The tax settings could not be saved. Try again.');
      return false;
    }
    if (mounted) context.showSuccessSnackBar('Tax settings saved');
    return true;
  }

  Future<void> _editStaff(StaffMember? member) => showModalBottomSheet<void>(
    builder: (BuildContext context) => StaffSheet(
      member: member,
      onSave: (StaffMember updated, String? pin) => ref.read(staffControllerProvider.notifier).save(updated, pin: pin),
      staffId: member?.id ?? ref.read(staffControllerProvider.notifier).newId(),
    ),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<void> _changePin() => showModalBottomSheet<void>(
    builder: (BuildContext context) => ChangePinSheet(onChange: _confirmPinChange),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    context: context,
    isScrollControlled: true,
  );

  Future<bool> _confirmPinChange(String currentPin, String newPin) async {
    final bool isChanged = await ref.read(ownerSessionControllerProvider.notifier).changePin(currentPin: currentPin, newPin: newPin);
    if (isChanged && mounted) context.showSuccessSnackBar('Owner PIN changed');
    return isChanged;
  }

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(_refresh));
  }

  @override
  Widget build(BuildContext context) {
    final PrinterSetupState printer = ref.watch(printerControllerProvider);
    final ShopProfile profile = ref.watch(settingsControllerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: profile.name, title: 'Settings'),
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    ShopDetailsSection(key: ValueKey<String>('details-${profile.name}-${profile.addressLine}-${profile.phones.join()}-${profile.invoicePrefix}-${profile.deviceId}'), onSave: _saveDetails, profile: profile),
                    const SizedBox(height: AppSpacing.xl),
                    TradePacksSection(onToggle: _togglePack, selected: profile.tradePacks),
                    const SizedBox(height: AppSpacing.xl),
                    PrinterSection(onPaperChanged: _selectPaper, onRefresh: () => unawaited(_refresh()), onSelectDevice: _selectDevice, onTestPrint: () => unawaited(_testPrint()), state: printer),
                    const SizedBox(height: AppSpacing.xl),
                    const CloudSection(),
                    const SizedBox(height: AppSpacing.xl),
                    const DataSection(),
                    const SizedBox(height: AppSpacing.xl),
                    TaxSection(key: ValueKey<String>('tax-${profile.taxMode.name}-${profile.vatNumber}-${profile.tin}-${profile.ssclThresholdCents}-${profile.vatThresholdCents}'), onSave: _saveTax, profile: profile),
                    const SizedBox(height: AppSpacing.xl),
                    StaffSection(onAdd: () => unawaited(_editStaff(null)), onEdit: (StaffMember member) => unawaited(_editStaff(member)), staff: ref.watch(staffControllerProvider).valueOrNull ?? <StaffMember>[]),
                    const SizedBox(height: AppSpacing.xl),
                    const SectionHeader(label: 'OWNER PIN'),
                    const Text('The owner PIN opens everything. Reports and settings need the owner PIN.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                    const SizedBox(height: AppSpacing.md),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: AppSpacing.actionButtonWidth,
                        child: OutlinedButton(
                          onPressed: () => unawaited(_changePin()),
                          child: const Text('Change PIN', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
