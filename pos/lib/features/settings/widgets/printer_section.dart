import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/segmented_choice.dart';
import '../../../core/widgets/selectable_tile.dart';
import '../../../models/thermal_paper.dart';
import '../controller/printer_setup_state.dart';

class PrinterSection extends StatelessWidget {
  const PrinterSection({super.key, required this.state, required this.onSelectDevice, required this.onPaperChanged, required this.onRefresh, required this.onTestPrint});

  static const int _deviceColumns = 2;

  final PrinterSetupState state;

  final ValueChanged<BluetoothInfo> onSelectDevice;
  final ValueChanged<ThermalPaper> onPaperChanged;

  final VoidCallback onRefresh;
  final VoidCallback onTestPrint;

  Widget _devices() {
    if (state.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Center(child: AppLoader()),
      );
    }
    if (state.devices.isEmpty) return const Text('No paired printers found. Pair the printer in the tablet Bluetooth settings first, then tap Refresh.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double tileWidth = (constraints.maxWidth - AppSpacing.md * (_deviceColumns - 1)) / _deviceColumns;
        return Wrap(
          runSpacing: AppSpacing.md,
          spacing: AppSpacing.md,
          children: <Widget>[
            for (final BluetoothInfo device in state.devices)
              SizedBox(
                width: tileWidth,
                child: SelectableTile(isSelected: device.macAdress == state.settings.address, onTap: () => onSelectDevice(device), subtitle: device.macAdress, title: device.name),
              ),
          ],
        );
      },
    );
  }

  Widget _subheading(String label, {Widget? trailing}) => SizedBox(
    height: AppSpacing.touchTarget,
    child: Row(
      children: <Widget>[
        Expanded(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
        ),
        ?trailing,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const SectionHeader(label: 'BILL PRINTER'),
      _subheading('PAPER WIDTH'),
      SegmentedChoice<ThermalPaper>(labelOf: (ThermalPaper paper) => paper.label, onSelected: onPaperChanged, options: ThermalPaper.values, selected: state.settings.paper),
      const SizedBox(height: AppSpacing.lg),
      _subheading(
        'PAIRED PRINTERS',
        trailing: TextButton.icon(
          icon: const Icon(Icons.refresh, size: AppSpacing.iconButton),
          label: const Text('Refresh', maxLines: 1, overflow: TextOverflow.ellipsis),
          onPressed: state.isLoading ? null : onRefresh,
        ),
      ),
      _devices(),
      const SizedBox(height: AppSpacing.lg),
      if (!state.settings.hasDevice) const Text('Choose a printer, or bills will be saved without printing.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
      if (state.settings.hasDevice) Text('Bills print on ${state.settings.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      const SizedBox(height: AppSpacing.md),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton(
            onPressed: state.settings.hasDevice && !state.isTesting ? onTestPrint : null,
            child: state.isTesting ? const AppLoader(color: AppColors.textSecondary) : const Text('Test Print', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    ],
  );
}
