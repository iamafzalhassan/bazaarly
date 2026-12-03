import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/repair_part.dart';

final AutoDisposeFutureProviderFamily<List<RepairPart>, String> repairPartsProvider = FutureProvider.autoDispose.family<List<RepairPart>, String>((Ref ref, String repairId) => ref.read(repairsRepositoryProvider).readParts(repairId));
