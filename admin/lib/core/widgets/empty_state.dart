import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.message, required this.title, required this.icon});

  final String message;
  final String title;

  final IconData icon;

  Widget _content() => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.surfaceField, shape: BoxShape.circle),
            height: AppSpacing.emptyStateIcon,
            width: AppSpacing.emptyStateIcon,
            child: Icon(icon, color: AppColors.textTertiary, size: AppSpacing.iconEmptyState),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
          const SizedBox(height: AppSpacing.sm),
          Text(message, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary, textAlign: TextAlign.center),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) => constraints.hasBoundedHeight
        ? SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight, minWidth: constraints.maxWidth),
              child: Center(child: _content()),
            ),
          )
        : Center(child: _content()),
  );
}
