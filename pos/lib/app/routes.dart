import 'package:flutter/material.dart';

import '../features/shell/view/shell_screen.dart';

abstract final class Routes {
  static Route<void> shell() => MaterialPageRoute<void>(builder: (BuildContext context) => const ShellScreen());
}
