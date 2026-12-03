import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../printing/label_printer.dart';

final Provider<LabelPrinter> labelPrinterProvider = Provider<LabelPrinter>((Ref ref) => LabelPrinter(ref.watch(printerRepositoryProvider)));
