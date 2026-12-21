import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/modules/reports/domain/report_models.dart';
import 'package:monatiza/modules/reports/presentation/reports_providers.dart';

/// Charts screen with the three RF-09 views: spending by category, monthly
/// evolution and category detail. Sums come from reactive SQL (drift); colors
/// adapt to the active light/dark theme.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FScaffold(
      header: FHeader(title: Text(l10n.reportsTitle)),
      child: FTabs(
        children: [
          FTabEntry(
            label: Text(l10n.reportsTabByCategory),
            child: const _ByCategoryView(),
          ),
          FTabEntry(
            label: Text(l10n.reportsTabMonthly),
            child: const _MonthlyView(),
          ),
          FTabEntry(
            label: Text(l10n.reportsTabDetail),
            child: const _DetailView(),
          ),
        ],
      ),
    );
  }
}

/// A fixed, color-blind-friendly palette for chart series. The values read well
/// on both the light and dark neutral themes.
const List<Color> _seriesPalette = [
  Color(0xFF2563EB),
  Color(0xFF16A34A),
  Color(0xFFF59E0B),
  Color(0xFFDC2626),
  Color(0xFF7C3AED),
  Color(0xFF0891B2),
  Color(0xFFDB2777),
  Color(0xFF65A30D),
];

Color _seriesColor(int i) => _seriesPalette[i % _seriesPalette.length];

String _monthKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

DateTime _addMonths(DateTime d, int months) {
  final total = d.year * 12 + (d.month - 1) + months;
  return DateTime(total ~/ 12, total % 12 + 1, 1);
}

Widget _emptyMessage(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Text(
          text,
          style: TextStyle(color: context.theme.colors.mutedForeground),
        ),
      ),
    );

// ---------------------------------------------------------------------------
// View 1: spending by category (horizontal bars, highest first).
// ---------------------------------------------------------------------------

class _ByCategoryView extends ConsumerStatefulWidget {
  const _ByCategoryView();

  @override
  ConsumerState<_ByCategoryView> createState() => _ByCategoryViewState();
}

class _ByCategoryViewState extends ConsumerState<_ByCategoryView> {
  late DateTime _month = DateTime.now();
  DateRange? _customRange;

  DateRange get _range => _customRange ?? DateRange.month(_month);

