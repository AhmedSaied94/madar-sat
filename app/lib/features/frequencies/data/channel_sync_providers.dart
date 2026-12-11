import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/db/database_provider.dart';
import '../../../core/format/clock.dart';
import '../../../core/network/api_failure.dart';
import 'channel_sync.dart';
import 'channel_sync_api.dart';

part 'channel_sync_providers.g.dart';

/// `GET /v1/channels/sync` through the generated client.
///
/// Until B1's contract is merged and the client regenerated (tasks T026, T071) the operation
/// is not in `MadarApiClient`, so this stand-in answers every call with a failure: the table
/// stays empty and S5.2 and S6 keep their network documents, exactly as before D7.
@Riverpod(keepAlive: true)
ChannelSyncApi channelSyncApi(Ref ref) => const ContractPendingChannelSyncApi();

/// The one channel sync of the app (research R11). `MadarApp` runs it after the first frame
/// and on every resume; it throttles itself to once per 10 minutes.
@Riverpod(keepAlive: true)
ChannelSync channelSync(Ref ref) => ChannelSync(
      database: ref.watch(appDatabaseProvider),
      api: ref.watch(channelSyncApiProvider),
      clock: ref.watch(clockProvider),
    );

/// See [channelSyncApi]: removed by T071 once the generated client has the operation.
class ContractPendingChannelSyncApi implements ChannelSyncApi {
  const ContractPendingChannelSyncApi();

  @override
  Future<CarriageSyncPage?> fetch({String? cursor, String? etag}) async =>
      throw const ApiFailure(code: 'not_available');
}
