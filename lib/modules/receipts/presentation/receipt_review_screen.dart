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
import 'package:monatiza/modules/receipts/domain/access_key.dart';
import 'package:monatiza/modules/receipts/domain/duplicate_finder.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_endpoints.dart';
import 'package:monatiza/modules/receipts/presentation/duplicate_message.dart';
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
/// lets the user change it or create a new one, and — for the no-AI OCR read
/// (T-24) — complete a missing price or name, fix values, remove a line that is
/// not a product, and resolve totals before saving.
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

  /// Receipt total, editable (T-24): the OCR can misread it too.
  late int _totalCents;

  /// Whether [_totalCents] is a value read from the ticket (or set by the user).
  late bool _totalKnown;

  /// Access key, editable on this screen (T-28): the QR/AI read may be wrong or
  /// unreadable. Starts from the draft; the user can correct it by hand or by
  /// re-scanning the QR. If it stays invalid, the receipt is saved with no key.
  late String? _accessKey;

  /// Set when the last save dropped an invalid key, to confirm it to the user.
  bool _savedWithoutKey = false;

  final _scroll = ScrollController();

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _issuedAt = widget.args.draft.issuedAt;
    _totalCents = widget.args.draft.totalCents;
    _totalKnown = widget.args.draft.totalRead;
    _accessKey = widget.args.draft.accessKey;
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _rows = const AsyncValue.loading());
    try {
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

  List<ReceiptItemReview> get _currentRows =>
      switch (_rows) { AsyncData(:final value) => value, _ => const [] };

  void _updateRows(List<ReceiptItemReview> rows) =>
      setState(() => _rows = AsyncValue.data(rows));

  // ── Derived totals ────────────────────────────────────────────────────────

  /// Sum of the line totals that have a price (missing-price lines excluded).
  int _sumCents(List<ReceiptItemReview> rows) => rows
      .where((r) => !r.priceMissing)
      .fold<int>(0, (acc, r) => acc + r.totalPriceCents);

  bool _hasMissingPrice(List<ReceiptItemReview> rows) =>
      rows.any((r) => r.priceMissing);

  /// True when there is an access key but its check digit does not validate
  /// (T-28). A null/blank key is not "invalid" — the receipt simply has no key.
  bool get _keyInvalid {
    final key = _accessKey;
    return key != null && key.trim().isNotEmpty && !AccessKey.isValid(key);
  }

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
    final rows = [..._currentRows];
    if (index >= rows.length) return;
    rows[index] = rows[index].copyWith(
      categoryId: categoryId,
      categorySource: CategorySource.user,
    );
    _updateRows(rows);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = _rows;

    final leaves =
        ref.watch(activeLeafCategoriesProvider).asData?.value ?? const [];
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
    // One key per line, to scroll to the first incomplete one when saving.
    final keys = [for (var i = 0; i < rows.length; i++) GlobalKey()];
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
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
              if (_keyInvalid) _keyBanner(l10n),
              _dateRow(l10n),
              for (var i = 0; i < rows.length; i++)
                KeyedSubtree(
                  key: keys[i],
                  child: _itemRow(l10n, rows, i, options),
                ),
              const Divider(),
              _totalsBlock(l10n, rows),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FButton(
              onPress: _submitting ? null : () => _confirm(l10n, rows, keys),
              child: Text(l10n.saveButton),
            ),
          ),
        ),
      ],
    );
  }

  // ── Totals block ────────────────────────────────────────────────────────────

  Widget _totalsBlock(AppLocalizations l10n, List<ReceiptItemReview> rows) {
    final sum = _sumCents(rows);
    final hasMissing = _hasMissingPrice(rows);
    final declaredCount = widget.args.draft.declaredItemCount;
    final countMismatch =
        declaredCount != null && declaredCount != rows.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _amountRow(l10n.reviewSumLabel, Money.formatBrl(sum)),
        if (hasMissing)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(l10n.reviewPartialSum,
                style: const TextStyle(color: Color(0xFFB26A00))),
          ),
        const SizedBox(height: 8),
        _totalKnown
            ? _amountRow(
                l10n.reviewCupomTotalLabel, Money.formatBrl(_totalCents),
                bold: true)
            : Text(l10n.reviewTotalNotRead,
                style: const TextStyle(color: Color(0xFFB26A00))),
        const SizedBox(height: 6),
        // Full-width (not beside the amount) so nothing is squeezed on a narrow
        // screen or at a large text scale (T-24).
        FButton(
          variant: FButtonVariant.outline,
          onPress: () => _editTotal(l10n),
          child: Flexible(
            child: Text(l10n.reviewEditTotal, textAlign: TextAlign.center),
          ),
        ),
        if (_totalKnown && sum != _totalCents)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: _amountRow(
              l10n.reviewDifferenceLabel,
              Money.formatBrl((sum - _totalCents).abs()),
              color: const Color(0xFFB26A00),
            ),
          ),
        if (countMismatch)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.reviewItemCountMismatch(declaredCount, rows.length),
              style: const TextStyle(color: Color(0xFFB26A00)),
            ),
          ),
      ],
    );
  }

  Widget _amountRow(String label, String value, {bool bold = false, Color? color}) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      color: color,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text(label, style: style)),
        const SizedBox(width: 8),
        Text(value, style: style),
      ],
    );
  }

  // ── Item row ──────────────────────────────────────────────────────────────

  Widget _itemRow(
    AppLocalizations l10n,
    List<ReceiptItemReview> rows,
    int index,
    Map<String, String> options,
  ) {
    final item = rows[index];
    final uncategorized = item.categoryId == reservedCategoryId;
    final nameMissing = item.description.trim().isEmpty;

    final Color borderColor;
    if (item.incomplete) {
      borderColor = const Color(0xFFD32F2F); // red: blocks saving
    } else if (item.needsReview) {
      borderColor = const Color(0xFFB26A00); // amber: warns
    } else if (uncategorized) {
      borderColor = const Color(0xFFD32F2F);
    } else {
      borderColor = const Color(0x22000000);
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_sourceIcon(item.categorySource), size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: nameMissing
                    ? Text(l10n.reviewNoDescription,
                        style: const TextStyle(
                            fontStyle: FontStyle.italic,
                            color: Color(0xFFD32F2F)))
                    : Text(item.description),
              ),
              const SizedBox(width: 6),
              item.priceMissing
                  ? Text(l10n.reviewNoPrice,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, color: Color(0xFFD32F2F)))
                  : Text(Money.formatBrl(item.totalPriceCents)),
            ],
          ),
          if (item.code != null && item.code!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                l10n.reviewItemCode(item.code!.trim()),
                style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
              ),
            ),
          _badges(l10n, item),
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
                onPress: () =>
                    _createCategory(l10n, index, item.aiSuggestedCategory),
                child: Flexible(
                  child: Text(l10n.reviewCreateCategory,
                      textAlign: TextAlign.center),
                ),
              ),
            ),
          const SizedBox(height: 6),
          // Stacked (not side by side) so the labels never overflow on a narrow
          // screen or with a large text scale (360 dp at 130%, T-24).
          FButton(
            variant: FButtonVariant.outline,
            onPress: () => _editValues(l10n, index),
            child: Flexible(
              child: Text(
                item.priceMissing
                    ? l10n.reviewInformPrice
                    : l10n.reviewEditValues,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 6),
          FButton(
            variant: FButtonVariant.outline,
            onPress: () => _removeItem(l10n, index),
            child: Flexible(
              child: Text(l10n.reviewRemoveItem, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }

  /// Badges and warnings for a line (text + icon, never color alone — T-24).
  Widget _badges(AppLocalizations l10n, ReceiptItemReview item) {
    final widgets = <Widget>[];
    if (item.totalSource == TotalSource.calculated && !item.priceMissing) {
      widgets.add(_badge(Icons.calculate, l10n.reviewBadgeCalculated,
          const Color(0xFF1565C0)));
    }
    if (item.needsReview) {
      widgets.add(
          _badge(Icons.warning_amber, l10n.reviewBadgeReview, const Color(0xFFB26A00)));
    }
    final notes = <Widget>[];
    if (item.totalSource == TotalSource.calculated && !item.priceMissing) {
      notes.add(Text(l10n.reviewCalculatedHelp,
          style: const TextStyle(fontSize: 12, color: Color(0xFF666666))));
    }
    if (item.totalSource == TotalSource.mismatch &&
        item.printedTotalCents != null) {
      notes.add(Text(
        l10n.reviewItemMismatch(
          Money.formatBrl(item.printedTotalCents!),
          Money.formatBrl(item.totalPriceCents),
        ),
        style: const TextStyle(fontSize: 12, color: Color(0xFFB26A00)),
      ));
    }
    if (widgets.isEmpty && notes.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widgets.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 4, children: widgets),
          ...notes,
        ],
      ),
    );
  }

  Widget _badge(IconData icon, String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, color: color)),
          ],
        ),
      );

  // ── Editing values / total ──────────────────────────────────────────────────

  Future<void> _editValues(AppLocalizations l10n, int index) async {
    final rows = _currentRows;
    if (index >= rows.length) return;
    final item = rows[index];
    final nameMissing = item.description.trim().isEmpty;

    final result = await showDialog<_EditedValues>(
      context: context,
      builder: (context) => _EditValuesDialog(
        l10n: l10n,
        nameMissing: nameMissing,
        initialName: item.description,
        initialPrice:
            item.priceMissing ? '' : Money.formatCents(item.unitPriceCents),
        initialTotal:
            item.priceMissing ? '' : Money.formatCents(item.totalPriceCents),
      ),
    );

    if (result == null || !mounted) return;

    final updated = [..._currentRows];
    var row = updated[index];
    if (result.name != null && result.name!.isNotEmpty) {
      row = row.copyWith(description: result.name, descriptionMissing: false);
    }
    if (result.unitPriceCents != null) {
      row = row.copyWith(unitPriceCents: result.unitPriceCents);
    }
    if (result.totalPriceCents != null) {
      // A user-entered total is authoritative: clear the "missing" flag and
      // mark it as read so the Calculado/Revisar badges go away.
      row = row.copyWith(
        totalPriceCents: result.totalPriceCents,
        priceMissing: false,
        totalSource: TotalSource.read,
      );
    }
    updated[index] = row;
    _updateRows(updated);
  }

  Future<void> _editTotal(AppLocalizations l10n) async {
    final result = await showDialog<int>(
      context: context,
      builder: (context) => _EditTotalDialog(
        l10n: l10n,
        initialTotal: _totalKnown ? Money.formatCents(_totalCents) : '',
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _totalCents = result;
      _totalKnown = true;
    });
  }

  Future<void> _removeItem(AppLocalizations l10n, int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.reviewRemoveItemTitle),
        content: Text(l10n.reviewRemoveItemBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.dialogCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.reviewRemoveConfirm),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final updated = [..._currentRows]..removeAt(index);
    _updateRows(updated);
  }

  // ── Date row (T-22) ──────────────────────────────────────────────────────────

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

  // ── Save ────────────────────────────────────────────────────────────────────

  // ── Access key (T-28) ───────────────────────────────────────────────────

  /// Warning shown when the access key's check digit is invalid: lets the user
  /// correct the key by hand or re-scan the QR; otherwise the receipt can still
  /// be saved with no fiscal key.
  Widget _keyBanner(AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.reviewKeyInvalid,
            style: TextStyle(
              color: scheme.onErrorContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.reviewKeyInvalidHelp,
            style: TextStyle(color: scheme.onErrorContainer),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FButton(
                  variant: FButtonVariant.outline,
                  onPress: () => _fixKey(l10n),
                  child: Text(l10n.reviewKeyFix),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FButton(
                  variant: FButtonVariant.outline,
                  onPress: () => _scanKey(l10n),
                  child: Text(l10n.reviewKeyScan),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Manual correction: normalize the typed key and keep it. The banner stays
  /// if it is still invalid; a valid key is checked for an existing receipt.
  Future<void> _fixKey(AppLocalizations l10n) async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) =>
          _EditKeyDialog(l10n: l10n, initial: _accessKey ?? ''),
    );
    if (result == null || !mounted) return;
    final normalized = AccessKey.normalize(result);
    setState(() => _accessKey = normalized);
    await _afterKeyChanged(l10n, normalized);
  }

  /// Re-scan the ticket QR and replace ONLY the key, keeping the reviewed items
  /// and total. Validates the official host like the main scanner, takes the
  /// key from the QR's `p` parameter, and checks the key's CNPJ (positions
  /// 7–20) against the ticket's before replacing. Cancelling or an unusable QR
  /// changes nothing (T-28).
  Future<void> _scanKey(AppLocalizations l10n) async {
    final raw = await context.push<String>('/escanear-chave');
    if (raw == null || !mounted) return;

    final Uri uri;
    try {
      uri = SefazEndpoints.resolve(raw);
    } on ReceiptReadException {
      if (mounted) await _alert(l10n, l10n.reviewKeyQrInvalid);
      return;
    }
    final p = uri.queryParameters['p'];
    final key = AccessKey.normalize(p?.split('|').first);
    if (key == null || !AccessKey.isValid(key)) {
      await _alert(l10n, l10n.reviewKeyQrInvalid);
      return;
    }

    // Compare the key's CNPJ with the ticket's, keeping letters (no punctuation).
    final keyCnpj = AccessKey.cnpjOf(key)!;
    final ticketCnpj = AccessKey.normalize(widget.args.draft.cnpj);
    if (ticketCnpj != null) {
      if (ticketCnpj != keyCnpj) {
        final ok = await _confirmDialog(
          l10n,
          l10n.reviewTitle,
          l10n.reviewKeyOtherTicket,
          confirmLabel: l10n.dialogOk,
        );
        if (!ok) return;
      }
    } else {
      final ok = await _confirmDialog(
        l10n,
        l10n.reviewTitle,
        l10n.reviewKeyNoTicketCnpj(keyCnpj),
        confirmLabel: l10n.dialogOk,
      );
      if (!ok) return;
    }

    if (!mounted) return;
    setState(() => _accessKey = key);
    await _afterKeyChanged(l10n, key);
  }

  /// After the key changes, warn (only) when a valid key is already stored.
  Future<void> _afterKeyChanged(AppLocalizations l10n, String? key) async {
    if (key == null || !AccessKey.isValid(key)) return;
    final repo = await ref.read(receiptRepositoryProvider.future);
    if (!mounted) return;
    if (await repo.accessKeyExists(key)) {
      if (!mounted) return;
      await _alert(l10n, l10n.reviewDuplicate);
    }
  }

  Future<void> _confirm(
    AppLocalizations l10n,
    List<ReceiptItemReview> rows,
    List<GlobalKey> keys,
  ) async {
    // Blocking (T-24): an item without a price or without a name. Do not
    // disable the button — show the message and jump to the first one.
    final firstIncomplete = rows.indexWhere((r) => r.incomplete);
    if (firstIncomplete != -1) {
      await _alert(l10n, l10n.reviewIncompleteItems);
      if (!mounted) return;
      final ctx = keys[firstIncomplete].currentContext;
      if (ctx != null && ctx.mounted) {
        await Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 250), alignment: 0.1);
      }
      return;
    }

    final confirmed = ConfirmedReceipt(
      source: widget.args.source,
      extractionSource: widget.args.extractionSource,
      merchant: widget.args.draft.merchant,
      cnpj: widget.args.draft.cnpj,
      accessKey: _accessKey,
      issuedAt: _issuedAt,
      paymentMethod: widget.args.draft.paymentMethod,
      totalCents: _totalCents,
      items: rows,
    );

    final validation = ref.read(receiptValidatorProvider).validate(confirmed);

    // Blocking date checks (T-22).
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

    // Warning: the sum does not match the (known) receipt total. Show both and
    // the (positive) difference, and ask for confirmation (T-24).
    final sum = _sumCents(rows);
    if (_totalKnown && sum != _totalCents) {
      final ok = await _confirmDialog(
        l10n,
        l10n.reviewMismatchTitle,
        l10n.reviewMismatchBody(
          Money.formatBrl(sum),
          Money.formatBrl(_totalCents),
          Money.formatBrl((sum - _totalCents).abs()),
        ),
        confirmLabel: l10n.reviewSaveAnyway,
        cancelLabel: l10n.reviewReviewAction,
      );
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

    // Access key (T-28): save the normalized key when valid. If it is present
    // but its check digit is invalid and the user did not fix it, confirm and
    // save with no fiscal key (do not block).
    var keyToSave = AccessKey.normalize(_accessKey);
    _savedWithoutKey = false;
    if (keyToSave != null && !AccessKey.isValid(keyToSave)) {
      final ok = await _confirmDialog(
        l10n,
        l10n.reviewKeyInvalid,
        l10n.reviewKeyInvalidHelp,
        confirmLabel: l10n.reviewKeySaveWithout,
        cancelLabel: l10n.dialogCancel,
      );
      if (!ok) return;
      keyToSave = null;
      _savedWithoutKey = true;
    }

    final toSave = ConfirmedReceipt(
      source: confirmed.source,
      extractionSource: confirmed.extractionSource,
      merchant: confirmed.merchant,
      cnpj: confirmed.cnpj,
      accessKey: keyToSave,
      issuedAt: confirmed.issuedAt,
      paymentMethod: confirmed.paymentMethod,
      totalCents: confirmed.totalCents,
      items: confirmed.items,
    );

    // Possible duplicate without a fiscal guarantee (T-28): warn, let Ernes
    // decide. Runs even with a valid key (to catch a keyless voucher already
    // saved); two valid keys never warn (handled by the finder).
    final dup = await ref.read(receiptDuplicateFinderProvider).check(
          DuplicateCandidate(
            cnpj: confirmed.cnpj,
            name: confirmed.merchant,
            totalCents: confirmed.totalCents,
            issuedAt: confirmed.issuedAt,
            isManual: false,
            hasKey: keyToSave != null,
          ),
        );
    if (!mounted) return;
    if (dup != null) {
      final ok = await _confirmDialog(
        l10n,
        l10n.dupTitle,
        possibleDuplicateMessage(l10n, dup),
        confirmLabel: l10n.reviewSaveAnyway,
        cancelLabel: l10n.reviewReviewAction,
      );
      if (!ok) return;
    }

    await _save(l10n, toSave);
  }

  Future<void> _createCategory(
    AppLocalizations l10n,
    int index,
    String? suggestedName,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _NewCategoryDialog(
        l10n: l10n,
        initialName: suggestedName ?? '',
      ),
    );
    if (name == null || name.isEmpty) return;

    try {
      final repo = await ref.read(categoryRepositoryProvider.future);
      final created = await repo.create(actorRole: UserRole.admin, name: name);
      if (!mounted) return;
      _createdInSession[created.name] = created.id;
      _setCategory(index, created.id);
    } on CategoryException catch (error) {
      if (!mounted) return;
      await _alert(l10n, error.toString());
    }
  }

  Future<void> _save(AppLocalizations l10n, ConfirmedReceipt confirmed) async {
    setState(() => _submitting = true);
    try {
      final repo = await ref.read(receiptRepositoryProvider.future);
      await repo.save(confirmed);
      if (!mounted) return;
      if (_savedWithoutKey) {
        await _alert(l10n, l10n.reviewKeySavedWithout);
        if (!mounted) return;
      }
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
    String message, {
    String? confirmLabel,
    String? cancelLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancelLabel ?? l10n.dialogCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel ?? l10n.saveButton),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

/// Values returned by the edit-values dialog (T-24); a null field was left
/// blank (unchanged).
class _EditedValues {
  const _EditedValues({this.name, this.unitPriceCents, this.totalPriceCents});
  final String? name;
  final int? unitPriceCents;
  final int? totalPriceCents;
}

/// Edit-values dialog (T-24): owns its text controllers and disposes them in
/// [dispose], when the route is fully gone — disposing them right after
/// `showDialog` returns would break the dialog's exit animation (the fields are
/// rebuilt once more with a disposed controller).
class _EditValuesDialog extends StatefulWidget {
  const _EditValuesDialog({
    required this.l10n,
    required this.nameMissing,
    required this.initialName,
    required this.initialPrice,
    required this.initialTotal,
  });

  final AppLocalizations l10n;
  final bool nameMissing;
  final String initialName;
  final String initialPrice;
  final String initialTotal;

  @override
  State<_EditValuesDialog> createState() => _EditValuesDialogState();
}

class _EditValuesDialogState extends State<_EditValuesDialog> {
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.initialName);
  late final TextEditingController _priceCtrl =
      TextEditingController(text: widget.initialPrice);
  late final TextEditingController _totalCtrl =
      TextEditingController(text: widget.initialTotal);
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _totalCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = widget.l10n.reviewNameRequired);
      return;
    }
    int? unit;
    int? total;
    try {
      if (_priceCtrl.text.trim().isNotEmpty) {
        unit = Money.parseToCents(_priceCtrl.text);
      }
      if (_totalCtrl.text.trim().isNotEmpty) {
        total = Money.parseToCents(_totalCtrl.text);
      }
    } on FormatException {
      setState(() => _error = widget.l10n.reviewInvalidNumber);
      return;
    }
    Navigator.of(context).pop(_EditedValues(
      name: name,
      unitPriceCents: unit,
      totalPriceCents: total,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      title: Text(l10n.reviewEditValuesTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: widget.nameMissing,
            decoration: InputDecoration(labelText: l10n.reviewNameLabel),
          ),
          TextField(
            controller: _priceCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.reviewUnitPriceLabel),
          ),
          TextField(
            controller: _totalCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.reviewTotalFieldLabel),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!,
                  style: const TextStyle(color: Color(0xFFD32F2F))),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.dialogCancel),
        ),
        TextButton(onPressed: _submit, child: Text(l10n.saveButton)),
      ],
    );
  }
}

