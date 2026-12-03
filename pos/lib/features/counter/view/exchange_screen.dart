import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../controller/counter_state.dart';
import 'counter_screen.dart';

class ExchangeScreen extends ConsumerWidget {
  const ExchangeScreen({super.key});

  void _leave(BuildContext context) {
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    route.isCurrent ? Navigator.of(context).pop() : Navigator.of(context).removeRoute(route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<bool>(counterControllerProvider.select((CounterState state) => state.isExchange), (bool? previous, bool next) {
      if (previous == true && !next) _leave(context);
    });
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) ref.read(counterControllerProvider.notifier).cancelExchange();
      },
      child: const Scaffold(body: SafeArea(child: CounterScreen())),
    );
  }
}
