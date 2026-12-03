import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/app_theme.dart';
import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../../models/admin_account.dart';

class AdminsScreen extends ConsumerStatefulWidget {
  const AdminsScreen({super.key});

  @override
  ConsumerState<AdminsScreen> createState() => _AdminsScreenState();
}

class _AdminsScreenState extends ConsumerState<AdminsScreen> {
  static final DateFormat _dateFormat = DateFormat('dd MMM yy');

  final TextEditingController _emailController = TextEditingController();

  bool _isWorking = false;

  bool get _isValid => _emailController.text.trim().contains('@');

  void _refresh(String _) => setState(() {});

  Future<void> _add() async {
    if (!_isValid || _isWorking) return;
    setState(() => _isWorking = true);
    final String email = _emailController.text.trim();
    final String? problem = await ref.read(adminsControllerProvider.notifier).add(email);
    if (!mounted) return;
    setState(() => _isWorking = false);
    if (problem != null) {
      context.showErrorSnackBar(problem);
      return;
    }
    _emailController.clear();
    context.showSuccessSnackBar('$email can now sign in to Bazaarly Admin');
  }

  Future<void> _remove(AdminAccount admin) async {
    final bool isConfirmed = await ConfirmDialog.show(
      context,
      cancelLabel: 'Keep',
      confirmLabel: 'Remove Admin',
      isDanger: true,
      message: '${admin.email} will no longer be able to sign in here. The account itself stays in Supabase.',
      title: 'Remove ${admin.email}?',
    );
    if (!isConfirmed || !mounted) return;
    final String? problem = await ref.read(adminsControllerProvider.notifier).remove(admin);
    if (!mounted) return;
    problem == null ? context.showSuccessSnackBar('${admin.email} removed') : context.showErrorSnackBar(problem);
  }

  Widget _row(AdminAccount admin, bool isMe) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(admin.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
              const SizedBox(height: AppSpacing.xxs),
              Text('ADDED ${_dateFormat.format(admin.addedAt).toUpperCase()}${isMe ? '  ·  THIS IS YOU' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton(
            onPressed: isMe ? null : () => unawaited(_remove(admin)),
            style: AppTheme.dangerButton,
            child: const Text('Remove', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
    ),
  );

  Widget _list(List<AdminAccount> admins) {
    final String me = (ref.watch(authControllerProvider).valueOrNull ?? '').toLowerCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int index = 0; index < admins.length; index++) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _row(admins[index], admins[index].email.toLowerCase() == me)],
      ],
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<AdminAccount>> admins = ref.watch(adminsControllerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PaneHeader(subtitle: '${admins.valueOrNull?.length ?? 0} PEOPLE CAN SIGN IN HERE', title: 'Admins'),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.screenPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SectionHeader(label: 'ADD AN ADMIN'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: AppTextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            label: 'Email of an Existing Account',
                            onChanged: _refresh,
                            onSubmitted: (String _) => unawaited(_add()),
                            textInputAction: TextInputAction.done,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        SizedBox(
                          width: AppSpacing.actionButtonWidth,
                          child: FilledButton(
                            onPressed: _isValid && !_isWorking ? () => unawaited(_add()) : null,
                            child: _isWorking ? const AppLoader(color: AppColors.textSecondary) : const Text('Add Admin', maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text('Create the account first in Supabase under Authentication, Add user. Shop accounts cannot become admins.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(label: 'PLATFORM ADMINS'),
                admins.when(
                  data: _list,
                  error: (Object error, StackTrace stackTrace) => Text(problemOf(error), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
                  loading: () => const Center(child: AppLoader()),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
