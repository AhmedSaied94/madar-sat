// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'envelope_search_results.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_EnvelopeSearchResults _$EnvelopeSearchResultsFromJson(
  Map<String, dynamic> json,
) => _EnvelopeSearchResults(
  data: json['data'] == null
      ? null
      : SearchResults.fromJson(json['data'] as Map<String, dynamic>),
  error: json['error'] == null
      ? null
      : ErrorBody.fromJson(json['error'] as Map<String, dynamic>),
  meta: json['meta'],
  success: json['success'] as bool,
);

Map<String, dynamic> _$EnvelopeSearchResultsToJson(
  _EnvelopeSearchResults instance,
) => <String, dynamic>{
  'data': ?instance.data,
  'error': ?instance.error,
  'meta': ?instance.meta,
  'success': instance.success,
};
