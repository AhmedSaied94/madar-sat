import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../format/local_day.dart';
import '../format/retention.dart';
import '../format/time.dart';
import '../network/generated/models/broadcast.dart';
import '../network/generated/models/commentator_ref.dart';
import '../network/generated/models/competition_ref.dart';
import '../network/generated/models/match_summary.dart';
import '../network/generated/models/period.dart';
import '../network/generated/models/score.dart';
import '../network/generated/models/sport.dart';
import '../network/generated/models/status.dart';
import '../network/generated/models/team_ref.dart';
import 'release_assets.dart';

part 'app_database.g.dart';

/// One row per match summary. Scalar fields are columns; the nested parts are JSON
/// columns, so a refreshed contract adds fields without a migration here.
@DataClassName('StoredMatch')
class Matches extends Table {
  IntColumn get id => integer()();
  TextColumn get sport => text()();
  DateTimeColumn get kickoffAt => dateTime().nullable()();
  BoolColumn get timeTbd => boolean()();

  /// A calendar date, not an instant: `format: date` in the contract, so it is stored as
  /// `yyyy-MM-dd` text and read back as the same local `DateTime` the generated
  /// `fromJson` builds (FR-047).
  TextColumn get matchDate => text()();
  TextColumn get status => text()();
  BoolColumn get estimated => boolean()();
  TextColumn get period => text().nullable()();
  TextColumn get minute => text().nullable()();
  TextColumn get scoreJson => text().nullable()();
  TextColumn get statusLabel => text().nullable()();
  TextColumn get competitionJson => text()();
  TextColumn get homeJson => text()();
  TextColumn get awayJson => text()();
  TextColumn get broadcastJson => text()();
  TextColumn get commentatorJson => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// When each local day of matches was last revalidated, and the ETag that revalidation
/// stored (research R25). The rows themselves live in [Matches]; a day's rows are the ones
/// whose kickoff falls in its UTC window.
@DataClassName('StoredWindow')
class MatchWindows extends Table {
  /// `yyyy-MM-dd`, the device's local day.
  TextColumn get day => text()();
  TextColumn get etag => text().nullable()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {day};
}

/// Whole JSON documents with their ETag: match detail, `/v1/satellites`, a satellite's
/// channels, and S4's day filtered by satellite (R25). `body` is the envelope's `data` as
/// JSON text.
@DataClassName('StoredDocument')
class CachedDocuments extends Table {
  TextColumn get key => text()();
  TextColumn get etag => text().nullable()();
  TextColumn get body => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// The device's own settings: onboarding progress, theme, time zone, clock format, font
/// scale and my satellites (D3, research R27). Values are text; the typed accessors and the
/// enums live in `core/settings/app_settings.dart`, so a new setting needs no migration.
@DataClassName('StoredSetting')
class AppSettingsTable extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// The device's follow set: the source of truth (P1), mirrored to the server by
/// `FollowsRepository`. [kind] is one of `team`, `competition`, `channel`, `commentator`
/// and `match`; [targetId] is the server id.
@DataClassName('StoredFollow')
class Follows extends Table {
  TextColumn get kind => text()();
  IntColumn get targetId => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {kind, targetId};
}

/// What still needs sending, and what happened to the last attempt: `follows` and `device`
/// (research R27). Retried on launch, on resume and on reconnect.
@DataClassName('StoredSyncState')
class SyncState extends Table {
  TextColumn get key => text()();
  BoolColumn get dirty => boolean()();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get attemptedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// The `match_windows` keys (research R25, data-model "Drift"): the local day, then
/// `|sport=<s>` for a sport other than football (D7), then `|<ids>` for the satellite
/// ranking the day was fetched with (M-R1-5). Football's keys are what they were before D7.
abstract final class MatchWindowKeys {
  static String of(DateTime day, {Sport sport = Sport.football, String ranking = ''}) {
    final sportPart = sport == Sport.football || sport.json == null ? '' : '|sport=${sport.json}';
    final rankingPart = ranking.isEmpty ? '' : '|$ranking';
    return '${LocalDays.key(day)}$sportPart$rankingPart';
  }
}

/// Every carriage on a satellite (satellite and terrestrial rows), filled by
/// `/v1/channels/sync` (D7, data-model "Drift", research R11): what S5.2 lists and what S6
/// falls back to offline.
///
/// One row per `SyncCarriage`, with the satellite given by its id: names come from the
/// cached `/v1/satellites`. [nameNorm] is the app's `normalizeSearch` of the name, written
/// with the row, so S6 finds a channel's other carriages offline without a scan.
@DataClassName('StoredCarriage')
@TableIndex(name: 'carriages_satellite_idx', columns: {#satelliteId})
class Carriages extends Table {
  IntColumn get id => integer()();
  IntColumn get satelliteId => integer()();
  TextColumn get name => text()();
  TextColumn get displayName => text().nullable()();
  TextColumn get nameNorm => text()();
  TextColumn get logo => text().nullable()();
  TextColumn get category => text().nullable()();
  IntColumn get frequencyMhz => integer().nullable()();
  TextColumn get polarization => text().nullable()();
  IntColumn get symbolRate => integer().nullable()();
  TextColumn get frequencyNote => text().nullable()();
  /// Nullable as `SyncCarriage.access` is in the contract: an unknown access stays unknown.
  TextColumn get access => text().nullable()();
  TextColumn get provider => text().nullable()();
  TextColumn get package => text().nullable()();
  TextColumn get beam => text().nullable()();
  TextColumn get country => text().nullable()();
  DateTimeColumn get frequencyChangedAt => dateTime().nullable()();
  DateTimeColumn get syncedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The `app_settings` keys the channel sync keeps beside the table (data-model "Drift").
/// They mirror `SettingsKeys` in `core/settings/app_settings.dart`, which the database
/// cannot import.
abstract final class _CarriageSyncKeys {
  static const String cursor = 'channels.sync_cursor';
  static const String etag = 'channels.sync_etag';
  static const String syncedAt = 'channels.synced_at';
}

/// A satellite's carriages as the table holds them, and when the table was last confirmed
/// current (UTC, null before the first full sync).
class CarriageList {
  const CarriageList({required this.rows, required this.syncedAt});

  final List<StoredCarriage> rows;
  final DateTime? syncedAt;
}

/// One `sync_state` row. [attemptedAt] is UTC.
class SyncRecord {
  const SyncRecord({required this.dirty, this.lastError, this.attemptedAt});

  final bool dirty;
  final String? lastError;
  final DateTime? attemptedAt;
}

/// A day's revalidation record. [fetchedAt] is UTC.
class CachedWindow {
  const CachedWindow({required this.day, required this.etag, required this.fetchedAt});

  final String day;
  final String? etag;
  final DateTime fetchedAt;
}

/// One cached document. [fetchedAt] is UTC.
class CachedDocument {
  const CachedDocument({
    required this.key,
    required this.etag,
    required this.body,
    required this.fetchedAt,
  });

  final String key;
  final String? etag;
  final String body;
  final DateTime fetchedAt;
}

/// The app's drift database (P6). Native and web both go through `drift_flutter`.
///
/// Schema 2 (D2) adds [MatchWindows] and [CachedDocuments]; schema 3 (D3) adds
/// [AppSettingsTable], [Follows] and [SyncState] (research R27); schema 4 (D7) adds
/// [Carriages]. [now] and [offsetAt] are the
/// device clock and zone, injectable so day windows and pruning are testable without the
/// host zone; [offsetAt] has the shape `MadarTime.dayWindow` takes. D3 passes the user's
/// chosen zone here, so every local day and every wall clock follows it.
@DriftDatabase(
  tables: [
    Matches,
    MatchWindows,
    CachedDocuments,
    AppSettingsTable,
    Follows,
    SyncState,
    Carriages,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(
    super.e, {
    DateTime Function()? now,
    this._offsetAt,
  }) : now = now ?? DateTime.now;

  /// Opens the app's database. The web needs both assets shipped in `web/` (no CDN): the
  /// SQLite WebAssembly module and drift's worker (see `app/CLAUDE.md`). In a staged
  /// release the module lives in `<mirror>/r/<hash>/` and the page says where
  /// ([madarRelease]); the worker is the same-origin shim the stage script writes.
  AppDatabase.open({Duration Function(DateTime local)? offsetAt})
      : this(
          driftDatabase(
            name: 'madar',
            web: DriftWebOptions(
              sqlite3Wasm: sqlite3WasmUri(
                base: madarRelease()?.base,
                hash: madarRelease()?.hash,
              ),
              driftWorker: Uri.parse('drift_worker.js'),
            ),
          ),
          offsetAt: offsetAt,
        );

  /// The device's local wall clock.
  final DateTime Function() now;
  final Duration Function(DateTime local)? _offsetAt;

  /// How many changes each `sync_state` key has had in this process ([syncRevision]).
  final Map<String, int> _syncRevisions = {};
  final StreamController<String> _syncChanges = StreamController<String>.broadcast();

  @override
  Future<void> close() async {
    await _syncChanges.close();
    await super.close();
  }

  /// A document nobody has revalidated for this long is dropped on start, so match-detail
  /// copies of long-gone matches do not pile up.
  static const Duration documentRetention = Retention.documents;

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (migrator) => migrator.createAll(),
        onUpgrade: (migrator, from, to) async {
          if (from < 2) {
            await migrator.createTable(matchWindows);
            await migrator.createTable(cachedDocuments);
          }
          if (from < 3) {
            await migrator.createTable(appSettingsTable);
            await migrator.createTable(follows);
            await migrator.createTable(syncState);
          }
          if (from < 4) {
            await migrator.createTable(carriages);
            await migrator.createIndex(carriagesSatelliteIdx);
          }
        },
        beforeOpen: (details) => pruneOutsideWindow(),
      );

  /// The UTC bounds of the local [day].
  DayWindow dayWindow(DateTime day) => MadarTime.dayWindow(day, offsetAt: zoneAt);

  /// The zone offset in force: the user's choice (D3) or the device's own.
  Duration zoneAt(DateTime local) => _offsetAt?.call(local) ?? local.timeZoneOffset;

  /// The wall clock of the zone the app is set to, built from the device's instant.
  DateTime get wallClockNow => now().toUtc().add(zoneAt(now()));

  DateTime get today {
    final wall = wallClockNow;
    return DateTime(wall.year, wall.month, wall.day);
  }

  /// Every cached match, in no particular order.
  Future<List<MatchSummary>> readAll() async {
    final rows = await select(matches).get();
    return rows.map(_fromRow).toList(growable: false);
  }

  /// The cached rows of the local [day]: kickoffs inside its UTC window, plus matches with
  /// no kickoff whose date is that day. Only [sport]'s rows: S2 lists one sport at a time
  /// (D7, S13), and football is what it shows unless another sport is chosen.
  Future<List<MatchSummary>> readDay(DateTime day, {Sport sport = Sport.football}) async {
    final window = dayWindow(day);
    final key = LocalDays.key(day);
    final query = select(matches)
      ..where((t) => _inDay(t, window, key) & t.sport.equals(_sportName(sport)))
      ..orderBy([(t) => OrderingTerm.asc(t.kickoffAt), (t) => OrderingTerm.asc(t.id)]);
    return (await query.get()).map(_fromRow).toList(growable: false);
  }

  /// Replaces the local [day]'s rows of [sport] and their ETag in one transaction (R25).
  ///
  /// Only that day's rows of that sport are removed; rows of other days, and the day's
  /// other sports (D7, S13), stay. A match that moved to another day is simply overwritten
  /// by id when that day is fetched.
  Future<void> replaceDay(
    DateTime day,
    List<MatchSummary> rows, {
    required String? etag,
    required DateTime fetchedAt,
    String? windowKey,
    Sport sport = Sport.football,
  }) {
    final window = dayWindow(day);
    final key = LocalDays.key(day);
    final sportName = _sportName(sport);
    // Under [windowKey], which is the day alone or the day with the ranking it was fetched
    // for (M-R1-5), plus `|sport=<s>` for another sport. The rows belong to that answer, so
    // no other ETag may confirm them.
    final etagKey = windowKey ?? MatchWindowKeys.of(day, sport: sport);
    final sportPrefix = '$key|sport=';
    return transaction(() async {
      await (delete(matches)..where((t) => _inDay(t, window, key) & t.sport.equals(sportName)))
          .go();
      await batch((batch) {
        batch.insertAllOnConflictUpdate(matches, rows.map(_toRow).toList());
      });
      // This sport's windows of the day only: football's are the day and the day with a
      // ranking, another sport's carry `|sport=<s>`.
      await (delete(matchWindows)
            ..where(
              (t) => sport == Sport.football
                  ? t.day.equals(key) |
                      (t.day.like('$key|%') & t.day.like('$sportPrefix%').not())
                  : t.day.equals('$sportPrefix$sportName') |
                      t.day.like('$sportPrefix$sportName|%'),
            ))
          .go();
      await _writeWindow(etagKey, etag, fetchedAt);
    });
  }

  static String _sportName(Sport sport) => sport.json ?? Sport.football.json!;

  Future<CachedWindow?> windowFor(String day) async {
    final row = await (select(matchWindows)..where((t) => t.day.equals(day))).getSingleOrNull();
    return row == null ? null : _toWindow(row);
  }

  Stream<CachedWindow?> watchWindow(String day) => (select(matchWindows)
        ..where((t) => t.day.equals(day)))
      .watchSingleOrNull()
      .map((row) => row == null ? null : _toWindow(row));

  Future<void> putWindow({
    required String day,
    required String? etag,
    required DateTime fetchedAt,
  }) =>
      _writeWindow(day, etag, fetchedAt);

  /// A `304`: only the fetch time moves.
  Future<void> touchWindow(String day, DateTime fetchedAt) =>
      (update(matchWindows)..where((t) => t.day.equals(day)))
          .write(MatchWindowsCompanion(fetchedAt: Value(fetchedAt.toUtc())));

  Future<CachedDocument?> documentFor(String key) async {
    final row =
        await (select(cachedDocuments)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row == null ? null : _toDocument(row);
  }

  Stream<CachedDocument?> watchDocument(String key) => (select(cachedDocuments)
        ..where((t) => t.key.equals(key)))
      .watchSingleOrNull()
      .map((row) => row == null ? null : _toDocument(row));

  Future<void> putDocument({
    required String key,
    required String? etag,
    required String body,
    required DateTime fetchedAt,
  }) =>
      into(cachedDocuments).insertOnConflictUpdate(
        CachedDocumentsCompanion.insert(
          key: key,
          etag: Value(etag),
          body: body,
          fetchedAt: fetchedAt.toUtc(),
        ),
      );

  /// A `304`: only the fetch time moves.
  Future<void> touchDocument(String key, DateTime fetchedAt) =>
      (update(cachedDocuments)..where((t) => t.key.equals(key)))
          .write(CachedDocumentsCompanion(fetchedAt: Value(fetchedAt.toUtc())));

  /// Drops matches, windows and day-keyed documents outside yesterday … today + 6, and
  /// documents that have not been revalidated within [documentRetention].
  Future<void> pruneOutsideWindow() async {
    final first = LocalDays.add(today, -Retention.daysBack);
    final last = LocalDays.add(today, Retention.daysAhead);
    final from = dayWindow(first).from;
    final to = dayWindow(last).to;
    final firstKey = LocalDays.key(first);
    final lastKey = LocalDays.key(last);

    await transaction(() async {
      await (delete(matches)
            ..where(
              (t) =>
                  (t.kickoffAt.isNotNull() &
                      (t.kickoffAt.isSmallerThanValue(from) |
                          t.kickoffAt.isBiggerOrEqualValue(to))) |
                  (t.kickoffAt.isNull() &
                      (t.matchDate.isSmallerThanValue(firstKey) |
                          t.matchDate.isBiggerThanValue(lastKey))),
            ))
          .go();
      // A window's key is the day, or the day with the ranking it was fetched for
      // (`2026-11-01|3,7`): prune on the day part, so today's keyed window stays.
      final windows = await (select(matchWindows)).map((row) => row.day).get();
      for (final window in windows) {
        final day = window.split('|').first;
        if (day.compareTo(firstKey) < 0 || day.compareTo(lastKey) > 0) {
          await (delete(matchWindows)..where((t) => t.day.equals(window))).go();
        }
      }

      final dayKeyed = await (select(cachedDocuments)..where((t) => t.key.like('matches:%')))
          .map((row) => row.key)
          .get();
      for (final key in dayKeyed) {
        final day = key.split(':')[1];
        if (day.compareTo(firstKey) < 0 || day.compareTo(lastKey) > 0) {
          await (delete(cachedDocuments)..where((t) => t.key.equals(key))).go();
        }
      }
      final cutoff = now().toUtc().subtract(documentRetention);
      await (delete(cachedDocuments)..where((t) => t.fetchedAt.isSmallerThanValue(cutoff))).go();
    });
  }

  // D3: the device's own state (research R27). The follows and the settings are drift's;
  // the device token and install id are in `flutter_secure_storage`, never here.

  /// Every stored setting, as text.
  Future<Map<String, String>> readSettings() async {
    final rows = await select(appSettingsTable).get();
    return {for (final row in rows) row.key: row.value};
  }

  /// Every stored setting, re-emitted on each write.
  Stream<Map<String, String>> watchSettings() =>
      select(appSettingsTable).watch().map(
            (rows) => {for (final row in rows) row.key: row.value},
          );

  Future<String?> readSetting(String key) async {
    final row = await (select(appSettingsTable)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Stream<String?> watchSetting(String key) => (select(appSettingsTable)
        ..where((t) => t.key.equals(key)))
      .watchSingleOrNull()
      .map((row) => row?.value);

  /// Writes one setting; a null [value] removes it, so the bundled default applies again.
  Future<void> writeSetting(String key, String? value) => transaction(() async {
        if (value == null) {
          await (delete(appSettingsTable)..where((t) => t.key.equals(key))).go();
        } else {
          await into(appSettingsTable).insertOnConflictUpdate(
            AppSettingsTableCompanion.insert(
              key: key,
              value: value,
              updatedAt: now().toUtc(),
            ),
          );
        }
      });

  /// Several settings in one transaction: onboarding writes its step and its flag together.
  Future<void> writeSettings(Map<String, String?> values) => transaction(() async {
        for (final entry in values.entries) {
          await writeSettingNoTransaction(entry.key, entry.value);
        }
      });

  /// The body of [writeSetting] without opening a transaction of its own.
  Future<void> writeSettingNoTransaction(String key, String? value) async {
    if (value == null) {
      await (delete(appSettingsTable)..where((t) => t.key.equals(key))).go();
      return;
    }
    await into(appSettingsTable).insertOnConflictUpdate(
      AppSettingsTableCompanion.insert(
        key: key,
        value: value,
        updatedAt: now().toUtc(),
      ),
    );
  }

  /// The follow set, oldest first.
  Future<List<StoredFollow>> readFollows() =>
      (select(follows)..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();

  Stream<List<StoredFollow>> watchFollows() => (select(follows)
        ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
      .watch();

  /// Adds or removes one follow. Repeating it is harmless; the local set stays the source
  /// of truth (P1).
  Future<void> setFollow({
    required String kind,
    required int targetId,
    required bool on,
  }) async {
    if (!on) {
      await (delete(follows)
            ..where((t) => t.kind.equals(kind) & t.targetId.equals(targetId)))
          .go();
      return;
    }
    await into(follows).insertOnConflictUpdate(
      FollowsCompanion.insert(
        kind: kind,
        targetId: targetId,
        createdAt: now().toUtc(),
      ),
    );
  }

  /// Removes follows in one transaction, [idsByKind] keyed by the stored kind name, and
  /// says how many rows went.
  Future<int> removeFollows(Map<String, Set<int>> idsByKind) => transaction(() async {
        var removed = 0;
        for (final entry in idsByKind.entries) {
          removed += await (delete(follows)
                ..where((t) => t.kind.equals(entry.key) & t.targetId.isIn(entry.value)))
              .go();
        }
        return removed;
      });

  /// Replaces one kind's whole set, so a picker's result is written in one step.
  Future<void> replaceFollowsOfKind(String kind, Set<int> targetIds) => transaction(() async {
        await (delete(follows)..where((t) => t.kind.equals(kind))).go();
        await batch((batch) {
          batch.insertAll(
            follows,
            [
              for (final id in targetIds)
                FollowsCompanion.insert(
                  kind: kind,
                  targetId: id,
                  createdAt: now().toUtc(),
                ),
            ],
          );
        });
      });

  /// The whole follow set as the server stored it, in one transaction (D7, FR-035): a
  /// follow of a merged duplicate becomes a follow of its survivor. [idsByKind] holds every
  /// kind the device knows; a kind left out is emptied. Rows that stay keep their
  /// `created_at`, so S9's order does not move.
  Future<void> replaceAllFollows(Map<String, Set<int>> idsByKind) => transaction(() async {
        final rows = await select(follows).get();
        for (final row in rows) {
          if (!(idsByKind[row.kind]?.contains(row.targetId) ?? false)) {
            await (delete(follows)
                  ..where((t) => t.kind.equals(row.kind) & t.targetId.equals(row.targetId)))
                .go();
          }
        }
        final held = {for (final row in rows) '${row.kind}:${row.targetId}'};
        await batch((batch) {
          batch.insertAll(follows, [
            for (final entry in idsByKind.entries)
              for (final id in entry.value)
                if (!held.contains('${entry.key}:$id'))
                  FollowsCompanion.insert(
                    kind: entry.key,
                    targetId: id,
                    createdAt: now().toUtc(),
                  ),
          ]);
        });
      });

  // D7: the channel table (research R11). Rows are written only by the channel sync.

  /// Every carriage, by id.
  Future<List<StoredCarriage>> readAllCarriages() =>
      (select(carriages)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

  /// One satellite's carriages by name, with the time the table was last confirmed current.
  ///
  /// It re-emits when a sync writes either the rows or the time, because a `304` moves only
  /// the time and the screen's age hint must follow it. The sync carries no `sort_order`
  /// (data-model), so the list is by name where `/v1/satellites/{id}/channels` is by the
  /// editors' order, then name.
  Stream<CarriageList> watchSatelliteCarriages(int satelliteId) => customSelect(
        'SELECT * FROM carriages WHERE satellite_id = ? ORDER BY name, id',
        variables: [Variable.withInt(satelliteId)],
        readsFrom: {carriages, appSettingsTable},
      ).watch().asyncMap(
            (rows) async => CarriageList(
              rows: [for (final row in rows) carriages.map(row.data)],
              syncedAt: await readCarriagesSyncedAt(),
            ),
          );

  Future<StoredCarriage?> readCarriage(int id) =>
      (select(carriages)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// The carriages of one channel name ([nameNorm] as the sync wrote it), by satellite then
  /// id: S6's other carriages when it opens offline.
  Future<List<StoredCarriage>> readCarriagesNamed(String nameNorm) => (select(carriages)
        ..where((t) => t.nameNorm.equals(nameNorm))
        ..orderBy([(t) => OrderingTerm.asc(t.satelliteId), (t) => OrderingTerm.asc(t.id)]))
      .get();

  /// When the table was last confirmed current (UTC), or null before the first full sync.
  Stream<DateTime?> watchCarriagesSyncedAt() =>
      watchSetting(_CarriageSyncKeys.syncedAt).map(_parseInstant);

  Future<DateTime?> readCarriagesSyncedAt() async =>
      _parseInstant(await readSetting(_CarriageSyncKeys.syncedAt));

  /// A full sync's answer: the whole table, its cursor, its ETag and its time in one
  /// transaction, so a reader never sees it half filled or emptied by a reset.
  Future<void> replaceAllCarriages(
    List<CarriagesCompanion> rows, {
    required String cursor,
    required String? etag,
    required DateTime syncedAt,
  }) =>
      transaction(() async {
        await delete(carriages).go();
        if (rows.isNotEmpty) {
          await batch((batch) => batch.insertAllOnConflictUpdate(carriages, rows));
        }
        await _writeCarriageSync(cursor: cursor, etag: etag, syncedAt: syncedAt);
      });

  /// One delta page in one transaction: its upserts, then its deletes, then its cursor. A
  /// page that fails leaves the previous cursor, so it is fetched again.
  ///
  /// [syncedAt] is given only by the last page: a page with more behind it does not make the
  /// table current.
  Future<void> applyCarriagePage({
    required List<CarriagesCompanion> upserts,
    required List<int> deletedIds,
    required String cursor,
    required String? etag,
    DateTime? syncedAt,
  }) =>
      transaction(() async {
        if (upserts.isNotEmpty) {
          await batch((batch) => batch.insertAllOnConflictUpdate(carriages, upserts));
        }
        if (deletedIds.isNotEmpty) {
          await (delete(carriages)..where((t) => t.id.isIn(deletedIds))).go();
        }
        await _writeCarriageSync(cursor: cursor, etag: etag, syncedAt: syncedAt);
      });

  /// A `sync_reset`: the cursor and its ETag go, the rows and their time stay until a full
  /// sync replaces them.
  Future<void> clearCarriageCursor() => transaction(() async {
        await writeSettingNoTransaction(_CarriageSyncKeys.cursor, null);
        await writeSettingNoTransaction(_CarriageSyncKeys.etag, null);
      });

  /// A `304`: the table is current as of [syncedAt], and nothing else moves.
  Future<void> touchCarriages(DateTime syncedAt) =>
      writeSetting(_CarriageSyncKeys.syncedAt, syncedAt.toUtc().toIso8601String());

  Future<void> _writeCarriageSync({
    required String cursor,
    required String? etag,
    required DateTime? syncedAt,
  }) async {
    await writeSettingNoTransaction(_CarriageSyncKeys.cursor, cursor);
    await writeSettingNoTransaction(_CarriageSyncKeys.etag, etag);
    if (syncedAt != null) {
      await writeSettingNoTransaction(
        _CarriageSyncKeys.syncedAt,
        syncedAt.toUtc().toIso8601String(),
      );
    }
  }

  static DateTime? _parseInstant(String? value) =>
      value == null ? null : DateTime.tryParse(value)?.toUtc();

  /// `DELETE /devices/me` clears the device's own data after the server answered.
  Future<void> clearDeviceData() => transaction(() async {
        await delete(follows).go();
        await delete(appSettingsTable).go();
        await delete(syncState).go();
      });

  Future<SyncRecord?> readSyncState(String key) async {
    final row =
        await (select(syncState)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row == null
        ? null
        : SyncRecord(
            dirty: row.dirty,
            lastError: row.lastError,
            attemptedAt: row.attemptedAt?.toUtc(),
          );
  }

  Stream<SyncRecord?> watchSyncState(String key) => (select(syncState)
        ..where((t) => t.key.equals(key)))
      .watchSingleOrNull()
      .map(
        (row) => row == null
            ? null
            : SyncRecord(
                dirty: row.dirty,
                lastError: row.lastError,
                attemptedAt: row.attemptedAt?.toUtc(),
              ),
      );

  /// The `sync_state` keys that were flagged by a change, each as it is stored. A failed
  /// attempt is no change and never appears here.
  Stream<String> get syncChanges => _syncChanges.stream;

  /// How many changes [key] has had in this process. A send reads it before it reads what to
  /// send, and [markSyncCleanIfUnchanged] clears the flag only if it has not moved since.
  ///
  /// It lives in memory on purpose: this database is the only writer, and the durable part
  /// is the `dirty` flag itself, which only ever clears on a matching compare, so a flag
  /// left set by a killed process is still there to be sent at the next launch.
  int syncRevision(String key) => _syncRevisions[key] ?? 0;

  /// Flags a sync that still has to reach the server.
  ///
  /// Without an [error] this is a *change* (a follow toggled, a push id, a settings
  /// choice): it moves [syncRevision] at once, before the write, and is announced on
  /// [syncChanges] once stored. With an [error] it only records why the last attempt failed,
  /// which is neither: counting it would make a server that keeps refusing retry in a loop.
  Future<void> markSyncDirty(String key, {String? error}) async {
    final isChange = error == null;
    if (isChange) _syncRevisions[key] = syncRevision(key) + 1;
    await into(syncState).insertOnConflictUpdate(
      SyncStateCompanion.insert(
        key: key,
        dirty: true,
        lastError: Value(error),
        attemptedAt: Value(now().toUtc()),
      ),
    );
    if (isChange && !_syncChanges.isClosed) _syncChanges.add(key);
  }

  /// Flags a sync the server accepted — but only for what was sent: false, and the flag
  /// stays set, when [key] was flagged again after [revision] was read.
  ///
  /// The check and the write share one transaction. A change flagged after the check has
  /// its write queued behind it, so it lands after the clear and leaves the flag set.
  Future<bool> markSyncCleanIfUnchanged(String key, int revision) => transaction(() async {
        if (syncRevision(key) != revision) return false;
        await markSyncClean(key);
        return true;
      });

  /// Flags a sync the server accepted.
  Future<void> markSyncClean(String key) => into(syncState).insertOnConflictUpdate(
        SyncStateCompanion.insert(
          key: key,
          dirty: false,
          lastError: const Value(null),
          attemptedAt: Value(now().toUtc()),
        ),
      );

  Future<void> _writeWindow(String day, String? etag, DateTime fetchedAt) =>      into(matchWindows).insertOnConflictUpdate(
        MatchWindowsCompanion.insert(day: day, etag: Value(etag), fetchedAt: fetchedAt.toUtc()),
      );

  static Expression<bool> _inDay($MatchesTable t, DayWindow window, String key) =>
      (t.kickoffAt.isBiggerOrEqualValue(window.from) & t.kickoffAt.isSmallerThanValue(window.to)) |
      (t.kickoffAt.isNull() & t.matchDate.equals(key));

  static CachedWindow _toWindow(StoredWindow row) =>
      CachedWindow(day: row.day, etag: row.etag, fetchedAt: row.fetchedAt.toUtc());

  static CachedDocument _toDocument(StoredDocument row) => CachedDocument(
        key: row.key,
        etag: row.etag,
        body: row.body,
        fetchedAt: row.fetchedAt.toUtc(),
      );

  MatchesCompanion _toRow(MatchSummary match) => MatchesCompanion.insert(
        id: Value(match.id),
        sport: _enumText(match.sport),
        kickoffAt: Value(match.kickoffAt?.toUtc()),
        timeTbd: match.timeTbd,
        matchDate: _dateText(match.matchDate),
        status: _enumText(match.status),
        estimated: match.estimated,
        period: Value(match.period == null ? null : _enumText(match.period!)),
        minute: Value(match.minute),
        scoreJson: Value(match.score == null ? null : jsonEncode(match.score!.toJson())),
        statusLabel: Value(match.statusLabel),
        competitionJson: jsonEncode(match.competition.toJson()),
        homeJson: jsonEncode(match.home.toJson()),
        awayJson: jsonEncode(match.away.toJson()),
        broadcastJson: jsonEncode(match.broadcast.toJson()),
        commentatorJson: Value(
          match.commentator == null ? null : jsonEncode(match.commentator!.toJson()),
        ),
        updatedAt: match.updatedAt.toUtc(),
      );

  /// `yyyy-MM-dd` for a calendar date; a full ISO string would carry a zone the date
  /// does not have.
  static String _dateText(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// The generated enums keep the contract value in `json` and fall back to `$unknown` for
  /// a value this build does not know; `name` keeps that fallback readable instead of
  /// storing an empty string (FR-047).
  static String _enumText(Object value) => switch (value) {
        final Sport sport => sport.json ?? sport.name,
        final Status status => status.json ?? status.name,
        final Period period => period.json ?? period.name,
        _ => '$value',
      };

  MatchSummary _fromRow(StoredMatch row) => MatchSummary(
        id: row.id,
        sport: Sport.fromJson(row.sport),
        kickoffAt: row.kickoffAt?.toUtc(),
        timeTbd: row.timeTbd,
        matchDate: DateTime.parse(row.matchDate),
        status: Status.fromJson(row.status),
        estimated: row.estimated,
        period: row.period == null ? null : Period.fromJson(row.period!),
        minute: row.minute,
        score: row.scoreJson == null
            ? null
            : Score.fromJson(jsonDecode(row.scoreJson!) as Map<String, Object?>),
        statusLabel: row.statusLabel,
        competition: CompetitionRef.fromJson(
          jsonDecode(row.competitionJson) as Map<String, Object?>,
        ),
        home: TeamRef.fromJson(jsonDecode(row.homeJson) as Map<String, Object?>),
        away: TeamRef.fromJson(jsonDecode(row.awayJson) as Map<String, Object?>),
        broadcast: Broadcast.fromJson(
          jsonDecode(row.broadcastJson) as Map<String, Object?>,
        ),
        commentator: row.commentatorJson == null
            ? null
            : CommentatorRef.fromJson(
                jsonDecode(row.commentatorJson!) as Map<String, Object?>,
              ),
        updatedAt: row.updatedAt.toUtc(),
      );
}
