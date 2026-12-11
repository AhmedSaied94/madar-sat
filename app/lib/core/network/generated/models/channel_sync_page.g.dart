// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'channel_sync_page.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ChannelSyncPage _$ChannelSyncPageFromJson(Map<String, dynamic> json) =>
    _ChannelSyncPage(
      deletedIds: (json['deleted_ids'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList(),
      upserts: (json['upserts'] as List<dynamic>)
          .map((e) => SyncCarriage.fromJson(e as Map<String, dynamic>))
          .toList(),
      reset: json['reset'] as bool? ?? false,
    );

Map<String, dynamic> _$ChannelSyncPageToJson(_ChannelSyncPage instance) =>
    <String, dynamic>{
      'deleted_ids': instance.deletedIds,
      'upserts': instance.upserts,
      'reset': instance.reset,
    };
