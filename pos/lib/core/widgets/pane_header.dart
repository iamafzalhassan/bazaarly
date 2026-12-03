import 'package:flutter/material.dart';

import '../constants/app_spacing.dart';
import '../constants/app_text_styles.dart';

class PaneHeader extends StatelessWidget {
  const PaneHeader({super.key, required this.title, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;

  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: AppSpacing.appBarHeight,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.screenTitle),
                if (subtitle != null) const SizedBox(height: AppSpacing.xxs),
                if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
              ],
            ),
          ),
          if (trailing != null) const SizedBox(width: AppSpacing.md),
          ?trailing,
        ],
      ),
    ),
  );
}
