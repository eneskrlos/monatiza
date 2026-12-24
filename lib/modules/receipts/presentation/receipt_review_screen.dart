import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/ai/ai.dart' show AiCategorySuggestion;
import 'package:monatiza/modules/categories/categories.dart'
    show
        Category,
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

  /// Categories created from this screen during the review (name -> id). They
  /// are merged into the reactive options so a just-created one is selectable
  /// at once, without waiting for the database stream to re-emit (T-23).
  final Map<String, String> _createdInSession = {};

  /// Emission date, editable on this screen (T-22). Starts from the draft; may
  /// be empty when the AI could not read it (we never default to today).
  late String _issuedAt;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _issuedAt = widget.args.draft.issuedAt;
    _load();
  }

  Future<void> _load() async {
    setState(() => _rows = const AsyncValue.loading());
    try {
      // Snapshot of the leaves for the one-time initial categorization; the
      // select options are derived reactively in build (T-23).
      final leaves = await ref.read(activeLeafCategoriesProvider.future);
      final preparer = await ref.read(receiptPreparerProvider.future);
      final rows = await preparer.prepare(
            draft: widget.args.draft,
            leafCategories: leaves,
            useAi: widget.args.useAi,
            aiSuggestions: widget.args.suggestions,
          );
      if (!mounted) return;
      setState(() => _rows = AsyncValue.data(rows));
    } on Object catch (error, stack) {
      if (!mounted) return;
      setState(() => _rows = AsyncValue.error(error, stack));
    }
  }

  /// Builds the select options (label name -> category id) from the current
  /// leaves plus the reserved "Sem categoria" and any category created from
  /// this screen during the review (T-23).
  Map<String, String> _buildOptions(
    List<Category> leaves,
    List<Category> all,
  ) {
    final options = <String, String>{
      for (final c in leaves) c.name: c.id,
    };
    final reserved = all.where((c) => c.id == reservedCategoryId);
    if (reserved.isNotEmpty) {
      options[reserved.first.name] = reservedCategoryId;
    }
    options.addAll(_createdInSession);
    return options;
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

  /// The emission-date row: shows the date (or a "inform the date" hint when it
  /// is empty) and a button to pick it (T-22).
  Widget _dateRow(AppLocalizations l10n) {
    String? display;
    final current = _issuedAt.trim();
    if (current.isNotEmpty) {
      try {
        display = BrDate.formatIsoDate(current);
      } on FormatException {
        display = null;
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              display == null
                  ? l10n.reviewDateMissing
                  : '${l10n.reviewDateLabel}: $display',
            ),
          ),
          const SizedBox(width: 8),
          FButton(
            variant: FButtonVariant.outline,
            mainAxisSize: MainAxisSize.min,
            onPress: _pickDate,
            child: Text(l10n.reviewEditDate),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    var initial = DateTime(now.year, now.month, now.day);
    final match =
        RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(_issuedAt.trim());
    if (match != null) {
      initial = DateTime(
        int.parse(match[1]!),
        int.parse(match[2]!),
        int.parse(match[3]!),
      );
    }
    final today = DateTime(now.year, now.month, now.day);
    // The receipt date cannot be in the future (T-22): cap the picker at today
    // and clamp an initial date that sits ahead of it.
    if (initial.isAfter(today)) initial = today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    setState(() => _issuedAt = issuedAtForEditedDay(_issuedAt, picked));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = _rows;

    // Reactive options: rebuilt whenever the categories change (T-23), so a new
    // category appears in every row's dropdown without reopening the screen.
    final leaves = ref.watch(activeLeafCategoriesProvider).asData?.value ?? const [];
    final all = ref.watch(activeCategoriesProvider).asData?.value ?? const [];
    final options = _buildOptions(leaves, all);

    return FScaffold(
      header: FHeader(title: Text(l10n.reviewTitle)),
      child: switch (rows) {
        AsyncData(:final value) => _reviewView(l10n, value, options),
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

  Widget _reviewView(
    AppLocalizations l10n,
    List<ReceiptItemReview> rows,
    Map<String, String> options,
  ) {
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
              _dateRow(l10n),
              for (var i = 0; i < rows.length; i++)
                _itemRow(l10n, rows, i, options),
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
    Map<String, String> options,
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
            items: options,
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
      // Make it selectable at once (merged into the reactive options) and
      // assign it to this line (T-23).
      _createdInSession[created.name] = created.id;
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
      issuedAt: _issuedAt,
      paymentMethod: widget.args.draft.paymentMethod,
      totalCents: widget.args.draft.totalCents,
      items: rows,
    );

    final validation = ref.read(receiptValidatorProvider).validate(confirmed);

    // Blocking: no date (AI could not read it), an unparseable date, or a
    // future date (the receipt date must be today or earlier, T-22).
    if (_issuedAt.trim().isEmpty) {
      await _alert(l10n, l10n.reviewDateRequired);
      return;
    }
    if (!validation.dateValid) {
      await _alert(l10n, l10n.reviewDateInvalid);
      return;
    }
    if (validation.dateInFuture) {
      await _alert(l10n, l10n.reviewDateFuture);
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

/// Builds the `issued_at` for a user-picked [day], keeping the time-of-day and
/// offset of [existing] when it has one, or local midnight otherwise (T-22):
/// editing only the day preserves the ticket's time if it had one.
String issuedAtForEditedDay(String existing, DateTime day) {
  final ymd = '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
  final tIndex = existing.indexOf('T');
  if (tIndex == 10) {
    // `YYYY-MM-DD` + `T` + time (+ offset): keep everything after the date.
    return '$ymd${existing.substring(tIndex)}';
  }
  return BrDate.isoLocalMidnight(day);
}
