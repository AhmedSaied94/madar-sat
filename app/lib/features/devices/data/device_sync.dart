import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/generated/export.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/settings/settings_providers.dart';
import '../../follows/data/follows_repository.dart';
import '../../follows/domain/follow_set.dart' as local;
import '../../system/data/connectivity.dart';
import 'device_identity_provider.dart';
import 'device_repository.dart';

part 'device_sync.g.dart';

/// Brings the server's copy of this device up to date (US2 scenarios 4, 6, 7; FR-041).
///
/// Three things reach `/v1/devices`: the registration (once), `PUT /v1/devices/me` when the
/// sync state says `device` is dirty (a push id, the satellite choice or the app version
/// changed) and `PUT /v1/devices/me/follows` when `follows` is dirty. A failure changes
/// nothing locally: the dirty flag stays and the next launch, resume, reconnect or change
/// tries again. A `401` drops the token, so the next attempt registers the same install id
/// again.
///
/// A send clears its flag only for what it carried: it reads the key's revision first, and
/// the flag clears only if no change was flagged since (`markSyncCleanIfUnchanged`);
/// otherwise the loop in [sync] sends again.
@Riverpod(keepAlive: true)
class DeviceSync extends _$DeviceSync {
  bool _running = false;
  bool _again = false;
  bool _idFetched = false;

  @override
  Future<void> build() async {
    final database = ref.watch(appDatabaseProvider);
    // A reconnect is a natural retry point (R29): the last attempt failed offline.
    ref.listen(connectivityStatusProvider, (previous, next) {
      if (next && previous != true) unawaited(sync());
    });
    // Whatever flags the device or the follows — the push id, the satellite choice, the
    // zone, a follow toggle — is sent as soon as it is stored, from one place, flag already
    // set or not. A failed attempt writes the flag again but is no change, so it does not
    // come back through here and cannot retry in a loop.
    final changes = database.syncChanges.listen((_) => unawaited(sync()));
    ref.onDispose(changes.cancel);
    // The first settings read lands here too, so a first launch sends its choice without
    // waiting for a follow. Only a field `PUT /v1/devices/me` carries flags the device.
    ref.listen(appSettingsProvider, (previous, next) {
      final value = next.value;
      if (value == null) return;
      final before = previous?.value;
      // The first read is not a change. A choice made in S1.3 or S15 is, and so is finishing
      // the flow: that is when the device row and its choices are first worth sending.
      if (before == null) return;
      final finished = !before.onboardingDone && value.onboardingDone;
      if (!finished &&
          before.zone == value.zone &&
          before.notifications == value.notifications &&
          setEquals(before.satelliteIds, value.satelliteIds)) {
        return;
      }
      unawaited(flagDeviceAndSync());
    });
    // The launch attempt belongs to the app (`MadarApp`), not to this provider's build: a
    // provider that sends on creation makes every screen that reads it wait on the network.
  }

  /// Marks the device dirty and sends, without waiting.
  Future<void> flagDeviceAndSync() async {
    await _record('device', null);
    await sync();
  }

