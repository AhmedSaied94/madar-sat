// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'envelope_channel_sync_page.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_EnvelopeChannelSyncPage _$EnvelopeChannelSyncPageFromJson(
  Map<String, dynamic> json,
) => _EnvelopeChannelSyncPage(
  data: json['data'] == null
      ? null
      : ChannelSyncPage.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ErrorBody.fromJson(json['error'] as Map<String, dynamic>),
  meta: json['meta'],
  success: json['success'] as bool,
);

Map<String, dynamic> _$EnvelopeChannelSyncPageToJson(
  _EnvelopeChannelSyncPage instance,
) => <String, dynamic>{
  'data': ?instance.data,
  'error': ?instance.error,
  'meta': ?instance.meta,
  'success': instance.success,
};
