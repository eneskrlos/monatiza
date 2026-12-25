import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/brand_header.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/l10n/month_label.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/core/ui/brand_colors.dart';
import 'package:monatiza/modules/reports/domain/report_models.dart';
import 'package:monatiza/modules/reports/presentation/reports_providers.dart';

/// Supplies "now" for the period selectors, so the written month/year and the
/// arrow navigation can be tested deterministically. Overridden in tests.
final reportsClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Charts screen with the three RF-09 views: spending by category, monthly
/// evolution and category detail. Sums come from reactive SQL (drift); colors
/// adapt to the active light/dark theme (T-20).
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FScaffold(
      childPad: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BrandHeader(title: l10n.reportsTitle),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FTabs(
                // Give each tab's content a bounded viewport so its
                // SingleChildScrollView actually scrolls (and swiping between
                // tabs works). Without this, FTabs sizes the content to its
                // intrinsic height and the overflow is clipped under the bar.
                expands: true,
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
            ),
          ),
        ],
      ),
    );
  }
}

/// The categorical color for series [i], from the theme (D-71).
Color _seriesColor(BuildContext context, int i) =>
    context.theme.colors.chartSeries.colorAt(i);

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
  late DateTime _month = ref.read(reportsClockProvider)();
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

  String _periodLabel(AppLocalizations l10n) {
    if (_customRange == null) return monthYearLabel(l10n, _month);
    return '${BrDate.formatDate(_range.start)} – ${BrDate.formatDate(_range.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final async = ref.watch(categoryTotalsProvider(_range));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PeriodBar(
            label: _periodLabel(l10n),
            onPrev: _customRange == null ? () => _shiftMonth(-1) : null,
            onNext: _customRange == null ? () => _shiftMonth(1) : null,
            onPick: _pickRange,
          ),
          const SizedBox(height: 16),
          async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _emptyMessage(context, l10n.reportsEmpty),
            data: (totals) => totals.isEmpty
                ? const _EmptyPeriod()
                : _TotalsCard(totals: totals),
          ),
        ],
      ),
    );
  }
}

/// The "Total do período" card: the period total and one horizontal bar per
/// category (highest first), with the name and amount written above each bar.
/// The longest bar fills 100%; the others are proportional. A single color.
class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.totals});

  final List<CategoryTotal> totals;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.theme.colors;
    final total = totals.fold<int>(0, (s, t) => s + t.totalCents);
    final maxCents = totals.first.totalCents; // sorted highest first

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.reportsPeriodTotal,
            style: TextStyle(fontSize: 14, color: colors.mutedForeground),
          ),
          const SizedBox(height: 4),
          Text(
            Money.formatBrl(total),
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: colors.foreground,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 16),
          for (final t in totals)
            _CategoryBar(
              name: t.categoryName,
              cents: t.totalCents,
              fraction: maxCents == 0 ? 0 : t.totalCents / maxCents,
            ),
        ],
      ),
    );
  }
}

/// One category row: the name and amount on top, a proportional horizontal bar
/// below.
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.name,
    required this.cents,
    required this.fraction,
  });

  final String name;
  final int cents;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(name, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Text(
                Money.formatBrl(cents),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 8,
              color: colors.muted,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: fraction.clamp(0.0, 1.0),
                child: ColoredBox(color: colors.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty-period state (view 1): the monkey in a yellow circle, the "no spending"
/// message and a "Novo gasto" button.
class _EmptyPeriod extends StatelessWidget {
  const _EmptyPeriod();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.theme.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Container(
            width: 152,
            height: 152,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.brand.monkeyCircle,
              shape: BoxShape.circle,
            ),
            child: const Image(
              image: AssetImage('assets/images/monita.png'),
              width: 116,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.reportsEmpty,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.mutedForeground),
          ),
          const SizedBox(height: 16),
          FButton(
            mainAxisSize: MainAxisSize.min,
            prefix: const Icon(FLucideIcons.pencil, size: 20),
            onPress: () => context.push('/novo-gasto'),
            child: Text(l10n.newExpenseButton),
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
      for (var i = 0; i < ordered.length; i++)
        ordered[i]: _seriesColor(context, i),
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
  late DateTime _month = ref.read(reportsClockProvider)();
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
            label: monthYearLabel(l10n, _month),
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

/// Period selector: previous-month arrow, the written month ("dezembro de
/// 2026"), next-month arrow and, when [onPick] is given, a calendar button that
/// opens the free date-range picker. The icon-only buttons carry accessibility
/// labels.
class _PeriodBar extends StatelessWidget {
  const _PeriodBar({
    required this.label,
    this.onPrev,
    this.onNext,
    this.onPick,
  });

  final String label;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        FButton.icon(
          variant: FButtonVariant.ghost,
          onPress: onPrev,
          semanticsLabel: l10n.reportsPreviousPeriod,
          child: const Icon(FLucideIcons.chevronLeft),
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        FButton.icon(
          variant: FButtonVariant.ghost,
          onPress: onNext,
          semanticsLabel: l10n.reportsNextPeriod,
          child: const Icon(FLucideIcons.chevronRight),
        ),
        if (onPick != null)
          FButton.icon(
            variant: FButtonVariant.ghost,
            onPress: onPick,
            semanticsLabel: l10n.reportsPickRange,
            child: const Icon(FLucideIcons.calendar),
          ),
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
