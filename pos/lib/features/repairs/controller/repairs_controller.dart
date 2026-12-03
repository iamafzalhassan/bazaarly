import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/extensions/number_formatting.dart';
import '../../../models/item.dart';
import '../../../models/repair_job.dart';
import '../../../models/repair_part.dart';
import '../../../models/repair_status.dart';
import '../../../printing/bill_text.dart';
import '../../../printing/print_outcome.dart';
import 'repair_parts_provider.dart';

class RepairsController extends AsyncNotifier<List<RepairJob>> {
  Future<void> addPart(RepairJob job, {required int qtyMilli, required int unitPriceCents, required Item item}) async {
    await ref.read(repairsRepositoryProvider).addPart(job, item: item, qtyMilli: qtyMilli, unitPriceCents: unitPriceCents);
    logActivity(ref, 'REPAIR PART USED', '${job.number} ${item.name} ${qtyMilli.asQuantity}');
    ref.invalidate(repairPartsProvider(job.id));
    ref.invalidate(itemsControllerProvider);
    ref.invalidate(suppliersControllerProvider);
  }

  Future<void> closeUnrepaired(RepairJob job, RepairStatus status, {required int keptCents}) async {
    if (job.advanceCents > keptCents) await ensureDayOpen(ref);
    await ref.read(repairsRepositoryProvider).closeUnrepaired(job, status, keptCents: keptCents);
    final int balanceCents = keptCents - job.advanceCents;
    if (balanceCents > 0) _billAtCounter('CHECKING CHARGE ${job.number} ${job.device}', balanceCents);
    logActivity(ref, 'REPAIR ${status.label.toUpperCase()}', '${job.number} KEPT ${keptCents.asAmount}');
    if (job.advanceCents != keptCents) ref.invalidate(todayControllerProvider);
    ref.invalidate(repairPartsProvider(job.id));
    ref.invalidate(itemsControllerProvider);
    ref.invalidate(suppliersControllerProvider);
    await _reload();
  }

  Future<RepairJob> create({required int advanceCents, required int estimateCents, required String customerName, required String device, required String fault, required String phone}) async {
    if (advanceCents > 0) await ensureDayOpen(ref);
    final RepairJob job = await ref.read(repairsRepositoryProvider).create(advanceCents: advanceCents, estimateCents: estimateCents, customerName: customerName, device: device, fault: fault, phone: phone);
    if (job.advanceCents > 0) ref.invalidate(todayControllerProvider);
    logActivity(ref, 'REPAIR JOB CREATED', '${job.number} ${job.customerName}');
    await _reload();
    return job;
  }

  Future<PrintOutcome> printSlip(RepairJob job) => ref.read(billPrinterProvider).printJob(job: job, profile: ref.read(settingsControllerProvider));

  Future<void> removePart(RepairJob job, RepairPart part) async {
    await ref.read(repairsRepositoryProvider).removePart(part, jobNumber: job.number);
    logActivity(ref, 'REPAIR PART REMOVED', '${job.number} ${part.description} ${part.qtyMilli.asQuantity}');
    ref.invalidate(repairPartsProvider(job.id));
    ref.invalidate(itemsControllerProvider);
    ref.invalidate(suppliersControllerProvider);
  }

  Future<RepairStatus?> setNextStatus(RepairJob job, {int? finalCents, int? warrantyMonths}) async {
    final RepairStatus? next = job.status.next;
    if (next == null) return null;
    await ref.read(repairsRepositoryProvider).setStatus(job, next, finalCents: finalCents, warrantyMonths: warrantyMonths);
    final int balanceCents = (finalCents ?? job.estimateCents) - job.advanceCents;
    if (next == RepairStatus.collected && balanceCents > 0) _billAtCounter('REPAIR ${job.number} ${job.device}', balanceCents);
    logActivity(ref, 'REPAIR ${next.label.toUpperCase()}', job.number);
    await _reload();
    return next;
  }

  Future<bool> tellCustomer(RepairJob job) => ref.read(whatsAppSourceProvider).open(phone: job.phone, text: BillText.forRepair(ref.read(settingsControllerProvider), job));

  void _billAtCounter(String description, int amountCents) => ref.read(counterControllerProvider.notifier).addQuickSale(description, amountCents);

  Future<void> _reload() async => state = AsyncData<List<RepairJob>>(await ref.read(repairsRepositoryProvider).readAll());

  @override
  Future<List<RepairJob>> build() => ref.read(repairsRepositoryProvider).readAll();
}