  void _shiftMonth(int delta) => setState(() {
        _customRange = null;
        _month = _addMonths(_month, delta);
      });

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(start: _range.start, end: _range.end),
    );
    if (picked != null) {
      setState(() =>
          _customRange = DateRange(start: picked.start, end: picked.end));
    }
  }

  String get _periodLabel {
    if (_customRange == null) return _monthKey(_month);
    return '${BrDateShort.format(_range.start)} – ${BrDateShort.format(_range.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(categoryTotalsProvider(_range));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PeriodBar(
            label: _periodLabel,
            onPrev: _customRange == null ? () => _shiftMonth(-1) : null,
            onNext: _customRange == null ? () => _shiftMonth(1) : null,
            trailing: FButton(
              variant: FButtonVariant.outline,
              onPress: _pickRange,
              child: Text(l10n.reportsPickRange),
            ),
          ),
          const SizedBox(height: 16),
          async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _emptyMessage(context, l10n.reportsEmpty),
            data: (totals) {
              if (totals.isEmpty) {
                return _emptyMessage(context, l10n.reportsEmpty);
              }
              final total =
                  totals.fold<int>(0, (s, t) => s + t.totalCents);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.reportsTotalLabel(Money.formatBrl(total)),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: (totals.length * 44.0).clamp(120.0, 640.0),
                    child: _CategoryBars(totals: totals),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CategoryBars extends StatelessWidget {
  const _CategoryBars({required this.totals});

  final List<CategoryTotal> totals;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final maxCents =
        totals.map((t) => t.totalCents).fold<int>(0, (a, b) => a > b ? a : b);
    final maxY = (maxCents * 1.15).ceilToDouble();

    return BarChart(
      BarChartData(
        rotationQuarterTurns: 1,
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY == 0 ? 1 : maxY,
        barTouchData: BarTouchData(enabled: false),
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 120,
              getTitlesWidget: (value, meta) {
                final i = value.round();
                if (i < 0 || i >= totals.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    totals[i].categoryName,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 11, color: colors.foreground),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < totals.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: totals[i].totalCents.toDouble(),
                  color: colors.primary,
                  width: 18,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(4),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// View 2: monthly evolution (one line per category).
// ---------------------------------------------------------------------------

class _MonthlyView extends ConsumerStatefulWidget {
  const _MonthlyView();

  @override
  ConsumerState<_MonthlyView> createState() => _MonthlyViewState();
}

class _MonthlyViewState extends ConsumerState<_MonthlyView> {
  int _monthsCount = 6;

  /// null until the user picks; then an explicit set of category ids to plot.
  Set<String>? _selected;

  MonthRange get _range {
    final now = DateTime.now();
    final start = _addMonths(DateTime(now.year, now.month, 1), -(_monthsCount - 1));
    return (startMonth: _monthKey(start), endMonth: _monthKey(now));
  }

  List<String> _axisMonths() {
    final now = DateTime.now();
    final base = DateTime(now.year, now.month, 1);
    return [
      for (var i = _monthsCount - 1; i >= 0; i--)
        _monthKey(_addMonths(base, -i)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(monthlyTotalsProvider(_range));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FButton(
                variant: _monthsCount == 6
                    ? FButtonVariant.primary
                    : FButtonVariant.outline,
                onPress: () => setState(() => _monthsCount = 6),
                child: Text(l10n.reportsMonthsCount(6)),
              ),
              const SizedBox(width: 8),
              FButton(
                variant: _monthsCount == 12
                    ? FButtonVariant.primary
                    : FButtonVariant.outline,
                onPress: () => setState(() => _monthsCount = 12),
                child: Text(l10n.reportsMonthsCount(12)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _emptyMessage(context, l10n.reportsEmpty),
            data: (rows) => _buildData(context, l10n, rows),
          ),
        ],
      ),
    );
  }

  Widget _buildData(
    BuildContext context,
    AppLocalizations l10n,
    List<MonthlyCategoryTotal> rows,
  ) {
    if (rows.isEmpty) return _emptyMessage(context, l10n.reportsEmpty);

    // Distinct categories, ordered by total spend (desc), plus the top-5
    // default selection.
    final nameById = <String, String>{};
    final totalById = <String, int>{};
    for (final r in rows) {
      nameById[r.categoryId] = r.categoryName;
      totalById[r.categoryId] = (totalById[r.categoryId] ?? 0) + r.totalCents;
    }
    final ordered = totalById.keys.toList()
      ..sort((a, b) => totalById[b]!.compareTo(totalById[a]!));
    final defaultSel = ordered.take(5).toSet();
    final selected = _selected ?? defaultSel;

    final months = _axisMonths();
    final monthIndex = {for (var i = 0; i < months.length; i++) months[i]: i};

    // category id -> month index -> cents
    final byCat = <String, Map<int, int>>{};
    for (final r in rows) {
      final mi = monthIndex[r.month];
      if (mi == null) continue;
      (byCat[r.categoryId] ??= {})[mi] = r.totalCents;
    }

    final plotted =
        ordered.where(selected.contains).toList(); // keep spend order
    final colorOf = <String, Color>{
      for (var i = 0; i < ordered.length; i++) ordered[i]: _seriesColor(i),
    };

    double maxY = 0;
    for (final id in plotted) {
      for (final v in (byCat[id] ?? {}).values) {
        if (v > maxY) maxY = v.toDouble();
      }
    }
    maxY = (maxY * 1.15).ceilToDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FButton(
            variant: FButtonVariant.outline,
            onPress: () => _pickCategories(context, ordered, nameById, selected),
            child: Text(l10n.reportsSelectCategories),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 280,
          child: plotted.isEmpty
              ? _emptyMessage(context, l10n.reportsEmpty)
              : LineChart(
                  _lineData(context, months, plotted, byCat, colorOf,
                      maxY == 0 ? 1 : maxY),
                ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final id in plotted)
              _LegendDot(color: colorOf[id]!, label: nameById[id] ?? ''),
          ],
        ),
      ],
    );
  }

  LineChartData _lineData(
    BuildContext context,
    List<String> months,
    List<String> plotted,
    Map<String, Map<int, int>> byCat,
    Map<String, Color> colorOf,
    double maxY,
  ) {
    final colors = context.theme.colors;
    return LineChartData(
      minX: 0,
      maxX: (months.length - 1).toDouble(),
      minY: 0,
      maxY: maxY,
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        getDrawingHorizontalLine: (_) =>
            FlLine(color: colors.border, strokeWidth: 0.5),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles:
            const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 52,
            getTitlesWidget: (value, meta) => Text(
              Money.formatCents(value.round()),
              style: TextStyle(fontSize: 9, color: colors.mutedForeground),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            interval: 1,
            getTitlesWidget: (value, meta) {
              final i = value.round();
              if (i < 0 || i >= months.length) return const SizedBox.shrink();
              return Text(
                months[i].substring(5), // 'MM'
                style: TextStyle(fontSize: 10, color: colors.foreground),
              );
            },
          ),
        ),
      ),
      lineBarsData: [
        for (final id in plotted)
          LineChartBarData(
            isCurved: false,
            color: colorOf[id],
            barWidth: 2,
            dotData: const FlDotData(show: true),
            spots: [
              for (var i = 0; i < months.length; i++)
                FlSpot(i.toDouble(), ((byCat[id] ?? {})[i] ?? 0).toDouble()),
            ],
          ),
      ],
    );
  }

  Future<void> _pickCategories(
    BuildContext context,
    List<String> ordered,
    Map<String, String> nameById,
    Set<String> current,
  ) async {
    final working = {...current};
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(AppLocalizations.of(context)!.reportsSelectCategories),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final id in ordered)
                  CheckboxListTile(
                    value: working.contains(id),
                    title: Text(nameById[id] ?? ''),
                    onChanged: (v) => setLocal(() {
                      if (v ?? false) {
                        working.add(id);
                      } else {
                        working.remove(id);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLocalizations.of(context)!.dialogCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(working),
              child: Text(AppLocalizations.of(context)!.dialogOk),
            ),
          ],
        ),
      ),
    );
    if (result != null) setState(() => _selected = result);
  }
}

