import 'package:drift/drift.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/sync/data/sync_merge.dart';
import 'package:monatiza/modules/sync/data/sync_payload.dart';
import 'package:monatiza/modules/sync/domain/lost_category_warning.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

/// One phone's side of the incremental exchange (RF-10.4). Reads the rows to send
/// from the local database, merges the rows received via [SyncMerge], and keeps
/// the per-peer watermarks (`sync_peer.last_hlc_sent` / `last_hlc_received`) in
/// step. Used by both the server and the client ends of the channel.
class SyncExchange {
  SyncExchange({
    required AppDatabase db,
    required HlcClock clock,
    required SyncPeerStore peers,
    required String deviceId,
    SyncMerge? merge,
  })  : _database = db,
        _peerStore = peers,
        _merge = merge ??
            SyncMerge(db: db, clock: clock, deviceId: deviceId);

  final AppDatabase _database;
  final SyncPeerStore _peerStore;
  final SyncMerge _merge;

  /// The pull watermark to ask [peerId] with: our greatest received HLC.
  Future<String?> lastReceivedFrom(String peerId) =>
      _peerStore.lastHlcReceived(peerId);

  /// Rows to push to [peerId]: those with `updated_at` greater than what the peer
  /// has already received from us (`last_hlc_sent`). Rows the peer itself last
  /// wrote (`updated_by == peerId`) are skipped — the peer already has them, so
  /// echoing them back would make the exchange non-incremental (two phones, so
  /// a row we hold with the peer's id originated there).
  Future<SyncPayload> pushRows(String peerId) async {
    final since = await _peerStore.lastHlcSent(peerId);
    return _collect(since, excludeDeviceId: peerId);
  }

  /// Rows to serve a pull from [peerId]: those newer than the requester's
  /// [since], skipping the ones the requester itself last wrote (no echo).
  Future<SyncPayload> pullSince(String? since, String peerId) =>
      _collect(since, excludeDeviceId: peerId);

  /// Merges [incoming] from [peerId] in a single transaction and advances the
  /// receive watermark. Throws if the transaction fails (nothing is committed).
  /// Returns any hand-picked categories a receipt merge could not keep (T-28,
  /// D7), to show the user.
  Future<List<LostCategoryWarning>> ingest(
    String peerId,
    SyncPayload incoming,
  ) async {
    final outcome = await _merge.apply(incoming);
    final maxSeen = outcome.watermark;
    if (maxSeen != null) await _peerStore.advanceReceived(peerId, maxSeen);
    return outcome.lostCategories;
  }

  /// Records that [sent] was delivered to [peerId], advancing the send watermark
  /// so those rows are not pushed again.
  Future<void> markSent(String peerId, SyncPayload sent) async {
    final max = sent.maxUpdatedAt();
    if (max != null) await _peerStore.advanceSent(peerId, max);
  }

  Future<SyncPayload> _collect(
    String? since, {
    required String excludeDeviceId,
  }) async {
    final out = <String, List<Map<String, Object?>>>{};
    for (final table in kSyncedTables) {
      final where = StringBuffer('updated_by != ?');
      final variables = <Variable<Object>>[Variable<String>(excludeDeviceId)];
      if (since != null) {
        where.write(' AND updated_at > ?');
        variables.add(Variable<String>(since));
      }
      final rows = await _database
          .customSelect('SELECT * FROM $table WHERE $where',
              variables: variables)
          .get();
      out[table] = [for (final r in rows) Map<String, Object?>.from(r.data)];
    }
    return SyncPayload(out);
  }
}
