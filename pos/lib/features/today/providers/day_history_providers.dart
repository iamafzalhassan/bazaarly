import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/cash_up.dart';
import '../../../models/day_close.dart';
import '../../../models/report_period.dart';

final AutoDisposeFutureProviderFamily<List<DayClose>, ReportRange> dayClosesProvider = FutureProvider.autoDispose.family<List<DayClose>, ReportRange>(
  (Ref ref, ReportRange range) => ref.read(dayRepositoryProvider).readCloses(from: range.from, to: range.to),
);

final AutoDisposeFutureProviderFamily<List<CashUp>, ReportRange> cashUpsProvider = FutureProvider.autoDispose.family<List<CashUp>, ReportRange>(
  (Ref ref, ReportRange range) => ref.read(dayRepositoryProvider).readCashUps(from: range.from, to: range.to),
);
