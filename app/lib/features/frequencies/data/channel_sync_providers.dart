import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/db/database_provider.dart';
import '../../../core/format/clock.dart';
import '../../../core/network/swr_providers.dart';
import 'channel_sync.dart';
import 'channel_sync_api.dart';

part 'channel_sync_providers.g.dart';

/// `GET /v1/channels/sync` through the generated client. Tests override it with a fake.
@Riverpod(keepAlive: true)
ChannelSyncApi channelSyncApi(Ref ref) => GeneratedChannelSyncApi(ref.watch(swrRepositoryProvider));

/// The one channel sync of the app (research R11). `MadarApp` runs it after the first frame
/// and on every resume; it throttles itself to once per 10 minutes.
@Riverpod(keepAlive: true)
ChannelSync channelSync(Ref ref) => ChannelSync(
      database: ref.watch(appDatabaseProvider),
      api: ref.watch(channelSyncApiProvider),
      clock: ref.watch(clockProvider),
    );
