import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/modules/ai/ai.dart' show AiCategorySuggestion;
import 'package:monatiza/modules/categories/categories.dart'
    show
        CategoryException,
        UserRole,
        activeCategoriesProvider,
        activeLeafCategoriesProvider,
        categoryRepositoryProvider,
        reservedCategoryId;
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_providers.dart';

/// Arguments passed to the review screen through go_router's `extra`.
class ReceiptReviewArgs {
  const ReceiptReviewArgs({
    required this.draft,
    required this.source,
    required this.extractionSource,
    required this.useAi,
    this.suggestions,
  });

  final ReceiptDraft draft;

  /// QR | PHOTO.
  final String source;

  /// SEFAZ | AI | APP_OCR.
  final String extractionSource;

  /// Whether the AI was available for this read (gates the QR text categorizer
  /// and selects the AI vs `category_rule` fallback, T-11).
  final bool useAi;

  /// AI suggestions attached by the photo path (T-09); null for QR / no-AI.
  final List<AiCategorySuggestion>? suggestions;
}

/// Reviews a receipt draft (RF-02): shows each line with its proposed category,
/// lets the user change it or create a new one, validates and saves.
class ReceiptReviewScreen extends ConsumerStatefulWidget {
  const ReceiptReviewScreen({required this.args, super.key});

  final ReceiptReviewArgs args;

  @override
  ConsumerState<ReceiptReviewScreen> createState() =>
      _ReceiptReviewScreenState();
}

class _ReceiptReviewScreenState extends ConsumerState<ReceiptReviewScreen> {
  /// Loaded review rows (null while preparing, error if preparing failed).
  AsyncValue<List<ReceiptItemReview>>? _rows;

