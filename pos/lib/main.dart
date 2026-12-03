import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/app_theme.dart';
import 'app/providers.dart';
import 'core/widgets/empty_state.dart';
import 'data/sources/preferences_source.dart';
import 'data/sources/sqflite_source.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final PreferencesSource preferences = PreferencesSource();
  await Future.wait(<Future<void>>[
    preferences.init(),
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]),
  ]);
  final SqfliteSource database = SqfliteSource();
  if (kIsWeb && !await _opens(database)) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: const Scaffold(
          body: EmptyState(icon: Icons.storage_outlined, message: 'The browser database files are missing. In the pos folder run: dart run sqflite_common_ffi_web:setup, then start the app again.', title: 'Web preview is not set up'),
        ),
        theme: AppTheme.light,
        title: 'Bazaarly',
      ),
    );
    return;
  }
  runApp(ProviderScope(overrides: <Override>[preferencesSourceProvider.overrideWithValue(preferences), sqfliteSourceProvider.overrideWithValue(database)], child: const BazaarlyApp()));
}

Future<bool> _opens(SqfliteSource database) async {
  try {
    await database.open();
    return true;
  } catch (_) {
    await database.close().catchError((Object _) {});
    return false;
  }
}
