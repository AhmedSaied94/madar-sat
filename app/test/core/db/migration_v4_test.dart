import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/network/generated/models/match_summary.dart';

import '../../fixtures/sample_models.dart';

/// D3 shipped schema version 3. D7 adds `carriages` at version 4 (data-model "Drift"):
/// every satellite carriage the channel sync brings, indexed by satellite, without losing a
/// row of the six tables people already have.
void main() {
  final now = DateTime(2026, 11, 1, 9);
  final kept = sampleMatch(id: 1, kickoff: DateTime.utc(2026, 11, 1, 18));

  AppDatabase openV3(List<MatchSummary> rows) => AppDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            for (final ddl in _v3Ddl) {
              raw.execute(ddl);
            }
            final seconds = now.millisecondsSinceEpoch ~/ 1000;
            for (final match in rows) {
              raw.execute(_insertMatch, [
                match.id,
                match.sport.json,
                match.kickoffAt == null ? null : match.kickoffAt!.millisecondsSinceEpoch ~/ 1000,
                match.timeTbd ? 1 : 0,
                _dateText(match.matchDate),
                match.status.json,
                match.estimated ? 1 : 0,
                null,
                match.minute,
                null,
                match.statusLabel,
                jsonEncode(match.competition.toJson()),
                jsonEncode(match.home.toJson()),
                jsonEncode(match.away.toJson()),
                jsonEncode(match.broadcast.toJson()),
                null,
                match.updatedAt.millisecondsSinceEpoch ~/ 1000,
              ]);
            }
            raw.execute(
              'INSERT INTO match_windows (day, etag, fetched_at) VALUES (?, ?, ?)',
              ['2026-11-01', '"etag-v3"', seconds],
            );
            raw.execute(
              'INSERT INTO cached_documents (key, etag, body, fetched_at) VALUES (?, ?, ?, ?)',
              ['satellites', '"etag-doc"', '[]', seconds],
            );
            raw.execute(
              'INSERT INTO app_settings (key, value, updated_at) VALUES (?, ?, ?)',
              ['satellites.my', '2,7', seconds],
            );
            raw.execute(
              'INSERT INTO follows (kind, target_id, created_at) VALUES (?, ?, ?)',
              ['team', 31, seconds],
            );
            raw.execute(
              'INSERT INTO sync_state (key, dirty, last_error, attempted_at) VALUES (?, ?, ?, ?)',
              ['follows', 1, 'offline', seconds],
            );
            raw.execute('PRAGMA user_version = 3');
          },
        ),
        now: () => DateTime.utc(2026, 11, 1, 9),
        offsetAt: (_) => const Duration(hours: 3),
      );

  test('a version-3 database opens at version 4 and keeps every v3 row', () async {
    final database = openV3([kept]);
    addTearDown(database.close);

    expect(database.schemaVersion, 4);
    expect((await database.readAll()).map((m) => m.id), [1]);
    expect((await database.windowFor('2026-11-01'))?.etag, '"etag-v3"');
    expect((await database.documentFor('satellites'))?.etag, '"etag-doc"');
    expect(await database.readSetting('satellites.my'), '2,7');
    expect((await database.readFollows()).map((f) => '${f.kind}:${f.targetId}'), ['team:31']);
    final sync = await database.readSyncState('follows');
    expect(sync!.dirty, isTrue);
    expect(sync.lastError, 'offline');

    final version = await database.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 4);
  });

  test('carriages has the data-model columns, keyed by id', () async {
    final database = openV3(const []);
    addTearDown(database.close);

    final columns = await _columns(database, 'carriages');
    expect(
      columns.keys,
      unorderedEquals([
        'id',
        'satellite_id',
        'name',
        'display_name',
        'name_norm',
        'logo',
        'category',
        'frequency_mhz',
        'polarization',
        'symbol_rate',
        'frequency_note',
        'access',
        'provider',
        'package',
        'beam',
        'country',
        'frequency_changed_at',
        'synced_at',
      ]),
    );
    expect(columns['id']!.primaryKey, isTrue);
    for (final required in ['satellite_id', 'name', 'name_norm', 'synced_at']) {
      expect(columns[required]!.notNull, isTrue, reason: required);
    }
    for (final optional in [
      'display_name',
      'logo',
      'category',
      'frequency_mhz',
      'polarization',
      'symbol_rate',
      'frequency_note',
      // Nullable as in the contract's `SyncCarriage` (B1's schema): unknown stays unknown.
      'access',
      'provider',
      'package',
      'beam',
      'country',
      'frequency_changed_at',
    ]) {
      expect(columns[optional]!.notNull, isFalse, reason: optional);
    }
  });

  test('carriages is indexed by satellite_id', () async {
    final database = openV3(const []);
    addTearDown(database.close);

    final indexes = await database.customSelect('PRAGMA index_list(carriages)').get();
    final covered = <String>[];
    for (final index in indexes) {
      final name = index.read<String>('name');
      final info = await database.customSelect('PRAGMA index_info("$name")').get();
      covered.addAll(info.map((row) => row.read<String>('name')));
    }
    expect(covered, contains('satellite_id'));
  });

  test('a fresh install creates carriages too', () async {
    final database = AppDatabase(
      NativeDatabase.memory(),
      now: () => DateTime.utc(2026, 11, 1, 9),
      offsetAt: (_) => const Duration(hours: 3),
    );
    addTearDown(database.close);

    expect((await _columns(database, 'carriages')).keys, contains('satellite_id'));
  });
}

