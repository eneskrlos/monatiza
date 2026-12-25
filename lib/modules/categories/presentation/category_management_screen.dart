import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/categories/domain/category.dart';
import 'package:monatiza/modules/categories/domain/category_exceptions.dart';
import 'package:monatiza/modules/categories/domain/initial_categories.dart';
import 'package:monatiza/modules/categories/domain/user_role.dart';
import 'package:monatiza/modules/categories/presentation/category_providers.dart';

/// Manage categories (RF-07): create, rename, deactivate, merge. Only ADMIN may
/// write; both MVP users are ADMIN (D-44). Reached from Settings (T-17).
class CategoryManagementScreen extends ConsumerWidget {
  const CategoryManagementScreen({super.key});

  // Both household members are ADMIN in the MVP (D-44); there is no login.
  static const _actor = UserRole.admin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final categories = ref.watch(activeCategoriesProvider);

    return FScaffold(
      header: FHeader(title: Text(l10n.categoriesTitle)),
      child: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.categoriesLoadError)),
        data: (list) => ListView(
          // Pushed screen (no bottom bar): add the system navigation/gesture
          // inset to the bottom padding so the last row is not hidden behind it.
          // A ListView drops the automatic inset when it is given explicit
          // padding, so we add it back once (no fixed number, no double count).
          padding: const EdgeInsets.all(16)
              .copyWith(bottom: 16 + MediaQuery.paddingOf(context).bottom),
          children: [
            FButton(
              onPress: () => _createDialog(context, ref, l10n, list),
              // The label is flexible so it wraps to fit the button width
              // instead of overflowing at narrow widths or large system font:
              // FButton's content Row sizes a non-flexible child to its natural
              // single-line width (T-20, criterion 8).
              child: Flexible(
                child: Text(
                  l10n.categoriesCreate,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(height: 16),
            for (final c in list) _row(context, ref, l10n, list, c),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    List<Category> all,
    Category c,
  ) {
    final reserved = c.id == reservedCategoryId;
    return Padding(
      padding: EdgeInsets.only(left: c.isTopLevel ? 0 : 20, bottom: 4),
      child: Row(
        children: [
          // The name takes the whole row on one line; the three actions moved
          // into a "⋮" menu so long names are not squeezed/wrapped and the row
          // never overflows at narrow widths or large system font (T-20).
          Expanded(
            child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (!reserved)
            PopupMenuButton<_RowAction>(
              icon: const Icon(FLucideIcons.ellipsisVertical),
              tooltip: l10n.categoriesActions,
              onSelected: (action) {
                switch (action) {
                  case _RowAction.rename:
                    _renameDialog(context, ref, l10n, c);
                  case _RowAction.deactivate:
                    _run(
                      context,
                      ref,
                      () async =>
                          (await ref.read(categoryRepositoryProvider.future))
                              .deactivate(actorRole: _actor, id: c.id),
                    );
                  case _RowAction.merge:
                    _mergeDialog(context, ref, l10n, all, c);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _RowAction.rename,
                  child: Text(l10n.categoriesRename),
                ),
                PopupMenuItem(
                  value: _RowAction.deactivate,
                  child: Text(l10n.categoriesDeactivate),
                ),
                PopupMenuItem(
                  value: _RowAction.merge,
                  child: Text(l10n.categoriesMerge),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _createDialog(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    List<Category> all,
  ) async {
    final controller = TextEditingController();
    String? parentId;
    final parents = all.where((c) => c.isTopLevel).toList();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.categoriesCreate),
        content: StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(labelText: l10n.categoriesName),
              ),
              const SizedBox(height: 12),
              DropdownButton<String?>(
                isExpanded: true,
                value: parentId,
                hint: Text(l10n.categoriesNoParent),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(l10n.categoriesNoParent),
                  ),
                  for (final p in parents)
                    DropdownMenuItem<String?>(value: p.id, child: Text(p.name)),
                ],
                onChanged: (v) => setState(() => parentId = v),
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
            child: Text(l10n.categoriesCreate),
          ),
        ],
      ),
    );
    if (result != true || controller.text.trim().isEmpty) return;
    if (!context.mounted) return;
    await _run(
      context,
      ref,
      () async => (await ref.read(categoryRepositoryProvider.future)).create(
        actorRole: _actor,
        name: controller.text.trim(),
        parentId: parentId,
      ),
    );
  }

  Future<void> _renameDialog(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    Category c,
  ) async {
    final controller = TextEditingController(text: c.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.categoriesRename),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.categoriesName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.categoriesSave),
          ),
        ],
      ),
    );
    if (ok != true || controller.text.trim().isEmpty) return;
    if (!context.mounted) return;
    await _run(
      context,
      ref,
      () async => (await ref.read(categoryRepositoryProvider.future)).rename(
        actorRole: _actor,
        id: c.id,
        name: controller.text.trim(),
      ),
    );
  }

  Future<void> _mergeDialog(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    List<Category> all,
    Category source,
  ) async {
    final candidates = all
        .where((c) => c.id != source.id && c.id != reservedCategoryId)
        .toList();
    final destId = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.categoriesMergeInto(source.name)),
        children: [
          for (final c in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(c.id),
              child: Text(c.name),
            ),
        ],
      ),
    );
    if (destId == null) return;
    if (!context.mounted) return;
    await _run(
      context,
      ref,
      () async => (await ref.read(categoryRepositoryProvider.future)).merge(
        actorRole: _actor,
        sourceId: source.id,
        destinationId: destId,
      ),
    );
  }

  /// Runs a repository action and shows any error. The list refreshes on its
  /// own: [activeCategoriesProvider] is reactive (T-23), so the database change
  /// re-emits and rebuilds this screen without an explicit invalidate.
  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      await action();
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

/// The per-row actions shown in the "⋮" menu (T-20).
enum _RowAction { rename, deactivate, merge }
