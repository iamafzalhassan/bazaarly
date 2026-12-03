import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/setup/view/welcome_screen.dart';
import '../features/shell/view/shell_screen.dart';
import 'app_theme.dart';
import 'providers.dart';

class BazaarlyApp extends ConsumerWidget {
  const BazaarlyApp({super.key});

  static const TextHeightBehavior _evenLeading = TextHeightBehavior(leadingDistribution: TextLeadingDistribution.even);

  Widget _dismissOnTapOutside(Widget? child) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
    child: DefaultTextHeightBehavior(textHeightBehavior: _evenLeading, child: child ?? const SizedBox.shrink()),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    builder: (BuildContext context, Widget? child) => _dismissOnTapOutside(child),
    debugShowCheckedModeBanner: false,
    home: ref.read(settingsRepositoryProvider).isSetupComplete ? const ShellScreen() : const WelcomeScreen(),
    theme: AppTheme.light,
    title: 'Bazaarly',
  );
}
