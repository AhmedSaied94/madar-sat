import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/db/database_provider.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/generated/models/channel_carriage.dart';
import '../../../core/network/generated/models/satellite.dart';
import '../../../core/network/swr_providers.dart';
import '../../../core/network/swr_repository.dart';
import '../../my_satellites/data/my_satellites_provider.dart';
import 'carriage_table.dart';
import 'channel_sync_providers.dart';

part 'satellite_channels_provider.g.dart';

/// One satellite's channels for S5.2 (24 h freshness).
///
/// Once a full channel sync has filled the drift table (D7, FR-063) the list comes from it:
/// every satellite is there, so a satellite added to «أقماري» offline lists its channels
/// with no request, and the age is the table's. Before that it is
/// `/v1/satellites/{id}/channels`, stale-while-revalidate, as in D2.
///
/// Either way the whole list is read once, and the screen filters it by category and search
/// locally, so switching tabs or typing never costs a request (S5.2, R25). No automatic
/// retry: the error copy and «إعادة المحاولة» show at once.
@Riverpod(retry: _never)
class SatelliteChannels extends _$SatelliteChannels {
  @override
  Stream<SwrSnapshot<List<ChannelCarriage>>> build(int satelliteId) async* {
    final ready = ref.watch(carriageTableReadyProvider.future);
    final repository = ref.watch(swrRepositoryProvider);
    final database = ref.watch(appDatabaseProvider);
    if (!await _isReady(ready)) {
      yield* repository.watchSatelliteChannels(satelliteId);
      return;
    }
    // The rows name their satellite by id; its names come from the cached list.
    final satellite = ref.watch(satelliteByIdProvider(satelliteId));
    final named = satellite == null ? null : satelliteRefOf(satellite);
    yield* database.watchSatelliteCarriages(satelliteId).map(
          (table) => SwrSnapshot(
            data: [for (final row in table.rows) carriageFromRow(row, satellite: named)],
            fetchedAt: table.syncedAt,
          ),
        );
  }

  /// Pull to refresh: a channel sync when the table is the source, else the network
  /// document's whole cycle; then a re-read.
  Future<void> refresh() async {
    if (await _isReady(ref.read(carriageTableReadyProvider.future))) {
      await ref.read(channelSyncProvider).run(force: true);
    } else {
      try {
        await ref.read(swrRepositoryProvider).watchSatelliteChannels(satelliteId).drain<void>();
      } on ApiFailure {
        // The state keeps what it has; the screen says so.
      }
    }
    // A disposed provider throws here; the screen that pulled may already be gone (M-R2-2).
    if (!ref.mounted) return;
    ref.invalidateSelf();
  }

  /// A table that cannot be read is treated as not filled: the network document stands.
  static Future<bool> _isReady(Future<bool> ready) async {
    try {
      return await ready;
    } on Object {
      return false;
    }
  }
}

/// The satellite's own entry from the cached list (name, position, aids, reception video),
/// or null while the list has not loaded or when it does not hold this satellite.
@riverpod
Satellite? satelliteById(Ref ref, int satelliteId) {
  final satellites = ref.watch(satellitesProvider).value?.data;
  if (satellites == null) return null;
  for (final satellite in satellites) {
    if (satellite.id == satelliteId) return satellite;
  }
  return null;
}

Duration? _never(int retryCount, Object error) => null;
