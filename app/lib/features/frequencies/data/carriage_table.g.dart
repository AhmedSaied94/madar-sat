// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'carriage_table.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// True once a full channel sync has filled the table (`channels.synced_at` is set).
///
/// Until then S5.2 keeps its network document (plan "Risks"): a half-synced table would
/// show a satellite with channels missing.

@ProviderFor(carriageTableReady)
final carriageTableReadyProvider = CarriageTableReadyProvider._();

/// True once a full channel sync has filled the table (`channels.synced_at` is set).
///
/// Until then S5.2 keeps its network document (plan "Risks"): a half-synced table would
/// show a satellite with channels missing.

final class CarriageTableReadyProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// True once a full channel sync has filled the table (`channels.synced_at` is set).
  ///
  /// Until then S5.2 keeps its network document (plan "Risks"): a half-synced table would
  /// show a satellite with channels missing.
  CarriageTableReadyProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'carriageTableReadyProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$carriageTableReadyHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return carriageTableReady(ref);
  }
}

String _$carriageTableReadyHash() =>
    r'ddb2deb7cb6a5a4e9da97f9f651e57be32897ce7';