/// Edit-total dialog (T-24); owns and disposes its controller (see
/// [_EditValuesDialog]).
class _EditTotalDialog extends StatefulWidget {
  const _EditTotalDialog({required this.l10n, required this.initialTotal});

  final AppLocalizations l10n;
  final String initialTotal;

  @override
  State<_EditTotalDialog> createState() => _EditTotalDialogState();
}

class _EditTotalDialogState extends State<_EditTotalDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialTotal);
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      Navigator.of(context).pop(Money.parseToCents(_ctrl.text));
    } on FormatException {
      setState(() => _error = widget.l10n.reviewInvalidNumber);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      title: Text(l10n.reviewCupomTotalLabel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: l10n.reviewTotalFieldLabel),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!,
                  style: const TextStyle(color: Color(0xFFD32F2F))),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.dialogCancel),
        ),
        TextButton(onPressed: _submit, child: Text(l10n.saveButton)),
      ],
    );
  }
}

/// New-category dialog (T-23); owns and disposes its controller (see
/// [_EditValuesDialog]).
class _NewCategoryDialog extends StatefulWidget {
  const _NewCategoryDialog({required this.l10n, required this.initialName});

  final AppLocalizations l10n;
  final String initialName;

  @override
  State<_NewCategoryDialog> createState() => _NewCategoryDialogState();
}

class _NewCategoryDialogState extends State<_NewCategoryDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      title: Text(l10n.reviewNewCategoryTitle),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: InputDecoration(labelText: l10n.reviewNewCategoryLabel),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.dialogCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text.trim()),
          child: Text(l10n.saveButton),
        ),
      ],
    );
  }
}

/// Manual access-key correction dialog (T-28); owns and disposes its
/// controller (see [_EditValuesDialog]). Returns the raw typed text (normalized
/// and validated by the caller) or null on cancel.
class _EditKeyDialog extends StatefulWidget {
  const _EditKeyDialog({required this.l10n, required this.initial});

  final AppLocalizations l10n;
  final String initial;

  @override
  State<_EditKeyDialog> createState() => _EditKeyDialogState();
}

class _EditKeyDialogState extends State<_EditKeyDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    return AlertDialog(
      title: Text(l10n.reviewKeyDialogTitle),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.visiblePassword,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: l10n.reviewKeyField),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.dialogCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(l10n.saveButton),
        ),
      ],
    );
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
    return '$ymd${existing.substring(tIndex)}';
  }
  return BrDate.isoLocalMidnight(day);
}
