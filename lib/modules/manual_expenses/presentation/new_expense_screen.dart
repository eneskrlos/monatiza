import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/categories/categories.dart';
import 'package:monatiza/modules/manual_expenses/domain/manual_expense_draft.dart';
import 'package:monatiza/modules/manual_expenses/presentation/manual_expense_providers.dart';
import 'package:monatiza/modules/receipts/receipts.dart'
    show
        DuplicateCandidate,
        PossibleDuplicate,
        possibleDuplicateMessage,
        receiptDuplicateFinderProvider;

/// "Novo gasto" screen (RF-06): a Forui form that saves a manual expense.
class NewExpenseScreen extends ConsumerStatefulWidget {
  const NewExpenseScreen({super.key});

  @override
  ConsumerState<NewExpenseScreen> createState() => _NewExpenseScreenState();
}

class _NewExpenseScreenState extends ConsumerState<NewExpenseScreen> {
  final _formKey = GlobalKey<FormState>();

  String _description = '';
  String _amountText = '';
  String _paymentMethod = '';
  String _note = '';
  String? _categoryId;
  DateTime _date = DateTime.now();
  bool _categoryTouched = false;
  bool _submitting = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final categoriesAsync = ref.watch(activeCategoriesProvider);

    return FScaffold(
      header: FHeader(title: Text(l10n.newExpenseTitle)),
      child: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.validationRequired)),
        data: (categories) => _form(context, l10n, categories),
      ),
    );
  }

  Widget _form(
    BuildContext context,
    AppLocalizations l10n,
    List<Category> categories,
  ) {
    // The reserved "Sem categoria" is excluded from the selector (D-46).
    final selectable = categories.where((c) => c.id != reservedCategoryId);
    final items = <String, String>{
      for (final c in selectable) c.name: c.id,
    };

    return Form(
      key: _formKey,
      child: ListView(
        // Pushed screen (no bottom bar): add the system inset to the bottom
        // padding so the "Salvar" button at the end is not hidden behind the
        // navigation/gesture bar (added once; a ListView with explicit padding
        // drops the automatic inset).
        padding: const EdgeInsets.all(16)
            .copyWith(bottom: 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          FTextFormField(
            key: const Key('field_description'),
            label: Text(l10n.fieldDescription),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? l10n.validationRequired : null,
            onSaved: (v) => _description = (v ?? '').trim(),
          ),
          const SizedBox(height: 16),
          FTextFormField(
            key: const Key('field_amount'),
            label: Text(l10n.fieldAmount),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            validator: _validateAmount(l10n),
            onSaved: (v) => _amountText = (v ?? '').trim(),
          ),
          const SizedBox(height: 16),
          _dateRow(context, l10n),
          const SizedBox(height: 16),
          FSelect<String>(
            key: const Key('field_category'),
            items: items,
            label: Text(l10n.fieldCategory),
            hint: l10n.selectHint,
            control: FSelectControl<String>.lifted(
              value: _categoryId,
              onChange: (v) => setState(() {
                _categoryId = v;
                _categoryTouched = true;
              }),
            ),
          ),
          if (_categoryTouched && _categoryId == null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.validationSelectCategory,
                style: const TextStyle(color: Color(0xFFD32F2F)),
              ),
            ),
          const SizedBox(height: 16),
          FTextFormField(
            key: const Key('field_payment'),
            label: Text(l10n.fieldPaymentMethod),
            onSaved: (v) => _paymentMethod = (v ?? '').trim(),
          ),
          const SizedBox(height: 16),
          FTextFormField(
            key: const Key('field_note'),
            label: Text(l10n.fieldNote),
            onSaved: (v) => _note = (v ?? '').trim(),
          ),
          const SizedBox(height: 24),
          FButton(
            onPress: _submitting ? null : () => _submit(l10n),
            child: Text(l10n.saveButton),
          ),
        ],
      ),
    );
  }

  Widget _dateRow(BuildContext context, AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.fieldDate),
              const SizedBox(height: 4),
              Text(BrDate.formatDate(_date)),
            ],
          ),
        ),
        FButton(
          onPress: () => _pickDate(context),
          child: Text(l10n.changeDate),
        ),
      ],
    );
  }

  FormFieldValidator<String> _validateAmount(AppLocalizations l10n) {
    return (v) {
      final text = (v ?? '').trim();
      if (text.isEmpty) return l10n.validationRequired;
      try {
        if (Money.parseToCents(text) <= 0) {
          return l10n.validationInvalidAmount;
        }
      } on FormatException {
        return l10n.validationInvalidAmount;
      }
      return null;
    };
  }

  Future<void> _pickDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _submit(AppLocalizations l10n) async {
    setState(() => _categoryTouched = true);
    final formOk = _formKey.currentState?.validate() ?? false;
    if (!formOk || _categoryId == null) return;
    _formKey.currentState!.save();

    setState(() => _submitting = true);
    try {
      final amountCents = Money.parseToCents(_amountText);

      // Possible duplicate without a fiscal key (T-28): a manual expense is a
      // `receipt` with source=MANUAL, so this also catches a matching ticket.
      final dup = await ref.read(receiptDuplicateFinderProvider).check(
            DuplicateCandidate(
              name: _description,
              totalCents: amountCents,
              issuedAt: BrDate.isoLocalMidnight(_date),
              isManual: true,
              hasKey: false,
            ),
          );
      if (!mounted) return;
      if (dup != null) {
        final ok = await _confirmDuplicate(l10n, dup);
        if (!ok) {
          setState(() => _submitting = false);
          return;
        }
      }

      final repo = await ref.read(manualExpenseRepositoryProvider.future);
      await repo.add(
        ManualExpenseDraft(
          description: _description,
          amountCents: amountCents,
          date: _date,
          categoryId: _categoryId!,
          paymentMethod: _paymentMethod,
          note: _note,
        ),
      );
      if (!mounted) return;
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        navigator.pop();
      } else {
        _formKey.currentState?.reset();
        setState(() {
          _categoryId = null;
          _categoryTouched = false;
          _date = DateTime.now();
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Possible-duplicate confirmation (T-28). "Revisar" returns to the form
  /// without losing what was typed.
  Future<bool> _confirmDuplicate(AppLocalizations l10n, PossibleDuplicate dup) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dupTitle),
        content: Text(possibleDuplicateMessage(l10n, dup)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.reviewReviewAction),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.reviewSaveAnyway),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
