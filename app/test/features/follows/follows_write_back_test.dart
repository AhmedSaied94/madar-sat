import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/db/database_provider.dart';
import 'package:madar_sat/core/network/dio_provider.dart';
import 'package:madar_sat/core/platform/push_service.dart';
import 'package:madar_sat/core/platform/secure_store.dart';
import 'package:madar_sat/core/settings/app_settings.dart';
import 'package:madar_sat/core/settings/settings_providers.dart';
import 'package:madar_sat/features/devices/data/device_sync.dart';
import 'package:madar_sat/features/follows/data/follows_repository.dart';
import 'package:madar_sat/features/follows/domain/follow_set.dart';

import '../../fixtures/fake_http_adapter.dart';

class _Store implements SecureStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// T079 (FR-035): `PUT /v1/devices/me/follows` answers the set the server stored, with a
/// merged duplicate mapped to its survivor. The app writes that set back to drift, so a
/// follow made on the duplicate's old id shows on the survivor, and nothing is flagged.
void main() {
  late AppDatabase database;
  late FakeHttpAdapter adapter;
  late ProviderContainer container;
  late DateTime clock;

  setUp(() async {
    clock = DateTime.utc(2026, 12, 1, 9);
    database = AppDatabase(NativeDatabase.memory(), now: () => clock);
    adapter = FakeHttpAdapter();
    // Registered and onboarded, with the device id known: only follow sends go out.
    final store = _Store()
      ..values[SecureKeys.installId] = '6f1c0b8e-2d3a-4c8b-9f0e-1a2b3c4d5e6f'
      ..values[SecureKeys.deviceToken] = 'stored-token';
    await database.writeSetting(SettingsKeys.onboardingDone, 'true');
    await database.writeSetting(SettingsKeys.deviceId, '812');
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        secureStoreProvider.overrideWithValue(store),
        dioProvider.overrideWithValue(fakeDio(adapter)),
        pushServiceProvider.overrideWithValue(const NoPushService()),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });
    await container.read(appSettingsProvider.future);
    container
      ..listen(deviceSyncProvider, (_, _) {})
      ..listen(followsSetProvider, (_, _) {});
    await container.read(deviceSyncProvider.future);
  });

  FollowsRepository follows() => container.read(followsRepositoryProvider);

  List<RequestOptions> puts() =>
      adapter.requests.where((r) => r.path == '/v1/devices/me/follows').toList();

  test('a follow on a merged id comes back as the survivor, in drift and in the set', () async {
    adapter.enqueueData(const {
      'competitions': [9],
    });
    await follows().set(FollowKind.competition, 9, follow: true);
    await pumpEventQueue();
    // Team 31 was merged into 30 on the server; the competition is untouched.
    adapter.enqueueData(const {
      'teams': [30],
      'competitions': [9],
    });
    await follows().set(FollowKind.team, 31, follow: true);
    await pumpEventQueue();

    expect((puts().last.data as Map<String, Object?>)['teams'], [31]);
    final stored = await follows().read();
    expect(stored.teams, {30});
    expect(stored.competitions, {9});
    expect(
      (await database.readFollows()).map((f) => '${f.kind}:${f.targetId}'),
      unorderedEquals(['team:30', 'competition:9']),
    );
    expect(container.read(followSetValueProvider).contains(FollowKind.team, 30), isTrue);
    // The server already holds this set: nothing is flagged and nothing is sent again.
    expect((await database.readSyncState('follows'))!.dirty, isFalse);
    expect(puts(), hasLength(2));
  });

  test('a row the server kept keeps its place in the follow order', () async {
    adapter.enqueueData(const {
      'teams': [7],
    });
    await follows().set(FollowKind.team, 7, follow: true);
    await pumpEventQueue();
    final before = (await database.readFollows()).single.createdAt;

    clock = clock.add(const Duration(minutes: 5));
    adapter.enqueueData(const {
      'teams': [7, 40],
    });
    await follows().set(FollowKind.team, 41, follow: true);
    await pumpEventQueue();

    final rows = await database.readFollows();
    expect(rows.map((f) => f.targetId), [7, 40]);
    expect(rows.first.createdAt, before);
    expect(rows.last.createdAt, clock);
  });

  test('a change made while the PUT was out is not overwritten by its answer', () async {
    final inFlight = Completer<ResponseBody>();
    adapter.enqueue((_) => inFlight.future);
    await follows().set(FollowKind.team, 31, follow: true);
    await pumpEventQueue();
    expect(puts(), hasLength(1));

    await follows().set(FollowKind.team, 8, follow: true);
    adapter.enqueueData(const {
      'teams': [8, 30],
    });
    inFlight.complete(
      FakeHttpAdapter.envelope(const {
        'teams': [30],
      }),
    );
    await pumpEventQueue();

    // The first answer did not drop 8; the second send's answer is the one written back.
    expect(puts(), hasLength(2));
    expect((await follows().read()).teams, {8, 30});
  });

  test('an answer with no data leaves the local set alone', () async {
    adapter.enqueueData(null);
    await follows().set(FollowKind.team, 7, follow: true);
    await pumpEventQueue();

    expect((await follows().read()).teams, {7});
  });
}
