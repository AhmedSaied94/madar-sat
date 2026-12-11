// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_results.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SearchResults _$SearchResultsFromJson(Map<String, dynamic> json) =>
    _SearchResults(
      channels: (json['channels'] as List<dynamic>)
          .map((e) => SearchHit.fromJson(e as Map<String, dynamic>))
          .toList(),
      commentators: (json['commentators'] as List<dynamic>)
          .map((e) => SearchHit.fromJson(e as Map<String, dynamic>))
          .toList(),
      competitions: (json['competitions'] as List<dynamic>)
          .map((e) => SearchHit.fromJson(e as Map<String, dynamic>))
          .toList(),
      satellites: (json['satellites'] as List<dynamic>)
          .map((e) => SearchHit.fromJson(e as Map<String, dynamic>))
          .toList(),
      teams: (json['teams'] as List<dynamic>)
          .map((e) => SearchHit.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$SearchResultsToJson(_SearchResults instance) =>
    <String, dynamic>{
      'channels': instance.channels,
      'commentators': instance.commentators,
      'competitions': instance.competitions,
      'satellites': instance.satellites,
      'teams': instance.teams,
    };
