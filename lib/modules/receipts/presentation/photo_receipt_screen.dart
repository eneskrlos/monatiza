import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show AiException, aiAvailabilityProvider;
import 'package:monatiza/modules/categories/categories.dart'
    show activeLeafCategoriesProvider;
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_providers.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_review_screen.dart';

/// Takes or picks a photo of a receipt, reads it with Gemini and opens the
/// review screen with the parsed draft and the AI category suggestions
/// (RF-01.3/RF-04 → RF-02). Review and saving happen there (T-10).
class PhotoReceiptScreen extends ConsumerStatefulWidget {
  const PhotoReceiptScreen({super.key, ImagePicker? picker})
      : _injectedPicker = picker;

  final ImagePicker? _injectedPicker;

  @override
  ConsumerState<PhotoReceiptScreen> createState() => _PhotoReceiptScreenState();
}

class _PhotoReceiptScreenState extends ConsumerState<PhotoReceiptScreen> {
  late final ImagePicker _picker = widget._injectedPicker ?? ImagePicker();

  AsyncValue<void>? _state;

  Future<void> _pick(ImageSource source) async {
    final picked = await _picker.pickImage(source: source);
    if (picked == null) return;
    if (!mounted) return;

    setState(() => _state = const AsyncValue.loading());
    try {
      final availability = await ref.read(aiAvailabilityProvider.future);
      final ReceiptReviewArgs args;
      if (availability.isEnabled) {
        // AI mode: Gemini extracts the receipt and proposes categories (T-09).
        final bytes = await picked.readAsBytes();
        final leaves = await ref.read(activeLeafCategoriesProvider.future);
        final reader = await ref.read(photoReceiptReaderProvider.future);
        final result = await reader.read(
          bytes,
          leafCategories: [for (final c in leaves) c.name],
        );
        args = ReceiptReviewArgs(
          draft: result.draft,
          source: 'PHOTO',
          extractionSource: 'AI',
          useAi: true,
          suggestions: result.suggestions,
        );
      } else {
        // No-AI mode: read the photo on-device with ML Kit (RF-05.6).
        final draft =
            await ref.read(mlKitReceiptReaderProvider).readFromFile(picked.path);
        args = ReceiptReviewArgs(
          draft: draft,
          source: 'PHOTO',
          extractionSource: 'APP_OCR',
          useAi: false,
        );
      }
      if (!mounted) return;
      context.pushReplacement('/revisar-ticket', extra: args);
    } on ReceiptReadException catch (error, stack) {
      if (!mounted) return;
      setState(() => _state = AsyncValue.error(error, stack));
    } on AiException catch (error, stack) {
      if (!mounted) return;
      setState(() => _state = AsyncValue.error(error, stack));
    }
  }

  void _reset() => setState(() => _state = null);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = _state;

    return FScaffold(
      header: FHeader(title: Text(l10n.photoReceiptTitle)),
      child: switch (state) {
        null => _pickerView(l10n),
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
}
