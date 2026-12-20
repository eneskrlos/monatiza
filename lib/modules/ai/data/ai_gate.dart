import 'dart:io';

import 'package:monatiza/modules/ai/data/ai_usage_counter.dart';
import 'package:monatiza/modules/ai/domain/ai_manual_switch.dart';
import 'package:monatiza/modules/ai/domain/ai_quota.dart';

/// Decides whether the app uses the AI right now (RF-05.3/05.4/05.5). Combines
/// the manual switch, the daily quota and a network probe, and always reports
/// the quota snapshot for the indicator.
///
/// Order: manual off → quota exhausted → offline → enabled. A 429 arriving
/// mid-call is handled by the caller (it falls back and the ticket is not lost,
/// D-60); this gate is the proactive check before a call.
class AiGate {
  AiGate({
    required AiUsageCounter counter,
    required AiManualSwitch manualSwitch,
    Future<bool> Function()? hasNetwork,
    int limit = kAiFreeTierDailyRequests,
  })  : _usageCounter = counter,
        _aiSwitch = manualSwitch,
        _hasNetwork = hasNetwork ?? _defaultHasNetwork,
        _dailyLimit = limit;

  final AiUsageCounter _usageCounter;
  final AiManualSwitch _aiSwitch;
  final Future<bool> Function() _hasNetwork;
  final int _dailyLimit;

  Future<AiAvailability> evaluate({DateTime? at}) async {
    final quota = await _usageCounter.quotaToday(at: at, limit: _dailyLimit);

    if (await _aiSwitch.isNoAiForced()) {
      return AiAvailability(mode: AiMode.manualOff, quota: quota);
    }
    if (quota.exhausted) {
      return AiAvailability(mode: AiMode.quotaExhausted, quota: quota);
    }
    if (!await _hasNetwork()) {
      return AiAvailability(mode: AiMode.offline, quota: quota);
    }
    return AiAvailability(mode: AiMode.enabled, quota: quota);
  }

  /// Lightweight connectivity probe (no extra dependency): a short DNS lookup.
  static Future<bool> _defaultHasNetwork() async {
    try {
      final result = await InternetAddress.lookup('generativelanguage.googleapis.com')
          .timeout(const Duration(seconds: 3));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } on Object {
      return false;
    }
  }
}
