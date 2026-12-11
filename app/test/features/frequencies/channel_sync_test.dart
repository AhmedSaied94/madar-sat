import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/network/api_failure.dart';
import 'package:madar_sat/core/network/generated/models/access.dart';
import 'package:madar_sat/core/network/generated/models/category.dart';
import 'package:madar_sat/core/network/generated/models/frequency.dart';
import 'package:madar_sat/core/network/generated/models/polarization.dart';
import 'package:madar_sat/core/network/generated/models/sync_carriage.dart';
import 'package:madar_sat/core/settings/app_settings.dart';
import 'package:madar_sat/features/frequencies/data/channel_sync.dart';
import 'package:madar_sat/features/frequencies/data/channel_sync_api.dart';

/// The channel table (FR-063, research R11): a full sync on the first run, a delta from the
/// saved cursor after it, and a reset that starts over once per launch.
void main() {
  late AppDatabase database;
  late FakeChannelSyncApi api;
  late DateTime now;

  ChannelSync sync() => ChannelSync(database: database, api: api, clock: () => now);

  Future<List<int>> ids() async => [for (final row in await database.readAllCarriages()) row.id];

  setUp(() {
    now = DateTime.utc(2026, 11, 19, 9);
    database = AppDatabase(NativeDatabase.memory(), now: () => now);
    api = FakeChannelSyncApi();
    addTearDown(database.close);
  });

  test('a first run fetches every page and fills the table, then saves the cursor', () async {
    api
      ..page(upserts: [carriage(1), carriage(2)], next: 'c1', more: true)
      ..page(upserts: [carriage(3, satelliteId: 7)], next: 'c2', etag: '"e2"');

    final outcome = await sync().run();

    expect(outcome, ChannelSyncOutcome.updated);
    expect(api.cursors, [null, 'c1']);
    expect(await ids(), [1, 2, 3]);
    expect(await database.readSetting(SettingsKeys.channelsSyncCursor), 'c2');
    expect(await database.readSetting(SettingsKeys.channelsSyncedAt), now.toIso8601String());
    final third = (await database.readAllCarriages()).last;
    expect(third.satelliteId, 7);
    expect(third.nameNorm, 'bein sports 3');
    expect(third.frequencyMhz, 11843);
    expect(third.polarization, 'H');
    expect(third.symbolRate, 27500);
    expect(third.access, 'encrypted');
    expect(third.category, 'sports');
  });

  test('a delta applies upserts then deletes, and saves the cursor with them', () async {
    await database.replaceAllCarriages(
      [carriageRow(carriage(1), syncedAt: now), carriageRow(carriage(2), syncedAt: now)],
      cursor: 'c2',
      etag: null,
      syncedAt: now,
    );
    api.page(
      upserts: [carriage(1, name: 'beIN SPORTS 1 HD'), carriage(4)],
      deleted: [2, 4],
      next: 'c3',
    );

    expect(await sync().run(), ChannelSyncOutcome.updated);

    expect(api.cursors, ['c2']);
    // 4 was upserted and deleted in the same page: deletes come last, so it is gone.
    expect(await ids(), [1]);
    expect((await database.readAllCarriages()).single.name, 'beIN SPORTS 1 HD');
    expect(await database.readSetting(SettingsKeys.channelsSyncCursor), 'c3');
  });

  test('a repeated row is an upsert, never a second row', () async {
    api
      ..page(upserts: [carriage(1)], next: 'c1', more: true)
      ..page(upserts: [carriage(1, name: 'again'), carriage(2)], next: 'c2');

    await sync().run();

    expect(await ids(), [1, 2]);
    expect((await database.readAllCarriages()).first.name, 'again');
  });

  test('an interrupted page keeps the cursor of the last page applied', () async {
    await database.replaceAllCarriages(
      [carriageRow(carriage(1), syncedAt: now)],
      cursor: 'c2',
      etag: null,
      syncedAt: now,
    );
    api
      ..page(upserts: [carriage(2)], next: 'c3', more: true)
      ..fail(const ApiFailure(isOffline: true));

    expect(await sync().run(), ChannelSyncOutcome.failed);

    expect(await ids(), [1, 2]);
    expect(await database.readSetting(SettingsKeys.channelsSyncCursor), 'c3');
    // The table was not confirmed current, so its age still counts from the last full answer.
    expect(await database.readSetting(SettingsKeys.channelsSyncedAt), now.toIso8601String());
  });

  test('an interrupted first sync applies nothing and starts over next time', () async {
    api
      ..page(upserts: [carriage(1)], next: 'c1', more: true)
      ..fail(const ApiFailure(isOffline: true));

    expect(await sync().run(), ChannelSyncOutcome.failed);

    expect(await ids(), isEmpty);
    expect(await database.readSetting(SettingsKeys.channelsSyncCursor), isNull);
    expect(await database.readSetting(SettingsKeys.channelsSyncedAt), isNull);
  });

  test('sync_reset replaces the table and the cursor, and starts over once per launch', () async {
    await database.replaceAllCarriages(
      [carriageRow(carriage(1), syncedAt: now), carriageRow(carriage(2), syncedAt: now)],
      cursor: 'old',
      etag: null,
      syncedAt: now,
    );
    api
      ..fail(const ApiFailure(code: 'sync_reset', statusCode: 400))
      ..page(upserts: [carriage(2), carriage(5)], next: 'fresh');

    final channelSync = sync();
    expect(await channelSync.run(), ChannelSyncOutcome.updated);

    expect(api.cursors, ['old', null]);
    expect(await ids(), [2, 5]);
    expect(await database.readSetting(SettingsKeys.channelsSyncCursor), 'fresh');

    // A second reset in the same launch is not chased: the table stays as it is.
    now = now.add(const Duration(hours: 1));
    api.fail(const ApiFailure(code: 'sync_reset', statusCode: 400));
    expect(await channelSync.run(), ChannelSyncOutcome.failed);
    expect(api.cursors, ['old', null, 'fresh']);
    expect(await ids(), [2, 5]);
  });

  test('a reset whose full sync fails drops the dead cursor, so the next run is a full sync',
      () async {
    await database.replaceAllCarriages(
      [carriageRow(carriage(1), syncedAt: now)],
      cursor: 'old',
      etag: '"old"',
      syncedAt: now,
    );
    api
      ..fail(const ApiFailure(code: 'sync_reset', statusCode: 400))
      ..fail(const ApiFailure(isOffline: true));

    final channelSync = sync();
    expect(await channelSync.run(), ChannelSyncOutcome.failed);

    // The rows stay readable until a full answer replaces them.
    expect(await ids(), [1]);
    expect(await database.readSetting(SettingsKeys.channelsSyncCursor), isNull);
    expect(await database.readSetting(SettingsKeys.channelsSyncEtag), isNull);

    now = now.add(const Duration(minutes: 11));
    api.page(upserts: [carriage(4)], next: 'fresh');
    expect(await channelSync.run(), ChannelSyncOutcome.updated);
    expect(api.cursors, ['old', null, null]);
    expect(await ids(), [4]);
  });

  test('an up-to-date cursor keeps its ETag, and the next run is a 304', () async {
    await database.replaceAllCarriages(
      [carriageRow(carriage(1), syncedAt: now)],
      cursor: 'c2',
      etag: null,
      syncedAt: now,
    );
    // Nothing new: the cursor comes back unchanged with an ETag (research R1).
    api.page(next: 'c2', etag: '"same"');
    final channelSync = sync();
    expect(await channelSync.run(), ChannelSyncOutcome.upToDate);
    expect(await database.readSetting(SettingsKeys.channelsSyncEtag), '"same"');

    now = now.add(const Duration(minutes: 11));
    api.notModified();
    expect(await channelSync.run(), ChannelSyncOutcome.upToDate);
    expect(api.etags.last, '"same"');
    expect(await ids(), [1]);
    expect(await database.readSetting(SettingsKeys.channelsSyncedAt), now.toIso8601String());
  });

  test('an ETag is kept only for the cursor that answered it', () async {
    await database.replaceAllCarriages(
      [carriageRow(carriage(1), syncedAt: now)],
      cursor: 'c2',
      etag: '"stale"',
      syncedAt: now,
    );
    api.page(upserts: [carriage(2)], next: 'c3', etag: '"for-c2"');

    await sync().run();

    expect(api.etags, ['"stale"']);
    expect(await database.readSetting(SettingsKeys.channelsSyncEtag), isNull);
  });

  test('runs at most once per 10 minutes', () async {
    api.page(upserts: [carriage(1)], next: 'c1');
    final channelSync = sync();
    await channelSync.run();

    now = now.add(const Duration(minutes: 9));
    expect(await channelSync.run(), ChannelSyncOutcome.skipped);
    expect(api.cursors, [null]);

    now = now.add(const Duration(minutes: 2));
    api.page(next: 'c1');
    expect(await channelSync.run(), ChannelSyncOutcome.upToDate);
    expect(api.cursors, [null, 'c1']);
  });

  test('a forced run (pull to refresh) is not held back by the interval', () async {
    api.page(upserts: [carriage(1)], next: 'c1');
    final channelSync = sync();
    await channelSync.run();

    now = now.add(const Duration(minutes: 1));
    api.page(upserts: [carriage(2)], next: 'c2');
    expect(await channelSync.run(force: true), ChannelSyncOutcome.updated);
    expect(api.cursors, [null, 'c1']);
    expect(await ids(), [1, 2]);
  });

  test('an unknown access is stored as unknown, never guessed', () async {
    api.page(upserts: [carriage(1, access: null)], next: 'c1');

    await sync().run();

    expect((await database.readAllCarriages()).single.access, isNull);
  });

  test('never runs twice at once: a second call joins the first', () async {
    final gate = Completer<void>();
    api.page(upserts: [carriage(1)], next: 'c1', gate: gate.future);
    final channelSync = sync();

    final first = channelSync.run();
    final second = channelSync.run();
    gate.complete();

    expect(await first, ChannelSyncOutcome.updated);
    expect(await second, ChannelSyncOutcome.updated);
    expect(api.cursors, [null]);
  });

  test('a failure never escapes the run', () async {
    api.fail(StateError('a programming error'));

    expect(await sync().run(), ChannelSyncOutcome.failed);
    expect(await ids(), isEmpty);
  });
}

