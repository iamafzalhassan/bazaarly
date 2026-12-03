import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../data/repositories/day_repository.dart';
import '../../../models/cash_movement_kind.dart';
import '../../../models/day_close.dart';
import '../../../models/day_close_kind.dart';
import '../../../models/day_summary.dart';
import '../../../printing/bill_text.dart';
import '../../../printing/print_outcome.dart';
import 'today_state.dart';

class TodayController extends AsyncNotifier<TodayState> {
  Future<void> addExpense({required int amountCents, required String category, required String note}) async {
    await ensureDayOpen(ref);
    await ref.read(dayRepositoryProvider).addExpense(amountCents: amountCents, category: category, note: note);
    logActivity(ref, 'EXPENSE', '$category ${amountCents.asAmount} $note'.trim());
    state = AsyncData<TodayState>(await _read());
  }

  Future<void> addCashMovement({required int amountCents, required CashMovementKind kind, required String note}) async {
    await ensureDayOpen(ref);
    await ref.read(dayRepositoryProvider).addCashMovement(amountCents: amountCents, kind: kind, note: note, staffName: currentStaffName(ref));
    logActivity(ref, kind.label.toUpperCase(), '${amountCents.asAmount} $note'.trim());
    state = AsyncData<TodayState>(await _read());
  }

  Future<void> cashUp({required int countedCents, required String note}) async {
    await ensureDayOpen(ref);
    final TodayState current = await _read();
    await ref.read(dayRepositoryProvider).recordCashUp(countedCents: countedCents, expectedCents: current.summary.expectedCashCents, note: note, staffName: currentStaffName(ref));
    logActivity(ref, 'CASH COUNT', 'COUNTED ${countedCents.asAmount}, EXPECTED ${current.summary.expectedCashCents.asAmount}');
    state = AsyncData<TodayState>(await _read());
  }

  Future<DayClose> closeDay() async {
    await ensureDayOpen(ref);
    final TodayState current = await _read();
    final DayClose close = await ref.read(dayRepositoryProvider).recordClose(kind: DayCloseKind.close, staffName: _staffName(), summary: current.summary);
    logActivity(ref, 'DAY CLOSED', '${close.number} NET ${current.summary.netSalesCents.asAmount}');
    ref.invalidate(dayClosedProvider);
    state = AsyncData<TodayState>(await _read());
    return close;
  }

  Future<PrintOutcome> printClose(DayClose close) => ref.read(billPrinterProvider).printDayClose(close: close, profile: ref.read(settingsControllerProvider));

  Future<void> reopenDay() async {
    final TodayState current = await _read();
    final DayClose? close = current.close;
    if (close == null || !close.isClosed) return;
    await ref.read(dayRepositoryProvider).recordClose(kind: DayCloseKind.reopen, staffName: _staffName(), summary: current.summary);
    logActivity(ref, 'DAY REOPENED', close.number);
    ref.invalidate(dayClosedProvider);
    state = AsyncData<TodayState>(await _read());
  }

  Future<bool> sendClose(DayClose close) {
    final String phone = ref.read(settingsControllerProvider).printablePhones.firstOrNull ?? '';
    return ref.read(whatsAppSourceProvider).open(phone: phone, text: BillText.forDayClose(ref.read(settingsControllerProvider), close));
  }

  Future<bool> sendSummary() async {
    final TodayState current = state.valueOrNull ?? await _read();
    final String phone = ref.read(settingsControllerProvider).printablePhones.firstOrNull ?? '';
    return ref.read(whatsAppSourceProvider).open(phone: phone, text: BillText.forDay(ref.read(settingsControllerProvider), current.summary));
  }

  void reloadIfDayChanged() {
    final DateTime? shown = state.valueOrNull?.summary.day;
    final DateTime now = DateTime.now();
    if (shown != null && (shown.year != now.year || shown.month != now.month || shown.day != now.day)) ref.invalidateSelf();
  }

  Future<DayClose?> closeYesterday() async {
    final DaySummary? yesterday = (await _read()).unclosedYesterday;
    if (yesterday == null) return null;
    final DayClose close = await ref.read(dayRepositoryProvider).recordClose(kind: DayCloseKind.close, staffName: _staffName(), summary: yesterday);
    logActivity(ref, 'DAY CLOSED', '${close.number} NET ${yesterday.netSalesCents.asAmount}');
    state = AsyncData<TodayState>(await _read());
    return close;
  }

  Future<TodayState> _read() async {
    final DayRepository days = ref.read(dayRepositoryProvider);
    final DateTime now = DateTime.now();
    final DateTime yesterday = DateTime(now.year, now.month, now.day - 1);
    final DayClose? close = await days.readLatestClose(now);
    final DaySummary? previous = await days.hasAnyClose() && !await days.isClosed(yesterday) ? await days.readSummary(yesterday) : null;
    return TodayState(
      lateBills: close != null && close.isClosed ? await days.countSalesAfter(now, close.createdAt) : 0,
      expenses: await days.readExpenses(now),
      close: close,
      summary: await days.readSummary(now),
      unclosedYesterday: previous != null && _hasActivity(previous) ? previous : null,
    );
  }

  bool _hasActivity(DaySummary summary) => summary.billCount > 0 || summary.returnsCents > 0 || summary.byMethod.isNotEmpty || summary.expensesCents > 0 || summary.cashInCents > 0 || summary.cashOutCents > 0;

  String _staffName() {
    final String name = currentStaffName(ref);
    return name.isEmpty ? 'OWNER' : name;
  }

  void _scheduleMidnightReload() {
    final DateTime now = DateTime.now();
    final Timer timer = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), ref.invalidateSelf);
    ref.onDispose(timer.cancel);
  }

  @override
  Future<TodayState> build() {
    _scheduleMidnightReload();
    return _read();
  }
}
