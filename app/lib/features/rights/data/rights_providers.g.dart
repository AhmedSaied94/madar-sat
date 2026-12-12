// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rights_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// S11.2 and S11.3's holders: `GET /v1/rights-holders?satellite_id|competition_id`,
/// stale-while-revalidate under `rights:list:<filter>` (FR-061).
///
/// No automatic retry: Riverpod would hold the state at loading for about 38 s and hide
/// the error copy, and the screen has its own «إعادة المحاولة».

@ProviderFor(RightsHolders)
final rightsHoldersProvider = RightsHoldersFamily._();

/// S11.2 and S11.3's holders: `GET /v1/rights-holders?satellite_id|competition_id`,
/// stale-while-revalidate under `rights:list:<filter>` (FR-061).
///
/// No automatic retry: Riverpod would hold the state at loading for about 38 s and hide
/// the error copy, and the screen has its own «إعادة المحاولة».
final class RightsHoldersProvider
    extends
        $StreamNotifierProvider<
          RightsHolders,
          SwrSnapshot<List<RightsHolder>>
        > {
  /// S11.2 and S11.3's holders: `GET /v1/rights-holders?satellite_id|competition_id`,
  /// stale-while-revalidate under `rights:list:<filter>` (FR-061).
  ///
  /// No automatic retry: Riverpod would hold the state at loading for about 38 s and hide
  /// the error copy, and the screen has its own «إعادة المحاولة».
  RightsHoldersProvider._({
    required RightsHoldersFamily super.from,
    required ({int? satelliteId, int? competitionId}) super.argument,
  }) : super(
         retry: _never,
         name: r'rightsHoldersProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$rightsHoldersHash();

  @override
  String toString() {
    return r'rightsHoldersProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  RightsHolders create() => RightsHolders();

  @override
  bool operator ==(Object other) {
    return other is RightsHoldersProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$rightsHoldersHash() => r'5fd0ab49a8c57709fecc56845b16c9322d3eb366';

/// S11.2 and S11.3's holders: `GET /v1/rights-holders?satellite_id|competition_id`,
/// stale-while-revalidate under `rights:list:<filter>` (FR-061).
///
/// No automatic retry: Riverpod would hold the state at loading for about 38 s and hide
/// the error copy, and the screen has its own «إعادة المحاولة».

final class RightsHoldersFamily extends $Family
    with
        $ClassFamilyOverride<
          RightsHolders,
          AsyncValue<SwrSnapshot<List<RightsHolder>>>,
          SwrSnapshot<List<RightsHolder>>,
          Stream<SwrSnapshot<List<RightsHolder>>>,
          ({int? satelliteId, int? competitionId})
        > {
  RightsHoldersFamily._()
    : super(
        retry: _never,
        name: r'rightsHoldersProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// S11.2 and S11.3's holders: `GET /v1/rights-holders?satellite_id|competition_id`,
  /// stale-while-revalidate under `rights:list:<filter>` (FR-061).
  ///
  /// No automatic retry: Riverpod would hold the state at loading for about 38 s and hide
  /// the error copy, and the screen has its own «إعادة المحاولة».

  RightsHoldersProvider call({int? satelliteId, int? competitionId}) =>
      RightsHoldersProvider._(
        argument: (satelliteId: satelliteId, competitionId: competitionId),
        from: this,
      );

  @override
  String toString() => r'rightsHoldersProvider';
}

/// S11.2 and S11.3's holders: `GET /v1/rights-holders?satellite_id|competition_id`,
/// stale-while-revalidate under `rights:list:<filter>` (FR-061).
///
/// No automatic retry: Riverpod would hold the state at loading for about 38 s and hide
/// the error copy, and the screen has its own «إعادة المحاولة».

abstract class _$RightsHolders
    extends $StreamNotifier<SwrSnapshot<List<RightsHolder>>> {
  late final _$args = ref.$arg as ({int? satelliteId, int? competitionId});
  int? get satelliteId => _$args.satelliteId;
  int? get competitionId => _$args.competitionId;

  Stream<SwrSnapshot<List<RightsHolder>>> build({
    int? satelliteId,
    int? competitionId,
  });
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<SwrSnapshot<List<RightsHolder>>>,
              SwrSnapshot<List<RightsHolder>>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<SwrSnapshot<List<RightsHolder>>>,
                SwrSnapshot<List<RightsHolder>>
              >,
              AsyncValue<SwrSnapshot<List<RightsHolder>>>,
              Object?,
              Object?
            >;
    return element.handleCreate(
      ref,
      () => build(
        satelliteId: _$args.satelliteId,
        competitionId: _$args.competitionId,
      ),
    );
  }
}

/// S11.4: `GET /v1/rights-holders/{id}` under `rights:<id>`.

@ProviderFor(RightsHolderDetailSource)
final rightsHolderDetailProvider = RightsHolderDetailSourceFamily._();

/// S11.4: `GET /v1/rights-holders/{id}` under `rights:<id>`.
final class RightsHolderDetailSourceProvider
    extends
        $StreamNotifierProvider<
          RightsHolderDetailSource,
          SwrSnapshot<RightsHolderDetail>
        > {
  /// S11.4: `GET /v1/rights-holders/{id}` under `rights:<id>`.
  RightsHolderDetailSourceProvider._({
    required RightsHolderDetailSourceFamily super.from,
    required int super.argument,
  }) : super(
         retry: _never,
         name: r'rightsHolderDetailProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$rightsHolderDetailSourceHash();

  @override
  String toString() {
    return r'rightsHolderDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  RightsHolderDetailSource create() => RightsHolderDetailSource();

  @override
  bool operator ==(Object other) {
    return other is RightsHolderDetailSourceProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$rightsHolderDetailSourceHash() =>
    r'd3814dd35350f4b0e6a3cc2838ba9f10386589c1';

/// S11.4: `GET /v1/rights-holders/{id}` under `rights:<id>`.

final class RightsHolderDetailSourceFamily extends $Family
    with
        $ClassFamilyOverride<
          RightsHolderDetailSource,
          AsyncValue<SwrSnapshot<RightsHolderDetail>>,
          SwrSnapshot<RightsHolderDetail>,
          Stream<SwrSnapshot<RightsHolderDetail>>,
          int
        > {
  RightsHolderDetailSourceFamily._()
    : super(
        retry: _never,
        name: r'rightsHolderDetailProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// S11.4: `GET /v1/rights-holders/{id}` under `rights:<id>`.

  RightsHolderDetailSourceProvider call(int rightsHolderId) =>
      RightsHolderDetailSourceProvider._(argument: rightsHolderId, from: this);

  @override
  String toString() => r'rightsHolderDetailProvider';
}

/// S11.4: `GET /v1/rights-holders/{id}` under `rights:<id>`.

abstract class _$RightsHolderDetailSource
    extends $StreamNotifier<SwrSnapshot<RightsHolderDetail>> {
  late final _$args = ref.$arg as int;
  int get rightsHolderId => _$args;

  Stream<SwrSnapshot<RightsHolderDetail>> build(int rightsHolderId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<SwrSnapshot<RightsHolderDetail>>,
              SwrSnapshot<RightsHolderDetail>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<SwrSnapshot<RightsHolderDetail>>,
                SwrSnapshot<RightsHolderDetail>
              >,
              AsyncValue<SwrSnapshot<RightsHolderDetail>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// S11.3's competitions: `GET /v1/competitions` under `competitions`, filtered on the
/// device.

@ProviderFor(Competitions)
final competitionsProvider = CompetitionsProvider._();

/// S11.3's competitions: `GET /v1/competitions` under `competitions`, filtered on the
/// device.
final class CompetitionsProvider
    extends
        $StreamNotifierProvider<Competitions, SwrSnapshot<List<Competition>>> {
  /// S11.3's competitions: `GET /v1/competitions` under `competitions`, filtered on the
  /// device.
  CompetitionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: _never,
        name: r'competitionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$competitionsHash();

  @$internal
  @override
  Competitions create() => Competitions();
}

String _$competitionsHash() => r'a7d9a05dd5de7db8f7216f27583ddb33a5a23225';

/// S11.3's competitions: `GET /v1/competitions` under `competitions`, filtered on the
/// device.

abstract class _$Competitions
    extends $StreamNotifier<SwrSnapshot<List<Competition>>> {
  Stream<SwrSnapshot<List<Competition>>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<SwrSnapshot<List<Competition>>>,
              SwrSnapshot<List<Competition>>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<SwrSnapshot<List<Competition>>>,
                SwrSnapshot<List<Competition>>
              >,
              AsyncValue<SwrSnapshot<List<Competition>>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
