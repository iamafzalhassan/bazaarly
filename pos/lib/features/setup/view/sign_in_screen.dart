import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_config.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/formatters/upper_case_formatter.dart';
import '../../../core/utils/invoice_number_generator.dart';
import '../../../core/utils/soft_keyboard.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_loader.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/code_box.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/pin_boxes.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../models/shop_profile.dart';
import '../controller/join_step.dart';
import '../widgets/setup_step_list.dart';
import 'setup_screen.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _keyController = TextEditingController();
  final TextEditingController _letterController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();

  bool _hasNoShop = false;
  bool _isWorking = false;

  String _recoveryCode = '';

  Set<String> _usedLetters = <String>{};

  JoinStep _step = JoinStep.account;

  bool get _canAdvance => switch (_step) {
    JoinStep.account => _url.startsWith('https://') && _anonKey.isNotEmpty && _emailController.text.contains('@') && _passwordController.text.length >= 6,
    JoinStep.letter => Validators.isValidDeviceId(_letter) && !_usedLetters.contains(_letter),
    JoinStep.pin => Validators.isValidPin(_pinController.text),
    JoinStep.recoveryCode => true,
  };

  String get _anonKey => AppConfig.hasSupabase ? AppConfig.supabaseAnonKey : _keyController.text.trim();
  String get _letter => _letterController.text.trim().toUpperCase();
  String get _url => AppConfig.hasSupabase ? AppConfig.supabaseUrl : _urlController.text.trim();

  void _refresh(String _) => setState(() {});

  Future<void> _next() async {
    if (!_canAdvance || _isWorking) return;
    switch (_step) {
      case JoinStep.account:
        await _signIn();
      case JoinStep.letter:
        setState(() => _step = JoinStep.pin);
      case JoinStep.pin:
        await _finish();
      case JoinStep.recoveryCode:
        SoftKeyboard.dismiss();
        await ref.read(setupControllerProvider.notifier).markComplete();
        if (mounted) unawaited(Navigator.of(context).pushAndRemoveUntil(Routes.shell(), (Route<dynamic> route) => false));
    }
  }

  Future<void> _signIn() async {
    SoftKeyboard.dismiss();
    setState(() {
      _hasNoShop = false;
      _isWorking = true;
    });
    final String? problem = await ref.read(setupControllerProvider.notifier).signIn(anonKey: _anonKey, email: _emailController.text, password: _passwordController.text, url: _url);
    if (!mounted) return;
    if (problem != null) {
      setState(() => _isWorking = false);
      context.showErrorSnackBar(problem);
      return;
    }
    final ShopProfile profile = ref.read(setupControllerProvider.notifier).downloadedProfile;
    if (profile.name.trim().isEmpty) {
      setState(() {
        _hasNoShop = true;
        _isWorking = false;
      });
      return;
    }
    await _openLetterStep();
  }

  Future<void> _openLetterStep() async {
    Set<String> used = <String>{};
    try {
      used = await ref.read(setupControllerProvider.notifier).usedLetters();
    } catch (_) {
      used = <String>{};
    }
    if (!mounted) return;
    setState(() {
      _isWorking = false;
      _letterController.text = ref.read(setupControllerProvider.notifier).firstFreeLetter(used);
      _step = JoinStep.letter;
      _usedLetters = used;
    });
  }

  Future<void> _finish() async {
    SoftKeyboard.dismiss();
    setState(() => _isWorking = true);
    final String code;
    try {
      code = await ref.read(setupControllerProvider.notifier).finishJoined(deviceLetter: _letter, pin: _pinController.text);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isWorking = false);
      context.showErrorSnackBar('This tablet could not be set up. Try again.');
      return;
    }
    if (!mounted) return;
    setState(() {
      _isWorking = false;
      _recoveryCode = code;
      _step = JoinStep.recoveryCode;
    });
  }

  void _back() {
    if (_step == JoinStep.account) {
      unawaited(Navigator.of(context).maybePop());
      return;
    }
    if (_step == JoinStep.pin) setState(() => _step = JoinStep.letter);
  }

  Future<void> _startNewShop() => Navigator.of(context).pushReplacement<void, void>(MaterialPageRoute<void>(builder: (BuildContext context) => const SetupScreen()));

  Widget _text(TextEditingController controller, String label, {bool autofocus = false, bool isObscured = false, TextInputType? keyboardType}) =>
      AppTextField(autofocus: autofocus, controller: controller, keyboardType: keyboardType, label: label, obscureText: isObscured, onChanged: _refresh, onSubmitted: (String _) => unawaited(_next()), textInputAction: TextInputAction.next);

  Widget _stepFrame(List<Widget> children) => Column(
    key: ValueKey<JoinStep>(_step),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(_step.hint, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      const SizedBox(height: AppSpacing.xl),
      ...children,
    ],
  );

  Widget _accountStep() => _stepFrame(<Widget>[
    if (!AppConfig.hasSupabase) ...<Widget>[
      _text(_urlController, 'Project URL, like https://abcd.supabase.co', keyboardType: TextInputType.url),
      const SizedBox(height: AppSpacing.md),
      _text(_keyController, 'Anon Public Key'),
      const SizedBox(height: AppSpacing.md),
    ],
    Row(
      children: <Widget>[
        Expanded(child: _text(_emailController, 'Shop Account Email', autofocus: true, keyboardType: TextInputType.emailAddress)),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: _text(_passwordController, 'Password', isObscured: true)),
      ],
    ),
    if (_isWorking) ...<Widget>[
      const SizedBox(height: AppSpacing.sm),
      const Row(
        children: <Widget>[
          AppLoader(),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text('Downloading your shop. With a lot of history this can take a minute.', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
          ),
        ],
      ),
    ],
    if (_hasNoShop) ...<Widget>[
      const SizedBox(height: AppSpacing.sm),
      const Text('This account has no shop yet. Set the shop up now and it will be backed up to this account.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
      const SizedBox(height: AppSpacing.md),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: AppSpacing.actionButtonWidth,
          child: OutlinedButton(
            onPressed: () => unawaited(_startNewShop()),
            child: const Text('Set Up the Shop', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    ],
  ]);

  Widget _letterStep() {
    final ShopProfile profile = ref.read(setupControllerProvider.notifier).downloadedProfile;
    final bool isTaken = _usedLetters.contains(_letter);
    final List<String> used = _usedLetters.toList()..sort();
    return _stepFrame(<Widget>[
      Text('SIGNED IN TO ${profile.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline),
      const SizedBox(height: AppSpacing.md),
      AppTextField(
        autofocus: true,
        controller: _letterController,
        inputFormatters: const <TextInputFormatter>[UpperCaseFormatter()],
        label: 'Tablet Letter',
        maxLength: 1,
        onChanged: _refresh,
        onSubmitted: (String _) => unawaited(_next()),
        selectAllOnFocus: true,
        textCapitalization: TextCapitalization.characters,
        textInputAction: TextInputAction.done,
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        isTaken
            ? 'Letter $_letter is already used by another tablet. Pick a different one.'
            : 'Bills on this tablet will be numbered ${InvoiceNumberGenerator.build(deviceId: Validators.isValidDeviceId(_letter) ? _letter : '?', prefix: profile.invoicePrefix, sequence: 1)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: isTaken ? AppTextStyles.errorHint : AppTextStyles.listSecondary,
      ),
      if (used.isNotEmpty) ...<Widget>[const SizedBox(height: AppSpacing.sm), Text('ALREADY IN USE: ${used.join(', ')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.overline)],
    ]);
  }

  Widget _pinStep() => _stepFrame(<Widget>[
    Align(
      alignment: Alignment.centerLeft,
      child: PinBoxes(autofocus: true, controller: _pinController, enabled: !_isWorking, hasError: false, onChanged: _refresh, onCompleted: _refresh),
    ),
  ]);

  Widget _recoveryStep() => _stepFrame(<Widget>[CodeBox(code: _recoveryCode, copiedMessage: 'Recovery code copied. Keep it somewhere safe outside this tablet.', label: 'RECOVERY CODE')]);

  Widget _body() => switch (_step) {
    JoinStep.account => _accountStep(),
    JoinStep.letter => _letterStep(),
    JoinStep.pin => _pinStep(),
    JoinStep.recoveryCode => _recoveryStep(),
  };

  String _primaryLabel() => switch (_step) {
    JoinStep.account => 'Sign In',
    JoinStep.letter || JoinStep.pin => 'Next',
    JoinStep.recoveryCode => 'Start Selling',
  };

  Widget _constrained(Widget child) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      child: child,
    ),
  );

  @override
  void initState() {
    super.initState();
    if (!ref.read(setupControllerProvider.notifier).hasDownloadedShop) return;
    _isWorking = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) => unawaited(_openLetterStep()));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _keyController.dispose();
    _letterController.dispose();
    _passwordController.dispose();
    _pinController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == JoinStep.account && !_isWorking,
    onPopInvokedWithResult: (bool didPop, Object? result) {
      if (!didPop && _step == JoinStep.pin && !_isWorking) _back();
    },
    child: Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              color: AppColors.surfaceSunken,
              width: AppSpacing.setupRailWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const PaneHeader(subtitle: 'SIGN IN TO MY SHOP', title: 'Bazaarly'),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
                      child: SetupStepList(currentIndex: _step.index, titles: <String>[for (final JoinStep step in JoinStep.values) step.title]),
                    ),
                  ),
                ],
              ),
            ),
            const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  PaneHeader(subtitle: 'STEP ${_step.position} OF ${JoinStep.values.length}', title: _step.title),
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, AppSpacing.lg, AppSpacing.screenPadding, AppSpacing.lg),
                      child: _constrained(_body()),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.screenPadding),
                    child: _constrained(
                      SheetActions(
                        primary: FilledButton(
                          onPressed: _canAdvance && !_isWorking ? () => unawaited(_next()) : null,
                          child: _isWorking ? const AppLoader(color: AppColors.textSecondary) : Text(_primaryLabel(), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        secondary: OutlinedButton(
                          onPressed: _isWorking || _step == JoinStep.letter || _step.isLast ? null : _back,
                          child: const Text('Back', maxLines: 1, overflow: TextOverflow.ellipsis),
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
    ),
  );
}
