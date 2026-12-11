import '../../../core/network/generated/models/sync_carriage.dart';
import '../../../core/network/swr_repository.dart';

/// One page of the sync: its upserts (the generated `SyncCarriage`, a carriage with its
/// satellite given by id, satellite and terrestrial rows alike), the ids deleted since the
/// cursor, and the cursor to send next (`meta.next_cursor`). [more] is `meta.more`: "call
/// again now with [nextCursor]".
///
/// Named apart from the generated `ChannelSyncPage` (the envelope's `data`), which carries
/// neither the cursor nor the `ETag`.
class CarriageSyncPage {
  const CarriageSyncPage({
    required this.upserts,
    required this.deletedIds,
    required this.nextCursor,
    required this.more,
    this.etag,
  });

  final List<SyncCarriage> upserts;
  final List<int> deletedIds;
  final String nextCursor;
  final bool more;

  /// The answer's `ETag`, which a later call with the same cursor can send back.
  final String? etag;
}

/// `GET /v1/channels/sync?cursor`, one page per call.
///
/// [fetch] sends [etag] as `If-None-Match` and answers null for a `304`. It throws
/// `ApiFailure` otherwise: its `sync_reset` code asks the client to start over without a
/// cursor. [ChannelSync] depends on this, so its tests answer with a fake.
abstract interface class ChannelSyncApi {
  Future<CarriageSyncPage?> fetch({String? cursor, String? etag});
}

/// [ChannelSyncApi] over the generated client, through `SwrRepository`'s request-scoped
/// Dio, so the stored ETag goes out as this request's own `If-None-Match`.
class GeneratedChannelSyncApi implements ChannelSyncApi {
  const GeneratedChannelSyncApi(this._repository);

  final SwrRepository _repository;

  @override
  Future<CarriageSyncPage?> fetch({String? cursor, String? etag}) async {
    final answer = await _repository.fetchChannelSyncPage(cursor: cursor, etag: etag);
    if (answer == null) return null;
    return CarriageSyncPage(
      upserts: answer.page.upserts,
      deletedIds: answer.page.deletedIds,
      nextCursor: answer.nextCursor,
      more: answer.more,
      etag: answer.etag,
    );
  }
}
