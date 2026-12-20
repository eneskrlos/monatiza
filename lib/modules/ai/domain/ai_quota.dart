/// Free-tier daily request limit for `gemini-3.5-flash-lite` (RF-05, D-59).
///
/// Single source of truth: Google changes these limits often, so the number
/// lives here and nowhere else. The quota is per project and resets at midnight
/// Pacific time; only the request-per-day (RPD) limit drives the indicator.
const int kAiFreeTierDailyRequests = 500;

/// Warning threshold: at 80% of the daily quota the indicator turns to a
/// warning state (RF-05.3).
const double kAiQuotaWarningFraction = 0.8;

/// Today's AI quota usage against the limit (RF-05.1).
class AiQuota {
  const AiQuota({required this.used, this.limit = kAiFreeTierDailyRequests});

  /// Requests made today (Pacific day), summed from `ai_usage`.
  final int used;

  /// Daily limit (configurable, [kAiFreeTierDailyRequests]).
  final int limit;

  int get remaining => (limit - used).clamp(0, limit);

  double get fraction => limit <= 0 ? 1 : used / limit;

  bool get exhausted => used >= limit;

  bool get warning => !exhausted && fraction >= kAiQuotaWarningFraction;
}

/// Why the app is (not) using the AI (RF-05.3/05.4/05.5).
enum AiMode {
  /// AI is available and under quota.
  enabled,

  /// The user turned the AI off manually (RF-05.5).
  manualOff,

  /// The daily quota is used up (RF-05.3 100% / a 429 from Gemini).
  quotaExhausted,

  /// No network connection (RF-05.4).
  offline,
}

/// Whether the app should use the AI right now, with the quota snapshot behind
/// the decision.
class AiAvailability {
  const AiAvailability({required this.mode, required this.quota});

  final AiMode mode;
  final AiQuota quota;

  bool get isEnabled => mode == AiMode.enabled;
}
