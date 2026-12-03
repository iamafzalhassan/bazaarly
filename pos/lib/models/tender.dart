import 'payment_method.dart';

class Tender {
  final int amountCents;

  final String bank;
  final String chequeNumber;
  final String reference;

  final DateTime? chequeDate;

  final PaymentMethod method;

  const Tender({required this.amountCents, this.bank = '', this.chequeNumber = '', this.reference = '', this.chequeDate, required this.method});

  String get detail => method == PaymentMethod.cheque ? '$bank $chequeNumber'.trim() : reference;

  Tender withAmount(int cents) => Tender(amountCents: cents, bank: bank, chequeNumber: chequeNumber, reference: reference, chequeDate: chequeDate, method: method);

  @override
  String toString() => 'Tender(${method.name} $amountCents)';
}
