// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'search_hit.dart';

part 'search_results.freezed.dart';
part 'search_results.g.dart';

/// Every key is present; a type that wasn't asked for, or found nothing, is an empty list.
@Freezed()
abstract class SearchResults with _$SearchResults {
  const factory SearchResults({
    required List<SearchHit> channels,
    required List<SearchHit> commentators,
    required List<SearchHit> competitions,
    required List<SearchHit> satellites,
    required List<SearchHit> teams,
  }) = _SearchResults;
  
  factory SearchResults.fromJson(Map<String, Object?> json) => _$SearchResultsFromJson(json);
}
