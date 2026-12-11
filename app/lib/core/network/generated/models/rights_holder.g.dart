// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rights_holder.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_RightsHolder _$RightsHolderFromJson(Map<String, dynamic> json) =>
    _RightsHolder(
      competitionsCount: (json['competitions_count'] as num).toInt(),
      competitionsPreview: (json['competitions_preview'] as List<dynamic>)
          .map((e) => NamedRef.fromJson(e as Map<String, dynamic>))
          .toList(),
      id: (json['id'] as num).toInt(),
      logo: json['logo'] as String?,
      name: json['name'] as String,
      packageCount: (json['package_count'] as num).toInt(),
      sortOrder: (json['sort_order'] as num?)?.toInt(),
    );

Map<String, dynamic> _$RightsHolderToJson(_RightsHolder instance) =>
    <String, dynamic>{
      'competitions_count': instance.competitionsCount,
      'competitions_preview': instance.competitionsPreview,
      'id': instance.id,
      'logo': ?instance.logo,
      'name': instance.name,
      'package_count': instance.packageCount,
      'sort_order': ?instance.sortOrder,
    };
