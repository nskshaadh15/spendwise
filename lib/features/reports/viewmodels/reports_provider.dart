import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/transaction_model.dart';
import '../../transactions/viewmodels/transaction_provider.dart';

final reportsProvider = Provider<AsyncValue<List<TransactionModel>>>((ref) {
  return ref.watch(transactionsProvider);
});
