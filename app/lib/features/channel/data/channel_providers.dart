import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/generated/models/channel_detail.dart';
import '../../../core/network/generated/models/satellite.dart';
import '../../../core/network/generated/models/satellite_ref.dart';
import '../../../core/network/swr_providers.dart';
import '../../../core/network/swr_repository.dart';
import '../../frequencies/data/carriage_table.dart';

part 'channel_providers.g.dart';

/// `GET /v1/channels/{id}`, stale-while-revalidate from `cached_documents` under
/// `channel:<id>`: the cached copy first, then the revalidated one (§S6, FR-046).
///
/// Invalidate it to revalidate again («تحديث», the retry). No automatic retry: Riverpod
/// would hold the state at loading for about 38 s and hide the error copy.
@Riverpod(name: 'channelDetailProvider', retry: _never)
class ChannelDetailSource extends _$ChannelDetailSource {
  @override
  Stream<SwrSnapshot<ChannelDetail>> build(int channelId) =>
      ref.watch(swrRepositoryProvider).watchChannelDetail(channelId);

  /// The retry: read again, and keep whatever the cache or the error says meanwhile.
  void revalidate() => ref.invalidateSelf();

  /// A user-initiated refresh: revalidate and wait for the server before reading again.
  Future<void> refresh() async {
    try {
      await ref.read(swrRepositoryProvider).watchChannelDetail(channelId).drain<void>();
    } on ApiFailure {
      // The state keeps the cached copy or its error; the sheet says which.
    }
    // A disposed provider throws here; the sheet that pulled may already be gone.
    if (!ref.mounted) return;
    ref.invalidateSelf();
  }
}

/// S6 built from the synced channel table, for a sheet that opens offline with no document
/// of its own (D7, FR-063, research R11).
class OfflineChannel {
  const OfflineChannel({required this.detail, required this.syncedAt});

  /// The channel's own carriage, with the carriages of the same name as its other
  /// carriages. The table cannot say what is upcoming on it or how its frequency changed, so
  /// those lists are empty and the sheet does not draw them.
  final ChannelDetail detail;

  /// When the table was last confirmed current (UTC).
  final DateTime? syncedAt;
}

/// The channel from the table, or null when the table does not hold it (a platform row, a
/// channel synced before it existed, or no sync yet).
@riverpod
Future<OfflineChannel?> offlineChannel(Ref ref, int channelId) async {
  final database = ref.watch(appDatabaseProvider);
  final row = await database.readCarriage(channelId);
  if (row == null) return null;
  final named = await database.readCarriagesNamed(row.nameNorm);
  final satellites = await _cachedSatellites(database);
  final own = carriageFromRow(row, satellite: satellites[row.satelliteId]);
  return OfflineChannel(
    detail: ChannelDetail(
      id: own.id,
      kind: own.kind,
      name: own.name,
      displayName: own.displayName,
      logo: own.logo,
      category: own.category,
      satellite: own.satellite,
      frequency: own.frequency,
      frequencyNote: own.frequencyNote,
      frequencyChangedAt: own.frequencyChangedAt,
      beam: own.beam,
      access: own.access,
      provider: own.provider,
      package: own.package,
      country: own.country,
      otherCarriages: [
        for (final other in named)
          if (other.id != row.id) carriageFromRow(other, satellite: satellites[other.satelliteId]),
      ],
      upcomingMatches: const [],
      recentFrequencyChanges: const [],
    ),
    syncedAt: await database.readCarriagesSyncedAt(),
  );
}

/// The satellites the cached `/v1/satellites` names, by id: read from drift only, because
/// this runs when the network has already failed.
Future<Map<int, SatelliteRef>> _cachedSatellites(AppDatabase database) async {
  final document = await database.documentFor(DocumentKeys.satellites);
  if (document == null) return const {};
  try {
    return {
      for (final item in jsonDecode(document.body) as List<Object?>)
        if (Satellite.fromJson((item! as Map).cast<String, Object?>()) case final satellite)
          satellite.id: satelliteRefOf(satellite),
    };
  } on Object {
    // A copy the current models cannot read: the carriages show without satellite names.
    return const {};
  }
}

Duration? _never(int retryCount, Object error) => null;
