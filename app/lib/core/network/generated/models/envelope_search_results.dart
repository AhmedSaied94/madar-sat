// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'error_body.dart';
import 'search_results.dart';

part 'envelope_search_results.freezed.dart';
part 'envelope_search_results.g.dart';

@Freezed()
abstract class EnvelopeSearchResults with _$EnvelopeSearchResults {
  const factory EnvelopeSearchResults({
    required SearchResults? data,
    required ErrorBody? error,
    required dynamic meta,
    required bool success,
  }) = _EnvelopeSearchResults;
  
  factory EnvelopeSearchResults.fromJson(Map<String, Object?> json) => _$EnvelopeSearchResultsFromJson(json);
}