  /// Select options (label name -> category id), leaves plus "Sem categoria".
  final Map<String, String> _options = {};

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _rows = const AsyncValue.loading());
    try {
      final all = await ref.read(activeCategoriesProvider.future);
      final leaves = await ref.read(activeLeafCategoriesProvider.future);
      final preparer = await ref.read(receiptPreparerProvider.future);
      final rows = await preparer.prepare(
            draft: widget.args.draft,
            leafCategories: leaves,
            useAi: widget.args.useAi,
            aiSuggestions: widget.args.suggestions,
          );
      if (!mounted) return;
      _options
        ..clear()
        ..addEntries([for (final c in leaves) MapEntry(c.name, c.id)]);
      // Ensure the reserved category is a selectable option.
      final reserved = all.where((c) => c.id == reservedCategoryId);
      if (reserved.isNotEmpty) {
        _options[reserved.first.name] = reservedCategoryId;
      }
      setState(() => _rows = AsyncValue.data(rows));
    } on Object catch (error, stack) {
      if (!mounted) return;
      setState(() => _rows = AsyncValue.error(error, stack));
    }
  }

  /// Origin icon per item (RF-05.7): AI = sparkles, App = phone, User = pencil.
  IconData _sourceIcon(CategorySource source) => switch (source) {
        CategorySource.ai => Icons.auto_awesome,
        CategorySource.app => Icons.smartphone,
        CategorySource.user => Icons.edit,
      };

  void _setCategory(int index, String? categoryId) {
    if (categoryId == null) return;
    final rows = _rows;
    if (rows is! AsyncData<List<ReceiptItemReview>>) return;
    final updated = [...rows.value];
    updated[index] = updated[index].copyWith(
      categoryId: categoryId,
      categorySource: CategorySource.user,
    );
    setState(() => _rows = AsyncValue.data(updated));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = _rows;

    return FScaffold(
      header: FHeader(title: Text(l10n.reviewTitle)),
      child: switch (rows) {
        AsyncData(:final value) => _reviewView(l10n, value),
        AsyncError() => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.scanError, textAlign: TextAlign.center),
            ),
          ),
        _ => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(l10n.reviewPreparing),
              ],
            ),
          ),
      },
    );
  }

  Widget _reviewView(AppLocalizations l10n, List<ReceiptItemReview> rows) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.args.draft.merchant != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    widget.args.draft.merchant!,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              for (var i = 0; i < rows.length; i++) _itemRow(l10n, rows, i),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l10n.receiptTotalLabel,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(Money.formatBrl(widget.args.draft.totalCents),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
        // SafeArea keeps the Salvar button above the system navigation/gesture
        // bar (it was overlapping it on phones with gesture navigation).
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FButton(
              onPress: _submitting ? null : () => _confirm(l10n, rows),
              child: Text(l10n.saveButton),
            ),
          ),
        ),
      ],
    );
  }

  Widget _itemRow(
    AppLocalizations l10n,
    List<ReceiptItemReview> rows,
    int index,
  ) {
    final item = rows[index];
    final uncategorized = item.categoryId == reservedCategoryId;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(
          color: uncategorized ? const Color(0xFFD32F2F) : const Color(0x22000000),
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_sourceIcon(item.categorySource), size: 16),
              const SizedBox(width: 6),
              Expanded(child: Text(item.description)),
              Text(Money.formatBrl(item.totalPriceCents)),
            ],
          ),
          const SizedBox(height: 6),
          FSelect<String>(
            items: _options,
            hint: l10n.selectHint,
            control: FSelectControl<String>.lifted(
              value: item.categoryId,
              onChange: (v) => _setCategory(index, v),
            ),
          ),
          if (uncategorized)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: FButton(
                variant: FButtonVariant.outline,
                onPress: () => _createCategory(l10n, index, item.aiSuggestedCategory),
                child: Text(l10n.reviewCreateCategory),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _createCategory(
    AppLocalizations l10n,
    int index,
    String? suggestedName,
  ) async {
    final controller = TextEditingController(text: suggestedName ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.reviewNewCategoryTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.reviewNewCategoryLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.dialogCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(l10n.saveButton),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    try {
      final repo = await ref.read(categoryRepositoryProvider.future);
      final created = await repo.create(actorRole: UserRole.admin, name: name);
      if (!mounted) return;
      // Make it selectable and assign it to this line.
      _options[created.name] = created.id;
      _setCategory(index, created.id);
    } on CategoryException catch (error) {
      if (!mounted) return;
      await _alert(l10n, error.toString());
    }
  }

  Future<void> _confirm(
    AppLocalizations l10n,
    List<ReceiptItemReview> rows,
  ) async {
    final confirmed = ConfirmedReceipt(
      source: widget.args.source,
      extractionSource: widget.args.extractionSource,
      merchant: widget.args.draft.merchant,
      cnpj: widget.args.draft.cnpj,
      accessKey: widget.args.draft.accessKey,
      issuedAt: widget.args.draft.issuedAt,
      paymentMethod: widget.args.draft.paymentMethod,
      totalCents: widget.args.draft.totalCents,
      items: rows,
    );

    final validation = ref.read(receiptValidatorProvider).validate(confirmed);

    // Blocking: invalid date.
    if (!validation.dateValid) {
      await _alert(l10n, l10n.reviewDateInvalid);
      return;
    }

    // Warning: total / weighed-line mismatch.
    if (validation.hasWarnings) {
      final parts = <String>[];
      if (!validation.totalMatches) {
        parts.add(l10n.reviewTotalMismatch(
          Money.formatBrl(validation.lineSumCents),
          Money.formatBrl(confirmed.totalCents),
        ));
      }
      if (validation.weighedMismatchIndexes.isNotEmpty) {
        parts.add(l10n.reviewWeighedMismatch);
      }
      final ok = await _confirmDialog(l10n, l10n.reviewWarningTitle, parts.join('\n\n'));
      if (!ok) return;
    }

    // Uncategorized confirmation.
    final uncategorized =
        rows.where((r) => r.categoryId == reservedCategoryId).length;
    if (uncategorized > 0) {
      final ok = await _confirmDialog(
        l10n,
        l10n.reviewTitle,
        l10n.reviewUncategorized(uncategorized),
      );
      if (!ok) return;
    }

    await _save(l10n, confirmed);
  }

  Future<void> _save(AppLocalizations l10n, ConfirmedReceipt confirmed) async {
    setState(() => _submitting = true);
    try {
      final repo = await ref.read(receiptRepositoryProvider.future);
      await repo.save(confirmed);
      if (!mounted) return;
      context.go('/');
    } on DuplicateReceiptException {
      if (!mounted) return;
      await _alert(l10n, l10n.reviewDuplicate);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _alert(AppLocalizations l10n, String message) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.dialogOk),
            ),
          ],
        ),
      );

  Future<bool> _confirmDialog(
    AppLocalizations l10n,
    String title,
    String message,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.dialogCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.saveButton),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
