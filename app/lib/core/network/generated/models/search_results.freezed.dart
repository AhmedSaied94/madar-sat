// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'search_results.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$SearchResults {

 List<SearchHit> get channels; List<SearchHit> get commentators; List<SearchHit> get competitions; List<SearchHit> get satellites; List<SearchHit> get teams;
/// Create a copy of SearchResults
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SearchResultsCopyWith<SearchResults> get copyWith => _$SearchResultsCopyWithImpl<SearchResults>(this as SearchResults, _$identity);

  /// Serializes this SearchResults to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SearchResults;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SearchResults&&const DeepCollectionEquality().equals(other.channels, _this.channels)&&const DeepCollectionEquality().equals(other.commentators, _this.commentators)&&const DeepCollectionEquality().equals(other.competitions, _this.competitions)&&const DeepCollectionEquality().equals(other.satellites, _this.satellites)&&const DeepCollectionEquality().equals(other.teams, _this.teams));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SearchResults;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.channels),const DeepCollectionEquality().hash(_this.commentators),const DeepCollectionEquality().hash(_this.competitions),const DeepCollectionEquality().hash(_this.satellites),const DeepCollectionEquality().hash(_this.teams));
}

@override
String toString() {
  final _this = this as SearchResults;
  return 'SearchResults(channels: ${_this.channels}, commentators: ${_this.commentators}, competitions: ${_this.competitions}, satellites: ${_this.satellites}, teams: ${_this.teams})';
}


}

/// @nodoc
abstract mixin class $SearchResultsCopyWith<$Res>  {
  factory $SearchResultsCopyWith(SearchResults value, $Res Function(SearchResults) _then) = _$SearchResultsCopyWithImpl;
@useResult
$Res call({
 List<SearchHit> channels, List<SearchHit> commentators, List<SearchHit> competitions, List<SearchHit> satellites, List<SearchHit> teams
});




}
/// @nodoc
class _$SearchResultsCopyWithImpl<$Res>
    implements $SearchResultsCopyWith<$Res> {
  _$SearchResultsCopyWithImpl(this._self, this._then);

  final SearchResults _self;
  final $Res Function(SearchResults) _then;

/// Create a copy of SearchResults
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? channels = null,Object? commentators = null,Object? competitions = null,Object? satellites = null,Object? teams = null,}) {
  return _then(SearchResults(
channels: null == channels ? _self.channels : channels // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,commentators: null == commentators ? _self.commentators : commentators // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,competitions: null == competitions ? _self.competitions : competitions // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,satellites: null == satellites ? _self.satellites : satellites // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,teams: null == teams ? _self.teams : teams // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,
  ));
}

}


/// Adds pattern-matching-related methods to [SearchResults].
extension SearchResultsPatterns on SearchResults {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SearchResults value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SearchResults() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SearchResults value)  $default,){
final _that = this;
switch (_that) {
case _SearchResults():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SearchResults value)?  $default,){
final _that = this;
switch (_that) {
case _SearchResults() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<SearchHit> channels,  List<SearchHit> commentators,  List<SearchHit> competitions,  List<SearchHit> satellites,  List<SearchHit> teams)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SearchResults() when $default != null:
return $default(_that.channels,_that.commentators,_that.competitions,_that.satellites,_that.teams);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<SearchHit> channels,  List<SearchHit> commentators,  List<SearchHit> competitions,  List<SearchHit> satellites,  List<SearchHit> teams)  $default,) {final _that = this;
switch (_that) {
case _SearchResults():
return $default(_that.channels,_that.commentators,_that.competitions,_that.satellites,_that.teams);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<SearchHit> channels,  List<SearchHit> commentators,  List<SearchHit> competitions,  List<SearchHit> satellites,  List<SearchHit> teams)?  $default,) {final _that = this;
switch (_that) {
case _SearchResults() when $default != null:
return $default(_that.channels,_that.commentators,_that.competitions,_that.satellites,_that.teams);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SearchResults implements SearchResults {
  const _SearchResults({required  List<SearchHit> channels, required  List<SearchHit> commentators, required  List<SearchHit> competitions, required  List<SearchHit> satellites, required  List<SearchHit> teams}): _channels = channels,_commentators = commentators,_competitions = competitions,_satellites = satellites,_teams = teams;
  factory _SearchResults.fromJson(Map<String, dynamic> json) => _$SearchResultsFromJson(json);

 final  List<SearchHit> _channels;
@override List<SearchHit> get channels {
  if (_channels is EqualUnmodifiableListView) return _channels;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_channels);
}

 final  List<SearchHit> _commentators;
@override List<SearchHit> get commentators {
  if (_commentators is EqualUnmodifiableListView) return _commentators;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_commentators);
}

 final  List<SearchHit> _competitions;
@override List<SearchHit> get competitions {
  if (_competitions is EqualUnmodifiableListView) return _competitions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_competitions);
}

 final  List<SearchHit> _satellites;
@override List<SearchHit> get satellites {
  if (_satellites is EqualUnmodifiableListView) return _satellites;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_satellites);
}

 final  List<SearchHit> _teams;
@override List<SearchHit> get teams {
  if (_teams is EqualUnmodifiableListView) return _teams;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_teams);
}


/// Create a copy of SearchResults
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SearchResultsCopyWith<_SearchResults> get copyWith => __$SearchResultsCopyWithImpl<_SearchResults>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SearchResultsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SearchResults&&const DeepCollectionEquality().equals(other.channels, _channels)&&const DeepCollectionEquality().equals(other.commentators, _commentators)&&const DeepCollectionEquality().equals(other.competitions, _competitions)&&const DeepCollectionEquality().equals(other.satellites, _satellites)&&const DeepCollectionEquality().equals(other.teams, _teams));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_channels),const DeepCollectionEquality().hash(_commentators),const DeepCollectionEquality().hash(_competitions),const DeepCollectionEquality().hash(_satellites),const DeepCollectionEquality().hash(_teams));
}

@override
String toString() {
    return 'SearchResults(channels: $channels, commentators: $commentators, competitions: $competitions, satellites: $satellites, teams: $teams)';
}


}

/// @nodoc
abstract mixin class _$SearchResultsCopyWith<$Res> implements $SearchResultsCopyWith<$Res> {
  factory _$SearchResultsCopyWith(_SearchResults value, $Res Function(_SearchResults) _then) = __$SearchResultsCopyWithImpl;
@override @useResult
$Res call({
 List<SearchHit> channels, List<SearchHit> commentators, List<SearchHit> competitions, List<SearchHit> satellites, List<SearchHit> teams
});




}
/// @nodoc
class __$SearchResultsCopyWithImpl<$Res>
    implements _$SearchResultsCopyWith<$Res> {
  __$SearchResultsCopyWithImpl(this._self, this._then);

  final _SearchResults _self;
  final $Res Function(_SearchResults) _then;

/// Create a copy of SearchResults
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? channels = null,Object? commentators = null,Object? competitions = null,Object? satellites = null,Object? teams = null,}) {
  return _then(_SearchResults(
channels: null == channels ? _self._channels : channels // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,commentators: null == commentators ? _self._commentators : commentators // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,competitions: null == competitions ? _self._competitions : competitions // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,satellites: null == satellites ? _self._satellites : satellites // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,teams: null == teams ? _self._teams : teams // ignore: cast_nullable_to_non_nullable
as List<SearchHit>,
  ));
}


}

// dart format on
