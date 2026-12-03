import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';

class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({super.key, this.isDanger = false, required this.cancelLabel, required this.confirmLabel, required this.title, required this.content});

  final bool isDanger;

  final String cancelLabel;
  final String confirmLabel;
  final String title;

  final Widget content;

  static Future<bool> show(BuildContext context, {bool isDanger = false, required String cancelLabel, required String confirmLabel, String? message, required String title, Widget? content}) async {
    final bool? isConfirmed = await showDialog<bool>(
      builder: (BuildContext context) => ConfirmDialog(
        cancelLabel: cancelLabel,
        confirmLabel: confirmLabel,
        content: content ?? Text(message ?? '', style: AppTextStyles.body),
        isDanger: isDanger,
        title: title,
      ),
      context: context,
    );
    return isConfirmed ?? false;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    actions: <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(cancelLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: isDanger ? AppTheme.dangerFilledButton : null,
              child: Text(confirmLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    ],
    actionsPadding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.xl),
    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
    content: content,
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.sectionHeading),
  );
}
