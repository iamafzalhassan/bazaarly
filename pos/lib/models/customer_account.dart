import 'customer.dart';

class CustomerAccount {
  final bool hasBouncedCheque;

  final int balanceCents;

  final Customer customer;

  const CustomerAccount({required this.hasBouncedCheque, required this.balanceCents, required this.customer});

  bool canTakeCredit(int amountCents) => !customer.hasCreditLimit || balanceCents + amountCents <= customer.creditLimitCents;
}
