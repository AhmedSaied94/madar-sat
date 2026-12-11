// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_carriage.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SyncCarriage _$SyncCarriageFromJson(Map<String, dynamic> json) =>
    _SyncCarriage(
      access: json['access'] == null
          ? null
          : Access.fromJson(json['access'] as String),
      beam: json['beam'] == null ? null : Beam.fromJson(json['beam'] as String),
      category: json['category'] == null
          ? null
          : Category.fromJson(json['category'] as String),
      country: json['country'] as String?,
      displayName: json['display_name'] as String?,
      frequency: json['frequency'] == null
          ? null
          : Frequency.fromJson(json['frequency'] as Map<String, dynamic>),
      frequencyChangedAt: json['frequency_changed_at'] == null
          ? null
          : DateTime.parse(json['frequency_changed_at'] as String),
      frequencyNote: json['frequency_note'] as String?,
      id: (json['id'] as num).toInt(),
      logo: json['logo'] as String?,
      name: json['name'] as String,
      package: json['package'] as String?,
      provider: json['provider'] as String?,
      satelliteId: (json['satellite_id'] as num).toInt(),
    );

Map<String, dynamic> _$SyncCarriageToJson(_SyncCarriage instance) =>
    <String, dynamic>{
      'access': ?_$AccessEnumMap[instance.access],
      'beam': ?_$BeamEnumMap[instance.beam],
      'category': ?_$CategoryEnumMap[instance.category],
      'country': ?instance.country,
      'display_name': ?instance.displayName,
      'frequency': ?instance.frequency,
      'frequency_changed_at': ?instance.frequencyChangedAt?.toIso8601String(),
      'frequency_note': ?instance.frequencyNote,
      'id': instance.id,
      'logo': ?instance.logo,
      'name': instance.name,
      'package': ?instance.package,
      'provider': ?instance.provider,
      'satellite_id': instance.satelliteId,
    };

const _$AccessEnumMap = {
  Access.free: 'free',
  Access.encrypted: 'encrypted',
  Access.$unknown: r'$unknown',
};

const _$BeamEnumMap = {
  Beam.wide: 'wide',
  Beam.narrow: 'narrow',
  Beam.$unknown: r'$unknown',
};

const _$CategoryEnumMap = {
  Category.sports: 'sports',
  Category.entertainment: 'entertainment',
  Category.$unknown: r'$unknown',
};
