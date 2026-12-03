import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/widgets/app_loader.dart';
import '../features/auth/view/sign_in_screen.dart';
import '../features/shell/view/shell_screen.dart';
import 'app_theme.dart';
import 'providers.dart';

class AdminApp extends ConsumerWidget {
  const AdminApp({super.key});

  static const TextHeightBehavior _evenLeading = TextHeightBehavior(leadingDistribution: TextLeadingDistribution.even);

  Widget _withTextHeight(Widget? child) => DefaultTextHeightBehavior(textHeightBehavior: _evenLeading, child: child ?? const SizedBox.shrink());

  Widget _home(AsyncValue<String?> auth) => auth.when(
    data: (String? email) => email == null ? const SignInScreen() : const ShellScreen(),
    error: (Object error, StackTrace stackTrace) => const SignInScreen(),
    loading: () => const Scaffold(body: Center(child: AppLoader())),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(builder: (BuildContext context, Widget? child) => _withTextHeight(child), debugShowCheckedModeBanner: false, home: _home(ref.watch(authControllerProvider)), theme: AppTheme.light, title: 'Bazaarly Admin');
}
