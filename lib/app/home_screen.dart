import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/l10n/month_label.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/core/ui/brand_colors.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show AiAvailability, AiMode, aiAvailabilityProvider;
import 'package:monatiza/modules/reports/reports.dart'
    show CategoryTotal, DateRange, categoryTotalsProvider;

/// Supplies "now" so the home screen can be tested across a month boundary.
/// Overridden in tests; in production it reads the device clock.
final homeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Home view (T-20, doc/diseno/rediseno.md §5): the monkey header, the
/// current-month spending total, the receipt/expense actions and the AI quota.
///
/// The displayed month comes from [homeClockProvider]; it is recomputed when the
/// app returns to the foreground, so a session left open across midnight (into a
/// new month) shows the new month and its total.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _month = ref.read(homeClockProvider)();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final now = ref.read(homeClockProvider)();
      if (now.year != _month.year || now.month != _month.month) {
        setState(() => _month = now);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.theme.colors;
    final range = DateRange.month(_month);
    final totalsAsync = ref.watch(categoryTotalsProvider(range));
    final totalCents = totalsAsync.maybeWhen(
      data: (totals) =>
          totals.fold<int>(0, (sum, CategoryTotal t) => sum + t.totalCents),
      orElse: () => 0,
    );
    final availability = ref.watch(aiAvailabilityProvider);

    return FScaffold(
      childPad: false,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(colors: colors, label: l10n.appTitle),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.homeSpentInMonth(monthName(l10n, _month)),
                    style: TextStyle(
                      fontSize: 14,
                      color: colors.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Money.formatBrl(totalCents),
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: colors.foreground,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _PrimaryAction(
                    icon: FLucideIcons.qrCode,
                    label: l10n.scanReceiptButton,
                    onPress: () => context.push('/escanear-ticket'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _SquareAction(
                          icon: FLucideIcons.camera,
                          label: l10n.photoReceiptButton,
                          onPress: () => context.push('/foto-ticket'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _SquareAction(
                          icon: FLucideIcons.pencil,
                          label: l10n.newExpenseButton,
                          onPress: () => context.push('/novo-gasto'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  availability.maybeWhen(
                    data: (a) => _QuotaPanel(availability: a),
                    orElse: () => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The yellow header with the monkey, centered, in place of the word "Monatiza".
/// Light: the monkey (224 wide) over the yellow header. Dark: a smaller monkey
/// (168) inside a yellow circle (216) over the dark header.
class _Header extends StatelessWidget {
  const _Header({required this.colors, required this.label});

  final FColors colors;
  final String label;

  @override
  Widget build(BuildContext context) {
    final dark = colors.brightness == Brightness.dark;
    const image = AssetImage('assets/images/monita.png');

    final Widget monkey = dark
        ? Container(
            width: 216,
            height: 216,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.brand.monkeyCircle,
              shape: BoxShape.circle,
            ),
            child: const Image(image: image, width: 168),
          )
        : const Image(image: image, width: 224);

    return ColoredBox(
      color: colors.brand.headerBackground,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Center(
            child: Semantics(
              label: label,
              image: true,
              child: monkey,
            ),
          ),
        ),
      ),
    );
  }
}

/// The tall primary action ("Ler ticket (QR)"): icon, label and a trailing
/// chevron, 80 high.
class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction({
    required this.icon,
    required this.label,
    required this.onPress,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 80,
      width: double.infinity,
      child: FButton(
        onPress: onPress,
        prefix: Icon(icon, size: 24),
        suffix: const Icon(FLucideIcons.chevronRight, size: 20),
        // Flexible fills the bounded button row, so the label ellipsizes instead
        // of overflowing at large text scales, and the chevron stays at the end.
        child: Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 16),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

/// One of the two equal secondary actions (foto / novo gasto), 112 high, with
/// the icon above the label.
class _SquareAction extends StatelessWidget {
  const _SquareAction({
    required this.icon,
    required this.label,
    required this.onPress,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 112,
      child: FButton(
        variant: FButtonVariant.secondary,
        onPress: onPress,
        // Expanded gives the column the button's width, so the label wraps
        // (up to two lines) instead of overflowing at large text scales.
        child: Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// AI daily-quota indicator (RF-05): label, bar and the status text. Colors come
/// from the theme's [AiStatusColors]; thresholds and messages are unchanged.
class _QuotaPanel extends StatelessWidget {
  const _QuotaPanel({required this.availability});

  final AiAvailability availability;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.theme.colors;
    final status = colors.aiStatus;
    final quota = availability.quota;
    final statusColor = quota.exhausted
        ? status.exhausted
        : quota.warning
            ? status.warning
            : status.ok;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(FLucideIcons.sparkles, size: 16, color: colors.mutedForeground),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.aiQuotaLabel(quota.used, quota.limit),
                style: TextStyle(fontSize: 14, color: colors.mutedForeground),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: quota.fraction.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: colors.muted,
            valueColor: AlwaysStoppedAnimation<Color>(statusColor),
          ),
        ),
        if (_statusText(l10n, availability.mode) case final text?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              text,
              style: TextStyle(color: statusColor, fontSize: 12),
            ),
          ),
      ],
    );
  }

  String? _statusText(AppLocalizations l10n, AiMode mode) => switch (mode) {
        AiMode.manualOff => l10n.aiStatusManual,
        AiMode.quotaExhausted => l10n.aiStatusExhausted,
        AiMode.offline => l10n.aiStatusOffline,
        AiMode.enabled => null,
      };
}