SyncCarriage carriage(
  int id, {
  int satelliteId = 2,
  String? name,
  Access? access = Access.encrypted,
}) =>
    SyncCarriage(
      id: id,
      name: name ?? 'beIN SPORTS $id',
      displayName: null,
      logo: null,
      category: Category.sports,
      satelliteId: satelliteId,
      frequency: const Frequency(mhz: 11843, pol: Polarization.h, sr: 27500),
      frequencyNote: null,
      access: access,
      provider: 'beIN',
      package: null,
      beam: null,
      country: null,
      frequencyChangedAt: null,
    );

/// A scripted `/v1/channels/sync`: each call takes the next queued answer and records the
/// cursor and ETag it was sent.
class FakeChannelSyncApi implements ChannelSyncApi {
  final List<String?> cursors = [];
  final List<String?> etags = [];
  final List<Future<CarriageSyncPage?> Function()> _script = [];

  void page({
    List<SyncCarriage> upserts = const [],
    List<int> deleted = const [],
    required String next,
    bool more = false,
    String? etag,
    Future<void>? gate,
  }) =>
      _script.add(() async {
        if (gate != null) await gate;
        return CarriageSyncPage(
          upserts: upserts,
          deletedIds: deleted,
          nextCursor: next,
          more: more,
          etag: etag,
        );
      });

  void notModified() => _script.add(() async => null);

  void fail(Object error) => _script.add(() async => throw error);

  @override
  Future<CarriageSyncPage?> fetch({String? cursor, String? etag}) {
    cursors.add(cursor);
    etags.add(etag);
    if (_script.isEmpty) throw StateError('unexpected sync request for cursor $cursor');
    return _script.removeAt(0)();
  }
}
