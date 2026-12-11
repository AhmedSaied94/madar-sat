// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'access.dart';
import 'beam.dart';
import 'category.dart';
import 'frequency.dart';

part 'sync_carriage.freezed.dart';
part 'sync_carriage.g.dart';

/// One dish carriage for the app's offline table: ``ChannelCarriage`` with ``satellite_id`` and no ``kind``.
@Freezed()
abstract class SyncCarriage with _$SyncCarriage {
  const factory SyncCarriage({
    required Access? access,
    required Beam? beam,
    required Category? category,
    required String? country,
    @JsonKey(name: 'display_name')
    required String? displayName,
    required Frequency? frequency,
    @JsonKey(name: 'frequency_changed_at')
    required DateTime? frequencyChangedAt,
    @JsonKey(name: 'frequency_note')
    required String? frequencyNote,
    required int id,
    required String? logo,
    required String name,
    required String? package,
    required String? provider,
    @JsonKey(name: 'satellite_id')
    required int satelliteId,
  }) = _SyncCarriage;
  
  factory SyncCarriage.fromJson(Map<String, Object?> json) => _$SyncCarriageFromJson(json);
}
