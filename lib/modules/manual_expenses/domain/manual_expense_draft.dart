/// User input for a manual expense (RF-06). Amount is integer cents; [date] is
/// the chosen calendar day (local). [paymentMethod] and [note] are optional.
class ManualExpenseDraft {
  const ManualExpenseDraft({
    required this.description,
    required this.amountCents,
    required this.date,
    required this.categoryId,
    this.paymentMethod,
    this.note,
  });

  final String description;
  final int amountCents;
  final DateTime date;
  final String categoryId;
  final String? paymentMethod;
  final String? note;
}
