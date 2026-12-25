import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/app_lock/domain/authenticator.dart';
import 'package:monatiza/modules/app_lock/presentation/app_lock_controller.dart';
import 'package:monatiza/modules/app_lock/presentation/lock_screen.dart';

/// Wraps the app: shows the [LockScreen] over [child] while locked, and keeps
/// [child] mounted so navigation state is preserved behind the lock.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Starts locked: authenticate as soon as the first frame is ready.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryAuthenticate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    final controller = ref.read(appLockControllerProvider.notifier);
    switch (lifecycle) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        controller.markBackgrounded();
      case AppLifecycleState.resumed:
        _tryAuthenticate();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        // Transient states: do not lock.
        break;
    }
  }

  void _tryAuthenticate() {
    if (!mounted) return;
    if (ref.read(appLockControllerProvider) != AppLockStatus.locked) return;
    final l10n = AppLocalizations.of(context)!;
    final messages = PromptMessages(
      reason: l10n.lockReason,
      title: l10n.lockBiometricTitle,
      hint: l10n.lockBiometricHint,
      cancel: l10n.lockCancel,
    );
    ref.read(appLockControllerProvider.notifier).authenticate(messages);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(appLockControllerProvider);

    return Stack(
      children: [
        widget.child,
        if (status != AppLockStatus.unlocked)
          Positioned.fill(
            child: LockScreen(
              unsupported: status == AppLockStatus.unsupported,
              onUnlock: status == AppLockStatus.locked ? _tryAuthenticate : null,
            ),
          ),
      ],
    );
  }
}
