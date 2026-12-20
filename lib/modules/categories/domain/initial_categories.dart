/// Initial categories seeded on first run (doc/plan.md section 7; spelling
/// confirmed by Ernes, P-01, 19/12/2026).
///
/// The ids are FIXED and identical on both phones, so that after syncing the
/// two devices converge on a single row per category instead of creating
/// duplicates. Seeded rows are stamped with [seedHlc] / [seedUpdatedBy]: the
/// smallest possible HLC, so any real edit made later always wins on merge.
library;

/// A category in the initial seed.
class InitialCategory {
  const InitialCategory({
    required this.id,
    required this.name,
    this.parentId,
  });

  final String id;
  final String name;
  final String? parentId;
}

/// Id of the reserved `Sem categoria` (RF-07.5). It can never be renamed,
/// deactivated, merged or deleted.
const String reservedCategoryId = '00000000-0000-4000-8000-000000000000';

/// Fixed, smallest HLC for seeded rows (`<physical 0>-<counter 0>-seed`). Any
/// later real edit has a greater physical time, so it wins on sync.
const String seedHlc = '000000000000000-0000-seed';

/// `updated_by` value used for seeded rows.
const String seedUpdatedBy = 'seed';

// Top-level category ids.
const String _gastosFixos = '00000000-0000-4000-8000-000000000001';
const String _variaveis = '00000000-0000-4000-8000-000000000005';
const String _supermercado = '00000000-0000-4000-8000-000000000009';

/// The seed, in display order. Parents appear before their subcategories.
const List<InitialCategory> initialCategories = <InitialCategory>[
  // 1 Gastos fixos
  InitialCategory(id: _gastosFixos, name: 'Gastos fixos'),
  InitialCategory(
      id: '00000000-0000-4000-8000-000000000002',
      name: 'Aluguel',
      parentId: _gastosFixos),
  InitialCategory(
      id: '00000000-0000-4000-8000-000000000003',
      name: 'Academia',
      parentId: _gastosFixos),
  InitialCategory(
      id: '00000000-0000-4000-8000-000000000004',
      name: 'Internet',
      parentId: _gastosFixos),
  // 2 Variáveis
  InitialCategory(id: _variaveis, name: 'Variáveis'),
  InitialCategory(
      id: '00000000-0000-4000-8000-000000000006',
      name: 'Energia',
      parentId: _variaveis),
  InitialCategory(
      id: '00000000-0000-4000-8000-000000000007',
      name: 'Água',
      parentId: _variaveis),
  InitialCategory(
      id: '00000000-0000-4000-8000-000000000008',
      name: 'Transporte',
      parentId: _variaveis),
  // 3 Supermercado
  InitialCategory(id: _supermercado, name: 'Supermercado'),
  InitialCategory(
      id: '00000000-0000-4000-8000-00000000000a',
      name: 'Comida',
      parentId: _supermercado),
  InitialCategory(
      id: '00000000-0000-4000-8000-00000000000b',
      name: 'Limpeza',
      parentId: _supermercado),
  InitialCategory(
      id: '00000000-0000-4000-8000-00000000000c',
      name: 'Proteína',
      parentId: _supermercado),
  InitialCategory(
      id: '00000000-0000-4000-8000-00000000000d',
      name: 'Bebidas',
      parentId: _supermercado),
  // 4..11 top-level categories without subcategories
  InitialCategory(id: '00000000-0000-4000-8000-00000000000e', name: 'Farmácia'),
  InitialCategory(id: '00000000-0000-4000-8000-00000000000f', name: 'Livraria'),
  InitialCategory(id: '00000000-0000-4000-8000-000000000010', name: 'Papelaria'),
  InitialCategory(
      id: '00000000-0000-4000-8000-000000000011', name: 'Comida fora'),
  InitialCategory(id: '00000000-0000-4000-8000-000000000012', name: 'Casa'),
  InitialCategory(id: '00000000-0000-4000-8000-000000000013', name: 'Cabelo'),
  InitialCategory(id: '00000000-0000-4000-8000-000000000014', name: 'Corpo'),
  InitialCategory(
      id: '00000000-0000-4000-8000-000000000015', name: 'Entretenimento'),
  // Reserved
  InitialCategory(id: reservedCategoryId, name: 'Sem categoria'),
];
