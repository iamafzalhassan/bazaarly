import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../view/shell_destination.dart';

class ShellRail extends StatelessWidget {
  const ShellRail({super.key, required this.selected, required this.onSelected, required this.onRefresh, required this.onSignOut});

  final ShellDestination selected;

  final ValueChanged<ShellDestination> onSelected;

  final VoidCallback onRefresh;
  final VoidCallback onSignOut;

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
              child: Text(
                'B',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.sectionHeading.copyWith(color: AppColors.primaryOn),
              ),
            ),
          ),
        ),
        for (final ShellDestination destination in ShellDestination.values)
          _button(icon: destination == selected ? destination.selectedIcon : destination.icon, isSelected: destination == selected, label: destination.label, onTap: () => onSelected(destination)),
        const Spacer(),
        _button(icon: Icons.refresh, isSelected: false, label: 'Refresh', onTap: onRefresh),
        _button(icon: Icons.logout, isDanger: true, isSelected: false, label: 'Sign Out', onTap: onSignOut),
        const SizedBox(height: AppSpacing.sm),
      ],
    ),
  );
}
