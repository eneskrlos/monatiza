import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
// TEMP T-24 (diagnóstico): se usa solo para mostrar el texto crudo de ML Kit.
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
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

  // ───────────────────────────────────────────────────────────────────────
  // TEMP T-24 (diagnóstico): corre ML Kit sobre una foto y muestra, por bloque
  // y por línea, el TEXTO CRUDO con su posición (boundingBox), en un diálogo
  // para copiarlo. NO guarda el texto ni la foto, y NO escribe nada en logs;
  // el contenido no sale del celular hasta que lo pegues tú. Eliminar este
  // bloque (y los dos imports marcados TEMP T-24) cuando el parser quede
  // ajustado.
  String _box(Rect? r) => r == null
      ? '[sem box]'
      : '[${r.left.round()},${r.top.round()},'
          '${r.right.round()},${r.bottom.round()}]';

  Future<void> _diagnoseOcr() async {
    final picked = await _picker.pickImage(source: ImageSource.camera);
    if (picked == null || !mounted) return;

    setState(() => _state = const AsyncValue.loading());
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    String display;
    try {
      final recognized =
          await recognizer.processImage(InputImage.fromFilePath(picked.path));
      final out = StringBuffer();
      out.writeln('box = [left,top,right,bottom]  corners = (x,y) horário desde sup.esq.');
      for (var b = 0; b < recognized.blocks.length; b++) {
        final block = recognized.blocks[b];
        out.writeln('BLOCO $b ${_box(block.boundingBox)}');
        for (var l = 0; l < block.lines.length; l++) {
          final line = block.lines[l];
          final corners =
              line.cornerPoints.map((p) => '(${p.x},${p.y})').join(';');
          out.writeln('  L$l ${_box(line.boundingBox)} '
              'c=[${corners.isEmpty ? 'sem corners' : corners}]  ${line.text}');
        }
      }
      final dump = out.toString().trim();
      display = dump.isEmpty ? '(vazio)' : dump;
    } on Object catch (error) {
      display = 'ERRO no OCR: $error';
    } finally {
      await recognizer.close();
    }
    if (!mounted) return;
    setState(() => _state = null);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Texto do OCR (diagnóstico)'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(child: SelectableText(display)),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: display));
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('Copiar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
  // ───────────────────────────────────────────────────────────────────────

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
            // TEMP T-24 (diagnóstico): botón para ver el texto crudo de ML Kit.
            // Eliminar junto con _diagnoseOcr cuando el parser quede ajustado.
            const SizedBox(height: 12),
            FButton(
              variant: FButtonVariant.outline,
              onPress: _diagnoseOcr,
              child: const Text('Ver texto do OCR (diagnóstico)'),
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