  /// One sync at a time; a call that arrives while one runs makes it run once more, so a
  /// change made during a send is never lost.
  Future<void> sync() async {
    // Before S1 finishes there is nothing the server needs: no follows are being queued yet
    // and the device row would be empty. It also keeps «حذف بيانات جهازي» honest — the wipe
    // returns to S1.1, and no sync registers a new device behind the person's back.
    final settings = ref.read(appSettingsProvider).value;
    if (settings == null || !settings.onboardingDone) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await _once();
      } while (_again);
    } catch (_) {
      // A closed database, a disposed container or a malformed answer: the flag stays and
      // the next trigger tries again. Nothing here may escape into the app's zone.
    } finally {
      _running = false;
    }
  }

  /// Records why the last attempt failed. A storage failure must not throw again, or the
  /// error escapes an unawaited sync and the flag is lost.
  Future<void> _record(String key, String? code) async {
    try {
      await ref.read(appDatabaseProvider).markSyncDirty(key, error: code);
    } catch (_) {
      // Nothing to record in.
    }
  }

  Future<void> _once() async {
    final repository = ref.read(deviceRepositoryProvider);
    final database = ref.read(appDatabaseProvider);
    // Which flag is in flight, so a failure is recorded on the right row.
    var key = 'device';
    try {
      await repository.ensureRegistered();
      key = 'device';
      await _sendDevice(repository, database);
      key = 'follows';
      await _sendFollows(repository, database);
      await _fetchMissingDeviceId(repository, database);
    } on ApiFailure catch (failure) {
      if (failure.statusCode == 401) {
        // The token the server knows is gone (a rotated install, a deleted device): keep the
        // install id, drop the token, and let the next sync register it again.
        await ref.read(deviceIdentityControllerProvider.notifier).setToken(null);
        await _record(key, 'unauthenticated');
        return;
      }
      if (await _dropUnknown(key, failure)) {
        // What the server refused is gone from this device too: send again without it.
        // Every round removes at least one id, so this ends.
        _again = true;
        return;
      }
      await _record(key, failure.code ?? (failure.isOffline ? 'network' : 'failed'));
    } on DioException catch (error) {
      await _record(key, error.response?.statusCode == 401 ? 'unauthenticated' : 'network');
    } catch (_) {
      // A malformed envelope or a storage failure: the next attempt tries again, and the
      // screen is never held by this.
      await _record(key, 'failed');
    }
  }

  /// Takes out of this device what a `422` named as unknown (T115, constitution II), and says
  /// whether anything went. Nothing to take out means the refusal is something else: it is
  /// recorded as the failure and not retried until the next trigger.
  ///
  /// `unknown_follow_target` answers `PUT …/follows` with the follow ids the server lacks
  /// (a match merged away by an importer); `unknown_satellite` answers `PUT /devices/me`
  /// with the satellite ids it lacks, which leave «أقماري».
  Future<bool> _dropUnknown(String key, ApiFailure failure) async {
    if (key == 'follows' && failure.code == 'unknown_follow_target') {
      final removed = await ref.read(followsRepositoryProvider).dropUnknown(failure.unknownTargets);
      return removed > 0;
    }
    if (key == 'device' && failure.code == 'unknown_satellite') {
      // Read from drift, not from the provider: the provider may still hold the old value.
      final mine =
          AppSettingsValue.fromMap(await ref.read(appDatabaseProvider).readSettings()).satelliteIds;
      final kept = mine.difference(failure.unknownSatellites.toSet());
      if (kept.length == mine.length) return false;
      await ref.read(appSettingsProvider.notifier).setSatellites(kept);
      await ref.read(appSettingsProvider.future);
      return true;
    }
    return false;
  }

  /// Clears [key]'s flag for what was just sent. A change flagged while the request was in
  /// flight leaves it set and the loop in [sync] goes round once more, so it is never lost.
  Future<void> _clear(AppDatabase database, String key, int revision) async {
    if (!await database.markSyncCleanIfUnchanged(key, revision)) _again = true;
  }

  /// `PUT /v1/devices/me`, only when something changed. The push id is the body's
  /// `push_token` — never an auth header (M-R1-2) — and a null field is not serialized.
  Future<void> _sendDevice(DeviceRepository repository, AppDatabase database) async {
    // Before the data: a change that lands from here on is seen at the clear.
    final revision = database.syncRevision('device');
    if (!await _isDirty(database, 'device')) return;
    await _putDevice(repository);
    await _clear(database, 'device', revision);
  }

  /// An install from before the ID was kept returns early from `ensureRegistered`, so its ID is
  /// missing with nothing to send: one send brings it (FR-062, R18). It only feeds S15's row, so
  /// it runs last, a failure flags nothing and holds up nothing, and the next trigger tries
  /// again. An answer that still has no ID isn't asked for again until the next launch.
  Future<void> _fetchMissingDeviceId(DeviceRepository repository, AppDatabase database) async {
    if (_idFetched || await database.readSetting(SettingsKeys.deviceId) != null) return;
    try {
      await _putDevice(repository);
      _idFetched = true;
    } on ApiFailure {
      // The next trigger tries again.
    } on DioException {
      // The next trigger tries again.
    }
  }

  Future<void> _putDevice(DeviceRepository repository) async {
    final identity = await repository.identity();
    final settings = ref.read(appSettingsProvider).value ?? const AppSettingsValue();
    final satellites = settings.satelliteIds.toList()..sort();
    await repository.update(
      DeviceUpdate(
        appVersion: currentAppVersion(),
        locale: 'ar',
        prefs: _prefs(settings.notifications),
        pushToken: identity.pushToken,
        satelliteIds: satellites.isEmpty ? null : satellites,
        tz: ianaTimeZoneName(),
      ),
    );
  }

  /// S15's choices as the contract takes them, every type at once, or null to leave the
  /// server's copy alone.
  static NotificationPrefs? _prefs(NotificationChoices? choices) => choices == null
      ? null
      : NotificationPrefs(
          enabled: choices.enabled,
          types: {
            for (final type in NotificationType.$valuesDefined)
              type.json!: NotificationPref(onValue: choices.isOn(type)),
          },
        );

  /// `PUT /v1/devices/me/follows`: the whole set, every kind, so the server's copy is
  /// exactly this device's. An empty set clears the server's follows.
  ///
  /// The answer is the set the server stored, with merged IDs mapped to their survivors
  /// (D7, FR-035); it is written back to drift so the survivor shows as followed. Only when
  /// nothing changed here while the request was out: a newer local change wins, and its own
  /// send brings the mapped set back.
  Future<void> _sendFollows(DeviceRepository repository, AppDatabase database) async {
    final revision = database.syncRevision('follows');
    if (!await _isDirty(database, 'follows')) return;
    final follows = ref.read(followsRepositoryProvider);
    final sent = await follows.read();
    final stored = await repository.replaceFollows(
      FollowSet(
        teams: _sorted(sent.teams),
        competitions: _sorted(sent.competitions),
        channels: _sorted(sent.channels),
        commentators: _sorted(sent.commentators),
        matches: _sorted(sent.matches),
      ),
    );
    if (stored != null && database.syncRevision('follows') == revision) {
      await follows.adopt(_storedSet(stored));
    }
    await _clear(database, 'follows', revision);
  }

  /// The server's answer as the device's own set.
  static local.FollowSet _storedSet(FollowSet stored) => const local.FollowSet()
      .withKind(local.FollowKind.team, {...?stored.teams})
      .withKind(local.FollowKind.competition, {...?stored.competitions})
      .withKind(local.FollowKind.channel, {...?stored.channels})
      .withKind(local.FollowKind.commentator, {...?stored.commentators})
      .withKind(local.FollowKind.match, {...?stored.matches});

  static Future<bool> _isDirty(AppDatabase database, String key) async =>
      (await database.readSyncState(key))?.dirty ?? false;

  static List<int> _sorted(Set<int> ids) => ids.toList()..sort();
}
