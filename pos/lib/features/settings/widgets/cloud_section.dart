import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_config.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/dotted_divider.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/sync_result.dart';
import '../controller/cloud_state.dart';

class CloudSection extends ConsumerStatefulWidget {
  const CloudSection({super.key});

  @override
  ConsumerState<CloudSection> createState() => _CloudSectionState();
}

class _CloudSectionState extends ConsumerState<CloudSection> {
  static final DateFormat _timeFormat = DateFormat('dd MMM h:mm a');

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _keyController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();

  bool _isWorking = false;

  bool get _isValid => _url.startsWith('https://') && _anonKey.isNotEmpty && _emailController.text.contains('@') && _passwordController.text.length >= 6;

  String get _anonKey => AppConfig.hasSupabase ? AppConfig.supabaseAnonKey : _keyController.text.trim();
  String get _url => AppConfig.hasSupabase ? AppConfig.supabaseUrl : _urlController.text.trim();

  void _refresh(String _) => setState(() {});

  Future<void> _connect({required bool isNewAccount}) async {
    if (!_isValid || _isWorking) return;
    setState(() => _isWorking = true);
    final String? problem = await ref.read(cloudControllerProvider.notifier).connect(anonKey: _anonKey, email: _emailController.text, isNewAccount: isNewAccount, password: _passwordController.text, url: _url);
    if (!mounted) return;
    setState(() => _isWorking = false);
    problem == null ? context.showSuccessSnackBar('Cloud backup is on. This tablet is synced.') : context.showErrorSnackBar(problem);
  }

  Future<void> _sync() async {
    final String? problem = await ref.read(cloudControllerProvider.notifier).sync();
    if (!mounted) return;
    problem == null ? context.showSuccessSnackBar('Synced') : context.showErrorSnackBar(problem);
  }

  Future<void> _setRevoked(CloudDevice device) async {
    final String? problem = await ref.read(cloudControllerProvider.notifier).setRevoked(device, isRevoked: !device.isRevoked);
    if (problem != null && mounted) context.showErrorSnackBar(problem);
  }

  Widget _text(TextEditingController controller, String label, {bool obscure = false, TextInputType? keyboardType}) =>
      AppTextField(controller: controller, keyboardType: keyboardType, label: label, obscureText: obscure, onChanged: _refresh, textInputAction: TextInputAction.next);

  Widget _signInForm() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      const Text('Back up everything to your own Supabase project and keep several tablets in step. Use the same shop account on every tablet.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      const SizedBox(height: AppSpacing.md),
      if (!AppConfig.hasSupabase) ...<Widget>[
        _text(_urlController, 'Project URL, like https://abcd.supabase.co', keyboardType: TextInputType.url),
        const SizedBox(height: AppSpacing.md),
        _text(_keyController, 'Anon Public Key'),
        const SizedBox(height: AppSpacing.md),
      ],
      Row(
        children: <Widget>[
          Expanded(child: _text(_emailController, 'Shop Account Email', keyboardType: TextInputType.emailAddress)),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: _text(_passwordController, 'Password (6+ Characters)', obscure: true)),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      SheetActions(
        primary: FilledButton(
          onPressed: _isValid && !_isWorking ? () => unawaited(_connect(isNewAccount: false)) : null,
          child: _isWorking ? const AppLoader(color: AppColors.textSecondary) : const Text('Sign In', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        secondary: OutlinedButton(
          onPressed: _isValid && !_isWorking ? () => unawaited(_connect(isNewAccount: true)) : null,
          child: const Text('Create Shop Account', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    ],
  );

  Widget _deviceRow(CloudDevice device) {
    final bool isThis = device.id == ref.read(cloudControllerProvider.notifier).deviceId;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(isThis ? '${device.name}  ·  THIS TABLET' : device.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
                const SizedBox(height: AppSpacing.xxs),
                Text('LAST SEEN ${_timeFormat.format(device.lastSeen).toUpperCase()}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
              ],
            ),
          ),
          if (!isThis) const SizedBox(width: AppSpacing.md),
          if (!isThis)
            TextButton(
              onPressed: () => unawaited(_setRevoked(device)),
              child: Text(
                device.isRevoked ? 'Unlock' : 'Lock Tablet',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.button.copyWith(color: device.isRevoked ? AppColors.primary : AppColors.danger),
              ),
            ),
        ],
      ),
    );
  }

  Widget _connected(CloudState cloud) {
    final DateTime? lastSyncAt = cloud.lastSyncAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Signed in as ${cloud.email ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listPrimary),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          cloud.error ?? (lastSyncAt == null ? 'Not synced yet' : 'Last synced ${_timeFormat.format(lastSyncAt)}. Syncs every 5 minutes.'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: cloud.error == null ? AppTextStyles.listSecondary : AppTextStyles.errorHint,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: <Widget>[
            Expanded(
              child: FilledButton(
                onPressed: cloud.isSyncing ? null : () => unawaited(_sync()),
                child: cloud.isSyncing ? const AppLoader(color: AppColors.textSecondary) : const Text('Sync Now', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: OutlinedButton(
                onPressed: () => unawaited(ref.read(cloudControllerProvider.notifier).disconnect()),
                child: const Text('Sign Out of Cloud', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
        if (cloud.devices.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          const Text('TABLETS ON THIS SHOP ACCOUNT', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
          for (final (int index, CloudDevice device) in cloud.devices.indexed) ...<Widget>[if (index > 0) const DottedDivider(color: AppColors.divider), _deviceRow(device)],
          const Text('Lock a lost or stolen tablet. It stops working the next time it goes online.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
        ],
      ],
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _keyController.dispose();
    _passwordController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CloudState cloud = ref.watch(cloudControllerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionHeader(label: 'CLOUD BACKUP AND SYNC'),
        cloud.isConnected ? _connected(cloud) : _signInForm(),
      ],
    );
  }
}