// ---------------------------------------------------------------------------
// View 3: category detail (list of products with totals).
// ---------------------------------------------------------------------------

class _DetailView extends ConsumerStatefulWidget {
  const _DetailView();

  @override
  ConsumerState<_DetailView> createState() => _DetailViewState();
}

class _DetailViewState extends ConsumerState<_DetailView> {
  late DateTime _month = DateTime.now();
  String? _categoryId;

  DateRange get _range => DateRange.month(_month);

  void _shiftMonth(int delta) =>
      setState(() => _month = _addMonths(_month, delta));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final categoriesAsync = ref.watch(categoryTotalsProvider(_range));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PeriodBar(
            label: _monthKey(_month),
            onPrev: () => _shiftMonth(-1),
            onNext: () => _shiftMonth(1),
          ),
          const SizedBox(height: 16),
          categoriesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _emptyMessage(context, l10n.reportsEmpty),
            data: (cats) {
              if (cats.isEmpty) return _emptyMessage(context, l10n.reportsEmpty);
              final selected =
                  cats.any((c) => c.categoryId == _categoryId)
                      ? _categoryId!
                      : cats.first.categoryId;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CategoryChooser(
                    categories: cats,
                    selectedId: selected,
                    onPick: (id) => setState(() => _categoryId = id),
                  ),
                  const SizedBox(height: 16),
                  _ProductList(categoryId: selected, range: _range),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CategoryChooser extends StatelessWidget {
  const _CategoryChooser({
    required this.categories,
    required this.selectedId,
    required this.onPick,
  });

  final List<CategoryTotal> categories;
  final String selectedId;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FButton(
      variant: FButtonVariant.outline,
      onPress: () async {
        final picked = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(l10n.reportsPickCategory),
            children: [
              for (final c in categories)
                SimpleDialogOption(
                  onPressed: () => Navigator.of(context).pop(c.categoryId),
                  child: Text(
                      '${c.categoryName} — ${Money.formatBrl(c.totalCents)}'),
                ),
            ],
          ),
        );
        if (picked != null) onPick(picked);
      },
      child: Text(
        categories
            .firstWhere((c) => c.categoryId == selectedId)
            .categoryName,
      ),
    );
  }
}

class _ProductList extends ConsumerWidget {
  const _ProductList({required this.categoryId, required this.range});

  final String categoryId;
  final DateRange range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(
      productTotalsProvider((categoryId: categoryId, range: range)),
    );
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _emptyMessage(context, l10n.reportsEmpty),
      data: (products) {
        if (products.isEmpty) return _emptyMessage(context, l10n.reportsEmpty);
        final total = products.fold<int>(0, (s, p) => s + p.totalCents);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.reportsTotalLabel(Money.formatBrl(total)),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            for (final p in products)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.description),
                          Text(
                            l10n.reportsProductLines(p.lineCount),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.theme.colors.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      Money.formatBrl(p.totalCents),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Shared small widgets.
// ---------------------------------------------------------------------------

class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.label,
    this.onPrev,
    this.onNext,
    this.trailing,
  });

  final String label;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        FButton.icon(
          variant: FButtonVariant.ghost,
          onPress: onPrev,
          child: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            semanticsLabel: '${l10n.reportsTitle}: $label',
          ),
        ),
        FButton.icon(
          variant: FButtonVariant.ghost,
          onPress: onNext,
          child: const Icon(Icons.chevron_right),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, color: color),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

/// Compact dd/mm date for the custom-range label (BR order).
abstract final class BrDateShort {
  static String format(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}
