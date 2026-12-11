// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

part 'search_hit.freezed.dart';
part 'search_hit.g.dart';

/// ``subtitle``: a team's main competition, a channel's satellite (or a platform's country), a satellite's.
/// Latin name; null otherwise. A channel hit names its representative carriage.
@Freezed()
abstract class SearchHit with _$SearchHit {
  const factory SearchHit({
    required int id,
    required String? logo,
    required String name,
    required String? subtitle,
  }) = _SearchHit;
  
  factory SearchHit.fromJson(Map<String, Object?> json) => _$SearchHitFromJson(json);
}
