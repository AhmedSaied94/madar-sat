import '../../../core/network/generated/models/access.dart';
import '../../../core/network/generated/models/beam.dart';
import '../../../core/network/generated/models/category.dart';
import '../../../core/network/generated/models/frequency.dart';

/// One satellite carriage of `GET /v1/channels/sync` (contracts/public-api.md
/// `SyncCarriage`): `ChannelCarriage` with the satellite given by its id, and no `kind`,
/// because every synced row is a satellite carriage (research R2).
///
/// This is the boundary type [ChannelSyncApi] hands [ChannelSync], not a DTO: nothing
/// decodes JSON into it. The adapter over the generated client (T071) maps the generated
/// `SyncCarriage` onto it field by field, and tests build it directly.
class SyncedCarriage {
  const SyncedCarriage({
    required this.id,
    required this.name,
    required this.displayName,
    required this.logo,
    required this.category,
    required this.satelliteId,
    required this.frequency,
    required this.frequencyNote,
    required this.access,
    required this.provider,
    required this.package,
    required this.beam,
    required this.country,
    required this.frequencyChangedAt,
  });

  final int id;
  final String name;
  final String? displayName;
  final String? logo;
  final Category? category;
  final int satelliteId;
  final Frequency? frequency;
  final String? frequencyNote;

  /// Nullable as in `ChannelCarriage` and B1's schema: an unknown access stays unknown.
  final Access? access;
  final String? provider;
  final String? package;
  final Beam? beam;
  final String? country;
  final DateTime? frequencyChangedAt;
}

/// One page of the sync: its upserts, the ids deleted since the cursor, and the cursor to
/// send next (`meta.next_cursor`). [more] is `meta.more`: "call again now with
/// [nextCursor]".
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

  final List<SyncedCarriage> upserts;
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
/// cursor.
abstract interface class ChannelSyncApi {
  Future<CarriageSyncPage?> fetch({String? cursor, String? etag});
}
