// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'channel_sync_page.dart';
import 'error_body.dart';

part 'envelope_channel_sync_page.freezed.dart';
part 'envelope_channel_sync_page.g.dart';

@Freezed()
abstract class EnvelopeChannelSyncPage with _$EnvelopeChannelSyncPage {
  const factory EnvelopeChannelSyncPage({
    required ChannelSyncPage? data,
    required ErrorBody? error,
    required dynamic meta,
    required bool success,
  }) = _EnvelopeChannelSyncPage;
  
  factory EnvelopeChannelSyncPage.fromJson(Map<String, Object?> json) => _$EnvelopeChannelSyncPageFromJson(json);
}
