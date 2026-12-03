import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';

class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({super.key, required this.options, required this.labelOf, required this.selected, required this.onSelected});

  final List<T> options;

  final String Function(T option) labelOf;

  final T selected;

  final ValueChanged<T> onSelected;

  Widget _segment(T option) {
    final bool isSelected = option == selected;
    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
          color: isSelected ? AppColors.primary : Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
            onTap: () => onSelected(option),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Text(
                  labelOf(option),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.button.copyWith(color: isSelected ? AppColors.primaryOn : AppColors.textSecondary),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppSpacing.radiusButton), color: AppColors.surfaceField),
    height: AppSpacing.controlHeight,
    padding: const EdgeInsets.all(AppSpacing.xs),
    child: Row(children: <Widget>[for (final T option in options) _segment(option)]),
  );
}
