import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dotted_divider.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isWorking = false;

  String? _problem;

  bool get _isValid => _emailController.text.contains('@') && _passwordController.text.length >= 6;

  void _refresh(String _) => setState(() => _problem = null);

  Future<void> _signIn() async {
    if (!_isValid || _isWorking) return;
    setState(() {
      _isWorking = true;
      _problem = null;
    });
    final String? problem = await ref.read(authControllerProvider.notifier).signIn(email: _emailController.text, password: _passwordController.text);
    if (!mounted) return;
    setState(() {
      _isWorking = false;
      _problem = problem;
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? problem = _problem;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.divider),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  color: AppColors.surfaceCard,
                ),
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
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
                        const SizedBox(width: AppSpacing.md),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text('Bazaarly Admin', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.screenTitle),
                              SizedBox(height: AppSpacing.xxs),
                              Text('FOR THE PEOPLE WHO RUN BAZAARLY', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const DottedDivider(),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: AppTextField(autofocus: true, controller: _emailController, keyboardType: TextInputType.emailAddress, label: 'Admin Email', onChanged: _refresh, textInputAction: TextInputAction.next),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: AppTextField(controller: _passwordController, label: 'Password', obscureText: true, onChanged: _refresh, onSubmitted: (String _) => unawaited(_signIn()), textInputAction: TextInputAction.done),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(problem ?? 'Only accounts listed as platform admins can sign in. Shop accounts cannot.', maxLines: 2, overflow: TextOverflow.ellipsis, style: problem == null ? AppTextStyles.listSecondary : AppTextStyles.errorHint),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton(
                      onPressed: _isValid && !_isWorking ? () => unawaited(_signIn()) : null,
                      child: _isWorking ? const AppLoader(color: AppColors.textSecondary) : const Text('Sign In', maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
