import 'dart:async';
import 'dart:developer' as developer;

import 'package:drift/drift.dart';

import '../../../core/db/app_database.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/generated/models/sync_carriage.dart';
import '../../../core/settings/app_settings.dart';
import '../domain/search_normalize.dart';
import 'channel_sync_api.dart';

/// What one [ChannelSync.run] did.
enum ChannelSyncOutcome {
  /// Within 10 minutes of the last run: nothing was sent.
  skipped,

  /// The server had nothing new (an empty page or a `304`).
  upToDate,

  /// Rows were written.
  updated,

  /// The run stopped; the table and its cursor are as the last applied page left them.
  failed,
}

/// Keeps the drift channel table current from `/v1/channels/sync` (FR-063, research R11).
///
/// * With no cursor (a first launch, or after a reset) it fetches every page and swaps the
///   whole table in one transaction, so a reader never sees it half filled.
/// * With a cursor it applies each page in one transaction — upserts, then deletes, then the
///   cursor — so an interrupted page is simply fetched again.
/// * `sync_reset` drops the cursor and starts over, at most once per launch.
///
/// It runs at most once per [minInterval], never twice at once, and never throws: a failure
/// leaves the table as it was, and S5.2 and S6 keep showing it with its age.
class ChannelSync {
  ChannelSync({
    required AppDatabase database,
    required this._api,
    DateTime Function()? clock,
    this.minInterval = const Duration(minutes: 10),
  })  : _db = database,
        _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final ChannelSyncApi _api;
  final DateTime Function() _clock;
  final Duration minInterval;

  /// A full sync is at most this many pages (about 2 today, at 500 rows a page): a server
  /// that keeps saying `more` cannot hold the app in a loop.
  static const int maxPages = 50;

  Future<ChannelSyncOutcome>? _running;
  DateTime? _lastStarted;
  bool _resetThisLaunch = false;

  /// One sync, unless one ran less than [minInterval] ago; a call while one runs joins it.
  ///
  /// [force] is a pull to refresh on S5.2: the person asked, so the interval does not hold
  /// it back. It still joins a run that is going.
  Future<ChannelSyncOutcome> run({bool force = false}) {
    final running = _running;
    if (running != null) return running;
    final now = _clock();
    final last = _lastStarted;
    if (!force && last != null && now.difference(last) < minInterval) {
      return Future.value(ChannelSyncOutcome.skipped);
    }
    _lastStarted = now;
    final run = _guarded();
    _running = run;
    return run.whenComplete(() => _running = null);
  }

  Future<ChannelSyncOutcome> _guarded() async {
    try {
      final cursor = await _db.readSetting(SettingsKeys.channelsSyncCursor);
      if (cursor == null) return await _full();
      try {
        return await _delta(cursor);
      } on ApiFailure catch (failure) {
        if (failure.code != _resetCode || _resetThisLaunch) rethrow;
        _resetThisLaunch = true;
        // The cursor is dead: drop it now, so a full sync that fails half way is retried as a
        // full sync, not answered with another reset. The rows stay until the full answer
        // replaces them in one transaction.
        await _db.clearCarriageCursor();
        return await _full();
      }
    } on ApiFailure catch (failure) {
      _log('the channel sync stopped: $failure');
      return ChannelSyncOutcome.failed;
    } catch (error, stackTrace) {
      _log('the channel sync failed', error, stackTrace);
      return ChannelSyncOutcome.failed;
    }
  }

  /// Every page from no cursor, then one swap of the whole table.
  Future<ChannelSyncOutcome> _full() async {
    final rows = <int, SyncCarriage>{};
    String? cursor;
    CarriageSyncPage page;
    var pages = 0;
    do {
      if (++pages > maxPages) throw StateError('the sync never finished');
      final fetched = await _api.fetch(cursor: cursor);
      if (fetched == null) throw StateError('a 304 to a sync with no cursor');
      page = fetched;
      for (final carriage in page.upserts) {
        rows[carriage.id] = carriage;
      }
      page.deletedIds.forEach(rows.remove);
      cursor = page.nextCursor;
    } while (page.more);

    final now = _clock().toUtc();
    await _db.replaceAllCarriages(
      [for (final carriage in rows.values) carriageRow(carriage, syncedAt: now)],
      cursor: page.nextCursor,
      // A first sync's cursor is a fresh floor, never the one sent, so no ETag fits it yet.
      etag: null,
      syncedAt: now,
    );
    return ChannelSyncOutcome.updated;
  }

  /// The pages after [cursor], each applied as it arrives.
  Future<ChannelSyncOutcome> _delta(String cursor) async {
    var sent = cursor;
    var etag = await _db.readSetting(SettingsKeys.channelsSyncEtag);
    var changed = false;
    for (var pages = 1;; pages++) {
      if (pages > maxPages) throw StateError('the sync never finished');
      final page = await _api.fetch(cursor: sent, etag: etag);
      final now = _clock().toUtc();
      if (page == null) {
        await _db.touchCarriages(now);
        return changed ? ChannelSyncOutcome.updated : ChannelSyncOutcome.upToDate;
      }
      changed = changed || page.upserts.isNotEmpty || page.deletedIds.isNotEmpty;
      await _db.applyCarriagePage(
        upserts: [for (final carriage in page.upserts) carriageRow(carriage, syncedAt: now)],
        deletedIds: page.deletedIds,
        cursor: page.nextCursor,
        // The ETag answers this cursor only: an up-to-date cursor comes back unchanged, and
        // only then can the next call send it back for a `304` (research R1).
        etag: page.nextCursor == sent ? page.etag : null,
        syncedAt: page.more ? null : now,
      );
      if (!page.more) {
        return changed ? ChannelSyncOutcome.updated : ChannelSyncOutcome.upToDate;
      }
      sent = page.nextCursor;
      etag = null;
    }
  }

  static const String _resetCode = 'sync_reset';

  static void _log(String message, [Object? error, StackTrace? stackTrace]) =>
      developer.log(message, name: 'madar.channel_sync', error: error, stackTrace: stackTrace);
}

/// The drift row of one synced carriage. [StoredCarriage.nameNorm] is written here, with
/// the same folding S5's search and S6's offline fallback use.
CarriagesCompanion carriageRow(SyncCarriage carriage, {required DateTime syncedAt}) =>
    CarriagesCompanion.insert(
      id: Value(carriage.id),
      satelliteId: carriage.satelliteId,
      name: carriage.name,
      displayName: Value(carriage.displayName),
      nameNorm: normalizeSearch(carriage.name),
      logo: Value(carriage.logo),
      category: Value(carriage.category?.json),
      frequencyMhz: Value(carriage.frequency?.mhz),
      polarization: Value(carriage.frequency?.pol.json),
      symbolRate: Value(carriage.frequency?.sr),
      frequencyNote: Value(carriage.frequencyNote),
      access: Value(carriage.access?.json),
      provider: Value(carriage.provider),
      package: Value(carriage.package),
      beam: Value(carriage.beam?.json),
      country: Value(carriage.country),
      frequencyChangedAt: Value(carriage.frequencyChangedAt?.toUtc()),
      syncedAt: syncedAt.toUtc(),
    );
