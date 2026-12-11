// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'sync_carriage.dart';

part 'channel_sync_page.freezed.dart';
part 'channel_sync_page.g.dart';

/// One page: upserts and deleted ids together are at most 500. ``reset`` is always false in a 200.
@Freezed()
abstract class ChannelSyncPage with _$ChannelSyncPage {
  const factory ChannelSyncPage({
    @JsonKey(name: 'deleted_ids')
    required List<int> deletedIds,
    required List<SyncCarriage> upserts,
    @Default(false)
    bool reset,
  }) = _ChannelSyncPage;
  
  factory ChannelSyncPage.fromJson(Map<String, Object?> json) => _$ChannelSyncPageFromJson(json);
}
