import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/routes.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/context_snack_bars.dart';
import '../../../core/utils/soft_keyboard.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/code_box.dart';
import '../../../core/widgets/pane_header.dart';
import '../../../core/widgets/pin_boxes.dart';
import '../../../core/widgets/profile_text_field.dart';
import '../../../core/widgets/selectable_tile.dart';
import '../../../core/widgets/sheet_frame.dart';
import '../../../core/widgets/shop_fields.dart';
import '../../../models/shop_profile.dart';
import '../../../models/trade_pack.dart';
import '../controller/setup_step.dart';
import '../widgets/setup_step_list.dart';

class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  static const int _packColumns = 2;

  final Set<TradePack> _packs = <TradePack>{};

  final ShopFields _fields = ShopFields(ShopProfile.empty);

  final TextEditingController _pinController = TextEditingController();

  bool _isFinishing = false;

  String _recoveryCode = '';

  SetupStep _step = SetupStep.first;

  bool get _canAdvance => switch (_step) {
    SetupStep.shopName => _fields.nameController.text.trim().isNotEmpty,
    SetupStep.address => _fields.numberController.text.trim().isNotEmpty && _fields.streetController.text.trim().isNotEmpty && _fields.cityController.text.trim().isNotEmpty,
    SetupStep.phones => _fields.phone1Controller.text.trim().isNotEmpty && !_hasPhoneError,
    SetupStep.numbering => _fields.prefixController.text.trim().isNotEmpty && Validators.isValidDeviceId(_fields.deviceIdController.text.toUpperCase()),
    SetupStep.pin => Validators.isValidPin(_pinController.text),
    SetupStep.tradePacks || SetupStep.recoveryCode => true,
  };

  bool get _hasPhoneError => _fields.phoneControllers.any((TextEditingController controller) => !Validators.isValidPhone(controller.text));

  void _refresh(String _) => setState(() {});

  void _submitStep() {
    if (_canAdvance) unawaited(_next());
  }

  Future<void> _next() async {
    if (_step != SetupStep.pin) {
      _goTo(_step.next);
      return;
    }
    if (_isFinishing) return;
    SoftKeyboard.dismiss();
    setState(() => _isFinishing = true);
    final List<TradePack> packs = TradePack.values.where(_packs.contains).toList();
    ref.read(setupControllerProvider.notifier).update(_fields.toProfile(tradePacks: packs));
    final String code;
    try {
      code = await ref.read(setupControllerProvider.notifier).finish(_pinController.text);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isFinishing = false);
      context.showErrorSnackBar('Setup could not be saved on this tablet. Try again.');
      return;
    }
    if (!mounted) return;
    setState(() {
      _isFinishing = false;
      _recoveryCode = code;
      _step = SetupStep.recoveryCode;
    });
  }

  void _back() => _goTo(_step.previous);

  void _goTo(SetupStep step) {
    if (step == _step) return;
    if (!step.opensKeyboard) SoftKeyboard.dismiss();
    setState(() => _step = step);
  }

  Future<void> _finish() async {
    SoftKeyboard.dismiss();
    await ref.read(setupControllerProvider.notifier).markComplete();
    if (mounted) unawaited(Navigator.of(context).pushAndRemoveUntil(Routes.shell(), (Route<dynamic> route) => false));
  }

  void _togglePack(TradePack pack) => setState(() => _packs.contains(pack) ? _packs.remove(pack) : _packs.add(pack));

  ProfileTextField _field({required TextEditingController controller, required FocusNode focusNode, required String label, bool autofocus = false, int? maxLength, FocusNode? nextFocus}) {
    return ProfileTextField(autofocus: autofocus, controller: controller, focusNode: focusNode, label: label, maxLength: maxLength, nextFocus: nextFocus, onChanged: _refresh, onDone: _submitStep);
  }

  ProfileTextField _phoneField(TextEditingController controller, FocusNode focusNode, String label, {bool autofocus = false, FocusNode? nextFocus}) {
    return ProfileTextField.phone(autofocus: autofocus, controller: controller, focusNode: focusNode, label: label, nextFocus: nextFocus, onChanged: _refresh, onDone: _submitStep);
  }

  Widget _pair(Widget first, Widget second, {int firstFlex = 1, int secondFlex = 1}) => Row(
    children: <Widget>[
      Expanded(flex: firstFlex, child: first),
      const SizedBox(width: AppSpacing.md),
      Expanded(flex: secondFlex, child: second),
    ],
  );

  Widget _stepFrame(List<Widget> children) => Column(
    key: ValueKey<SetupStep>(_step),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Text(_step.hint, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
      const SizedBox(height: AppSpacing.xl),
      ...children,
    ],
  );

  Widget _shopNameStep() => _stepFrame(<Widget>[_field(autofocus: true, controller: _fields.nameController, focusNode: _fields.nameFocus, label: 'Shop Name')]);

  Widget _addressStep() => _stepFrame(<Widget>[
    _pair(
      _field(autofocus: true, controller: _fields.numberController, focusNode: _fields.numberFocus, label: 'No', nextFocus: _fields.streetFocus),
      _field(controller: _fields.streetController, focusNode: _fields.streetFocus, label: 'Street', nextFocus: _fields.cityFocus),
      secondFlex: 2,
    ),
    const SizedBox(height: AppSpacing.md),
    _pair(
      _field(controller: _fields.cityController, focusNode: _fields.cityFocus, label: 'City', nextFocus: _fields.buildingFocus),
      _field(controller: _fields.buildingController, focusNode: _fields.buildingFocus, label: 'Building (Optional)'),
    ),
  ]);

  Widget _phonesStep() => _stepFrame(<Widget>[
    Row(
      children: <Widget>[
        Expanded(child: _phoneField(_fields.phone1Controller, _fields.phone1Focus, 'Phone 1', autofocus: true, nextFocus: _fields.phone2Focus)),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: _phoneField(_fields.phone2Controller, _fields.phone2Focus, 'Phone 2 (Optional)', nextFocus: _fields.phone3Focus)),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: _phoneField(_fields.phone3Controller, _fields.phone3Focus, 'Phone 3 (Optional)')),
      ],
    ),
    if (_hasPhoneError) const SizedBox(height: AppSpacing.sm),
    if (_hasPhoneError) const Text('Each phone must be 10 digits starting with 0', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.errorHint),
  ]);

  Widget _tradePacksStep() => _stepFrame(<Widget>[
    LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double tileWidth = (constraints.maxWidth - AppSpacing.md * (_packColumns - 1)) / _packColumns;
        return Wrap(
          runSpacing: AppSpacing.md,
          spacing: AppSpacing.md,
          children: <Widget>[
            for (final TradePack pack in TradePack.values)
              SizedBox(
                width: tileWidth,
                child: SelectableTile(isSelected: _packs.contains(pack), onTap: () => _togglePack(pack), subtitle: pack.examples, title: pack.title),
              ),
          ],
        );
      },
    ),
    const SizedBox(height: AppSpacing.sm),
    const Text('Shops that sell by the piece, dozen or carton need nothing extra. You can change these later.', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
  ]);

  Widget _numberingStep() => _stepFrame(<Widget>[
    _pair(
      _field(autofocus: true, controller: _fields.prefixController, focusNode: _fields.prefixFocus, label: 'Prefix', nextFocus: _fields.deviceIdFocus),
      _field(controller: _fields.deviceIdController, focusNode: _fields.deviceIdFocus, label: 'Tablet Letter', maxLength: 1),
    ),
    const SizedBox(height: AppSpacing.sm),
    Text('Bills will be numbered ${_fields.invoiceNumber(1)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.listSecondary),
  ]);

  Widget _pinStep() => _stepFrame(<Widget>[
    Align(
      alignment: Alignment.centerLeft,
      child: PinBoxes(autofocus: true, controller: _pinController, hasError: false, onChanged: _refresh, onCompleted: _refresh),
    ),
  ]);

  Widget _recoveryCodeStep() => _stepFrame(<Widget>[CodeBox(code: _recoveryCode, copiedMessage: 'Recovery code copied. Keep it somewhere safe outside this tablet.', label: 'RECOVERY CODE')]);

  Widget _body() => switch (_step) {
    SetupStep.shopName => _shopNameStep(),
    SetupStep.address => _addressStep(),
    SetupStep.phones => _phonesStep(),
    SetupStep.tradePacks => _tradePacksStep(),
    SetupStep.numbering => _numberingStep(),
    SetupStep.pin => _pinStep(),
    SetupStep.recoveryCode => _recoveryCodeStep(),
  };

  Widget _stepsPane() => Container(
    color: AppColors.surfaceSunken,
    width: AppSpacing.setupRailWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const PaneHeader(subtitle: 'SHOP SETUP', title: 'Bazaarly'),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
            child: SetupStepList(currentIndex: _step.index, titles: <String>[for (final SetupStep step in SetupStep.values) step.title]),
          ),
        ),
      ],
    ),
  );

  Widget _formPane() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PaneHeader(subtitle: 'STEP ${_step.position} OF ${SetupStep.count}', title: _step.title),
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
              onPressed: _step.isLast
                  ? () => unawaited(_finish())
                  : _canAdvance && !_isFinishing
                  ? () => unawaited(_next())
                  : null,
              child: Text(_step.isLast ? 'Finish Setup' : 'Next', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            secondary: OutlinedButton(
              onPressed: _step.isLast || _isFinishing
                  ? null
                  : _step.isFirst
                  ? () => Navigator.of(context).maybePop()
                  : _back,
              child: const Text('Back', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
      ),
    ],
  );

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
    unawaited(SoftKeyboard.openFor(_fields.nameFocus, () => mounted && _step == SetupStep.shopName));
  }

  @override
  void dispose() {
    _fields.dispose();
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step.isFirst && !_isFinishing,
    onPopInvokedWithResult: (bool didPop, Object? result) {
      if (!didPop && !_step.isFirst && !_step.isLast && !_isFinishing) _back();
    },
    child: Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _stepsPane(),
            const VerticalDivider(color: AppColors.divider, thickness: AppSpacing.hairline, width: AppSpacing.hairline),
            Expanded(child: _formPane()),
          ],
        ),
      ),
    ),
  );
}
