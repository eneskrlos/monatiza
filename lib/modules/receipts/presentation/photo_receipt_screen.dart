import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/modules/ai/ai.dart' show AiException;
import 'package:monatiza/modules/categories/categories.dart'
    show activeLeafCategoriesProvider;
import 'package:monatiza/modules/receipts/domain/photo_read_result.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_providers.dart';

/// Takes or picks a photo of a receipt, reads it with Gemini and shows the
/// parsed draft with the proposed categories (RF-01.3/RF-04). Confirming,
/// validating and saving the receipt is the review screen (T-10); this screen
/// only displays what was read.
class PhotoReceiptScreen extends ConsumerStatefulWidget {
  const PhotoReceiptScreen({super.key, ImagePicker? picker})
      : _injectedPicker = picker;

  final ImagePicker? _injectedPicker;

  @override
  ConsumerState<PhotoReceiptScreen> createState() => _PhotoReceiptScreenState();
}

class _PhotoReceiptScreenState extends ConsumerState<PhotoReceiptScreen> {
  late final ImagePicker _picker = widget._injectedPicker ?? ImagePicker();

  AsyncValue<PhotoReadResult>? _result;

  Future<void> _pick(ImageSource source) async {
    final picked = await _picker.pickImage(source: source);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;

    setState(() => _result = const AsyncValue.loading());
    try {
      final leaves = await ref.read(activeLeafCategoriesProvider.future);
      final result = await ref.read(photoReceiptReaderProvider).read(
            bytes,
            leafCategories: [for (final c in leaves) c.name],
          );
      if (!mounted) return;
      setState(() => _result = AsyncValue.data(result));
    } on ReceiptReadException catch (error, stack) {
      if (!mounted) return;
      setState(() => _result = AsyncValue.error(error, stack));
    } on AiException catch (error, stack) {
      if (!mounted) return;
      setState(() => _result = AsyncValue.error(error, stack));
    }
  }

  void _reset() => setState(() => _result = null);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final result = _result;

    return FScaffold(
      header: FHeader(title: Text(l10n.photoReceiptTitle)),
      child: switch (result) {
        null => _pickerView(l10n),
        AsyncData(:final value) => _draftView(l10n, value),
        AsyncError() => _errorView(l10n),
        _ => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(l10n.photoProcessing),
              ],
            ),
          ),
      },
    );
  }

  Widget _pickerView(AppLocalizations l10n) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FButton(
              onPress: () => _pick(ImageSource.camera),
              child: Text(l10n.photoTakePhoto),
            ),
            const SizedBox(height: 12),
            FButton(
              variant: FButtonVariant.outline,
              onPress: () => _pick(ImageSource.gallery),
              child: Text(l10n.photoChooseGallery),
            ),
          ],
        ),
      );

  Widget _errorView(AppLocalizations l10n) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.photoError, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FButton(onPress: _reset, child: Text(l10n.scanTryAgain)),
            ],
          ),
        ),
      );

  Widget _draftView(AppLocalizations l10n, PhotoReadResult result) {
    final draft = result.draft;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (draft.merchant != null)
          Text(draft.merchant!,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        for (var i = 0; i < draft.items.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(draft.items[i].description),
                      Text(
                        result.suggestions[i].category,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Text(Money.formatBrl(draft.items[i].totalPriceCents)),
              ],
            ),
          ),
        const Divider(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l10n.receiptTotalLabel,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(Money.formatBrl(draft.totalCents),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 16),
        Text(l10n.scanReviewPending),
      ],
    );
  }
}
