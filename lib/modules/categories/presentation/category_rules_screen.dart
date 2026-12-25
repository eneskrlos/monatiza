import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/categories/domain/category.dart';
import 'package:monatiza/modules/categories/domain/category_exceptions.dart';
import 'package:monatiza/modules/categories/domain/user_role.dart';
import 'package:monatiza/modules/categories/presentation/category_providers.dart';

/// Manage keyword → category rules (RF-05.6, D-60). Reached from Settings (T-17).
class CategoryRulesScreen extends ConsumerWidget {
  const CategoryRulesScreen({super.key});

  // Both household members are ADMIN in the MVP (D-44).
  static const _actor = UserRole.admin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final rules = ref.watch(categoryRulesProvider);

    return FScaffold(
      header: FHeader(title: Text(l10n.rulesTitle)),
      child: rules.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.rulesLoadError)),
        data: (list) => ListView(
          // Pushed screen (no bottom bar): add the system inset once so the
          // last rule is not hidden behind the navigation/gesture bar.
          padding: const EdgeInsets.all(16)
              .copyWith(bottom: 16 + MediaQuery.paddingOf(context).bottom),
          children: [
            Text(l10n.rulesExplain),
            const SizedBox(height: 12),
            FButton(
              onPress: () => _createDialog(context, ref, l10n),
              child: Text(l10n.rulesCreate),
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              Text(l10n.rulesEmpty)
            else
              for (final r in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text('"${r.keyword}" → ${r.categoryName}')),
                      FButton(
                        variant: FButtonVariant.ghost,
                        onPress: () => _run(
                          context,
                          ref,
                          () async =>
                              (await ref.read(categoryRuleRepositoryProvider.future))
                                  .delete(actorRole: _actor, id: r.id),
                        ),
                        child: Text(l10n.rulesDelete),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Future<void> _createDialog(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    final leaves = await ref.read(activeLeafCategoriesProvider.future);
    if (!context.mounted) return;
    if (leaves.isEmpty) return;
    final controller = TextEditingController();
    String categoryId = leaves.first.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.rulesCreate),
        content: StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(labelText: l10n.rulesKeyword),
              ),
              const SizedBox(height: 12),
              DropdownButton<String>(
                isExpanded: true,
                value: categoryId,
                items: [
                  for (final Category c in leaves)
                    DropdownMenuItem<String>(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => categoryId = v ?? categoryId),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.rulesCreate),
          ),
        ],
      ),
    );
    if (ok != true || controller.text.trim().isEmpty) return;
    if (!context.mounted) return;
    await _run(
      context,
      ref,
      () async => (await ref.read(categoryRuleRepositoryProvider.future)).create(
        actorRole: _actor,
        keyword: controller.text.trim(),
        categoryId: categoryId,
      ),
    );
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await action();
      ref.invalidate(categoryRulesProvider);
    } on CategoryException catch (e) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(e.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.commonOk),
            ),
          ],
        ),
      );
    }
  }
}
