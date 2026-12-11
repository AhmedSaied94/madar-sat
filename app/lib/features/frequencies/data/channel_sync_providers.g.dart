// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'channel_sync_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// `GET /v1/channels/sync` through the generated client. Tests override it with a fake.

@ProviderFor(channelSyncApi)
final channelSyncApiProvider = ChannelSyncApiProvider._();

/// `GET /v1/channels/sync` through the generated client. Tests override it with a fake.

final class ChannelSyncApiProvider
    extends $FunctionalProvider<ChannelSyncApi, ChannelSyncApi, ChannelSyncApi>
    with $Provider<ChannelSyncApi> {
  /// `GET /v1/channels/sync` through the generated client. Tests override it with a fake.
  ChannelSyncApiProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'channelSyncApiProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$channelSyncApiHash();

  @$internal
  @override
  $ProviderElement<ChannelSyncApi> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ChannelSyncApi create(Ref ref) {
    return channelSyncApi(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ChannelSyncApi value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ChannelSyncApi>(value),
    );
  }
}

String _$channelSyncApiHash() => r'b547cb33e48a744e0dfa3ac782466079c5ef5720';

/// The one channel sync of the app (research R11). `MadarApp` runs it after the first frame
/// and on every resume; it throttles itself to once per 10 minutes.

@ProviderFor(channelSync)
final channelSyncProvider = ChannelSyncProvider._();

/// The one channel sync of the app (research R11). `MadarApp` runs it after the first frame
/// and on every resume; it throttles itself to once per 10 minutes.

final class ChannelSyncProvider
    extends $FunctionalProvider<ChannelSync, ChannelSync, ChannelSync>
    with $Provider<ChannelSync> {
  /// The one channel sync of the app (research R11). `MadarApp` runs it after the first frame
  /// and on every resume; it throttles itself to once per 10 minutes.
  ChannelSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'channelSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$channelSyncHash();

  @$internal
  @override
  $ProviderElement<ChannelSync> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  ChannelSync create(Ref ref) {
    return channelSync(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ChannelSync value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ChannelSync>(value),
    );
  }
}

String _$channelSyncHash() => r'6295d4d9e0f931e9aee775afd0edec328d5cabfb';
