/// Simultaneous-sync tie-break (T-26).
///
/// If both phones start syncing toward each other at the same time, a single
/// bidirectional round-trip already carries the data both ways, so running both
/// is redundant. On an *automatic* run, when the peer is already exchanging with
/// us as a client (our server has an open session for it), the phone with the
/// larger device id yields, so only one exchange runs.
///
/// A manual run or the diagnosis ([auto] false) never yields: the user asked for
/// it. There is no mutual blocking either way — the exchange is a plain HTTP
/// request/response with no cross-held locks, and the merge is idempotent and
/// applied in one transaction — so even a yield that does not happen leaves the
/// two phones convergent.
bool shouldYieldToPeer({
  required bool auto,
  required String ownDeviceId,
  required String peerDeviceId,
  required bool peerAlreadyExchanging,
}) =>
    auto &&
    peerAlreadyExchanging &&
    ownDeviceId.compareTo(peerDeviceId) > 0;