String _dateText(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class _Column {
  const _Column({required this.primaryKey, required this.notNull});

  final bool primaryKey;
  final bool notNull;
}

Future<Map<String, _Column>> _columns(AppDatabase database, String table) async {
  final rows = await database.customSelect('PRAGMA table_info($table)').get();
  return {
    for (final row in rows)
      row.read<String>('name'): _Column(
        primaryKey: row.read<int>('pk') > 0,
        notNull: row.read<int>('notnull') > 0,
      ),
  };
}

/// The six tables as D3 (schema version 3) created them.
const _v3Ddl = [
  '''
CREATE TABLE matches (
  id INTEGER NOT NULL PRIMARY KEY,
  sport TEXT NOT NULL,
  kickoff_at INTEGER NULL,
  time_tbd INTEGER NOT NULL CHECK (time_tbd IN (0, 1)),
  match_date TEXT NOT NULL,
  status TEXT NOT NULL,
  estimated INTEGER NOT NULL CHECK (estimated IN (0, 1)),
  period TEXT NULL,
  minute TEXT NULL,
  score_json TEXT NULL,
  status_label TEXT NULL,
  competition_json TEXT NOT NULL,
  home_json TEXT NOT NULL,
  away_json TEXT NOT NULL,
  broadcast_json TEXT NOT NULL,
  commentator_json TEXT NULL,
  updated_at INTEGER NOT NULL
)''',
  '''
CREATE TABLE match_windows (
  day TEXT NOT NULL PRIMARY KEY,
  etag TEXT NULL,
  fetched_at INTEGER NOT NULL
)''',
  '''
CREATE TABLE cached_documents (
  key TEXT NOT NULL PRIMARY KEY,
  etag TEXT NULL,
  body TEXT NOT NULL,
  fetched_at INTEGER NOT NULL
)''',
  '''
CREATE TABLE app_settings (
  key TEXT NOT NULL PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at INTEGER NOT NULL
)''',
  '''
CREATE TABLE follows (
  kind TEXT NOT NULL,
  target_id INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (kind, target_id)
)''',
  '''
CREATE TABLE sync_state (
  key TEXT NOT NULL PRIMARY KEY,
  dirty INTEGER NOT NULL CHECK (dirty IN (0, 1)),
  last_error TEXT NULL,
  attempted_at INTEGER NULL
)''',
];

const _insertMatch = '''
INSERT INTO matches (
  id, sport, kickoff_at, time_tbd, match_date, status, estimated, period, minute,
  score_json, status_label, competition_json, home_json, away_json, broadcast_json,
  commentator_json, updated_at
) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''';
