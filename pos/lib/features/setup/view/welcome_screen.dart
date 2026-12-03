import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/tap_card.dart';
import '../../settings/controller/cloud_state.dart';
import 'setup_screen.dart';
import 'sign_in_screen.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  Future<void> _open(BuildContext context, Widget screen) => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (BuildContext context) => screen));

  Widget _choice({required IconData icon, required String subtitle, required String title, required VoidCallback onTap}) => TapCard(
    onTap: onTap,
    child: Row(
      children: <Widget>[
        Container(
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.surfaceField, shape: BoxShape.circle),
          height: AppSpacing.touchTarget,
          width: AppSpacing.touchTarget,
          child: Icon(icon, color: AppColors.primary, size: AppSpacing.iconTile),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.sectionHeading),
              const SizedBox(height: AppSpacing.xxs),
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        const Icon(Icons.chevron_right, color: AppColors.textTertiary, size: AppSpacing.iconTile),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool hasDownloadedShop = ref.watch(cloudControllerProvider.select((CloudState cloud) => cloud.isConnected)) && ref.read(setupControllerProvider.notifier).hasDownloadedShop;
    return Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              color: AppColors.surfaceSunken,
              width: AppSpacing.setupRailWidth,
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[PaneHeader(subtitle: 'POINT OF SALE', title: 'Bazaarly')],
              ),
            ),
            const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const PaneHeader(subtitle: 'HOW DO YOU WANT TO START?', title: 'Welcome'),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              _choice(
                                icon: Icons.cloud_download_outlined,
                                onTap: () => unawaited(_open(context, const SignInScreen())),
                                subtitle: hasDownloadedShop
                                    ? '${ref.read(setupControllerProvider.notifier).downloadedProfile.name} is already downloaded to this tablet. Finish choosing the tablet letter and PIN.'
                                    : 'The shop already uses Bazaarly on another tablet or this one was reset. Sign in and everything comes back.',
                                title: hasDownloadedShop ? 'Finish Setting Up This Tablet' : 'Sign In to My Shop',
                              ),
                              if (!hasDownloadedShop) ...<Widget>[
                                const SizedBox(height: AppSpacing.sm),
                                _choice(
                                  icon: Icons.storefront_outlined,
                                  onTap: () => unawaited(_open(context, const SetupScreen())),
                                  subtitle: 'First time with Bazaarly. Enter the shop name, address and phones. Cloud backup can be turned on later in Settings.',
                                  title: 'Start a New Shop',
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
