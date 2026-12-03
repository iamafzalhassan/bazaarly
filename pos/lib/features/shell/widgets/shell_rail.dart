import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../view/shell_destination.dart';

class ShellRail extends StatelessWidget {
  const ShellRail({super.key, this.signedInName, required this.destinations, required this.selected, required this.onSelected, required this.onLock});

  final String? signedInName;

  final List<ShellDestination> destinations;

  final ShellDestination selected;

  final ValueChanged<ShellDestination> onSelected;

  final VoidCallback onLock;

  Widget _button({bool isDanger = false, required IconData icon, required bool isSelected, required String label, required VoidCallback onTap}) => Semantics(
    button: true,
    label: label,
    selected: isSelected,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(color: isSelected ? AppColors.primary : Colors.transparent, shape: BoxShape.circle),
              height: AppSpacing.iconButtonSize,
              width: AppSpacing.iconButtonSize,
              child: Icon(icon, color: isSelected ? AppColors.primaryOn : (isDanger ? AppColors.danger : AppColors.textSecondary), size: AppSpacing.iconTile),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: isSelected || isDanger ? AppTextStyles.overline.copyWith(color: isDanger ? AppColors.danger : AppColors.primary) : AppTextStyles.overline,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _destination(ShellDestination destination) {
    final bool isSelected = destination == selected;
    return _button(icon: isSelected ? destination.selectedIcon : destination.icon, isSelected: isSelected, label: destination.label, onTap: () => onSelected(destination));
  }

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.surfaceSunken,
    width: AppSpacing.railWidth,
    child: Column(
      children: <Widget>[
        SizedBox(
          height: AppSpacing.appBarHeight,
          child: Center(
            child: Container(
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
              height: AppSpacing.iconButtonSize,
              width: AppSpacing.iconButtonSize,
              child: Text('B', maxLines: 1, style: AppTextStyles.sectionHeading.copyWith(color: AppColors.primaryOn)),
            ),
          ),
        ),
        Expanded(
          child: Column(
            children: <Widget>[
              for (final ShellDestination destination in destinations)
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: _destination(destination)),
                ),
            ],
          ),
        ),
        if (signedInName != null) _button(icon: Icons.logout, isDanger: true, isSelected: false, label: 'Sign Out', onTap: onLock),
        const SizedBox(height: AppSpacing.sm),
      ],
    ),
  );
}
