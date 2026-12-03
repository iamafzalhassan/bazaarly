import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../models/stock_take.dart';

final AutoDisposeFutureProvider<List<StockTake>> stockTakesProvider = FutureProvider.autoDispose<List<StockTake>>((Ref ref) => ref.read(itemsRepositoryProvider).readStockTakes());
