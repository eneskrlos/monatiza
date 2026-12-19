// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Monatiza';

  @override
  String get lockUnlockButton => 'Desbloquear';

  @override
  String get lockReason => 'Desbloqueie o Monatiza para continuar';

  @override
  String get lockError => 'Não foi possível desbloquear. Tente novamente.';

  @override
  String get lockNoScreenLock =>
      'Configure um bloqueio de tela no dispositivo para usar o Monatiza';
}
