import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../data/repositories/quotes_repository.dart';
import '../../../models/quote.dart';
import 'quotes_controller.dart';

final Provider<QuotesRepository> quotesRepositoryProvider = Provider<QuotesRepository>((Ref ref) => QuotesRepository(ref.watch(preferencesSourceProvider), ref.watch(sqfliteSourceProvider)));

final AsyncNotifierProvider<QuotesController, List<Quote>> quotesControllerProvider = AsyncNotifierProvider<QuotesController, List<Quote>>(QuotesController.new);
