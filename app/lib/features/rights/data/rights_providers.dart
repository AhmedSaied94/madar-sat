import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/api_failure.dart';
import '../../../core/network/generated/models/competition.dart';
import '../../../core/network/generated/models/rights_holder.dart';
import '../../../core/network/generated/models/rights_holder_detail.dart';
import '../../../core/network/swr_providers.dart';
import '../../../core/network/swr_repository.dart';

part 'rights_providers.g.dart';

/// S11.2 and S11.3's holders: `GET /v1/rights-holders?satellite_id|competition_id`,
/// stale-while-revalidate under `rights:list:<filter>` (FR-061).
///
/// No automatic retry: Riverpod would hold the state at loading for about 38 s and hide
/// the error copy, and the screen has its own «إعادة المحاولة».
@Riverpod(retry: _never)
class RightsHolders extends _$RightsHolders {
  @override
  Stream<SwrSnapshot<List<RightsHolder>>> build({int? satelliteId, int? competitionId}) => ref
      .watch(swrRepositoryProvider)
      .watchRightsHolders(satelliteId: satelliteId, competitionId: competitionId);

  /// The retry: read again.
  void revalidate() => ref.invalidateSelf();

  /// Pull to refresh: revalidate, wait for the answer, then read again.
  Future<void> refresh() async {
    try {
      await ref
          .read(swrRepositoryProvider)
          .watchRightsHolders(satelliteId: satelliteId, competitionId: competitionId)
          .drain<void>();
    } on ApiFailure {
      // The state keeps the cached copy or its error; the screen says which.
    }
    if (!ref.mounted) return;
    ref.invalidateSelf();
  }
}

/// S11.4: `GET /v1/rights-holders/{id}` under `rights:<id>`.
@Riverpod(name: 'rightsHolderDetailProvider', retry: _never)
class RightsHolderDetailSource extends _$RightsHolderDetailSource {
  @override
  Stream<SwrSnapshot<RightsHolderDetail>> build(int rightsHolderId) =>
      ref.watch(swrRepositoryProvider).watchRightsHolder(rightsHolderId);

  void revalidate() => ref.invalidateSelf();

  Future<void> refresh() async {
    try {
      await ref.read(swrRepositoryProvider).watchRightsHolder(rightsHolderId).drain<void>();
    } on ApiFailure {
      // As above.
    }
    if (!ref.mounted) return;
    ref.invalidateSelf();
  }
}

/// S11.3's competitions: `GET /v1/competitions` under `competitions`, filtered on the
/// device.
@Riverpod(retry: _never)
class Competitions extends _$Competitions {
  @override
  Stream<SwrSnapshot<List<Competition>>> build() =>
      ref.watch(swrRepositoryProvider).watchCompetitions();

  void revalidate() => ref.invalidateSelf();

  Future<void> refresh() async {
    try {
      await ref.read(swrRepositoryProvider).watchCompetitions().drain<void>();
    } on ApiFailure {
      // As above.
    }
    if (!ref.mounted) return;
    ref.invalidateSelf();
  }
}

Duration? _never(int retryCount, Object error) => null;
