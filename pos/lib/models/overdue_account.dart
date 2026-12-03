import 'customer_account.dart';

class OverdueAccount {
  final int oldestDays;
  final int overdueCents;

  final CustomerAccount account;

  const OverdueAccount({required this.oldestDays, required this.overdueCents, required this.account});

  bool get hasPhone => account.customer.phone.isNotEmpty;
}
