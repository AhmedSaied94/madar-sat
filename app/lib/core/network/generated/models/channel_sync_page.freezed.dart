// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'channel_sync_page.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ChannelSyncPage {

@JsonKey(name: 'deleted_ids') List<int> get deletedIds; List<SyncCarriage> get upserts; bool get reset;
/// Create a copy of ChannelSyncPage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChannelSyncPageCopyWith<ChannelSyncPage> get copyWith => _$ChannelSyncPageCopyWithImpl<ChannelSyncPage>(this as ChannelSyncPage, _$identity);

  /// Serializes this ChannelSyncPage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChannelSyncPage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChannelSyncPage&&const DeepCollectionEquality().equals(other.deletedIds, _this.deletedIds)&&const DeepCollectionEquality().equals(other.upserts, _this.upserts)&&(identical(other.reset, _this.reset) || other.reset == _this.reset));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChannelSyncPage;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.deletedIds),const DeepCollectionEquality().hash(_this.upserts),_this.reset);
}

@override
String toString() {
  final _this = this as ChannelSyncPage;
  return 'ChannelSyncPage(deletedIds: ${_this.deletedIds}, upserts: ${_this.upserts}, reset: ${_this.reset})';
}


}

/// @nodoc
abstract mixin class $ChannelSyncPageCopyWith<$Res>  {
  factory $ChannelSyncPageCopyWith(ChannelSyncPage value, $Res Function(ChannelSyncPage) _then) = _$ChannelSyncPageCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'deleted_ids') List<int> deletedIds, List<SyncCarriage> upserts, bool reset
});




}
/// @nodoc
class _$ChannelSyncPageCopyWithImpl<$Res>
    implements $ChannelSyncPageCopyWith<$Res> {
  _$ChannelSyncPageCopyWithImpl(this._self, this._then);

  final ChannelSyncPage _self;
  final $Res Function(ChannelSyncPage) _then;

/// Create a copy of ChannelSyncPage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? deletedIds = null,Object? upserts = null,Object? reset = null,}) {
  return _then(ChannelSyncPage(
deletedIds: null == deletedIds ? _self.deletedIds : deletedIds // ignore: cast_nullable_to_non_nullable
as List<int>,upserts: null == upserts ? _self.upserts : upserts // ignore: cast_nullable_to_non_nullable
as List<SyncCarriage>,reset: null == reset ? _self.reset : reset // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ChannelSyncPage].
extension ChannelSyncPagePatterns on ChannelSyncPage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChannelSyncPage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChannelSyncPage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChannelSyncPage value)  $default,){
final _that = this;
switch (_that) {
case _ChannelSyncPage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChannelSyncPage value)?  $default,){
final _that = this;
switch (_that) {
case _ChannelSyncPage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'deleted_ids')  List<int> deletedIds,  List<SyncCarriage> upserts,  bool reset)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChannelSyncPage() when $default != null:
return $default(_that.deletedIds,_that.upserts,_that.reset);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'deleted_ids')  List<int> deletedIds,  List<SyncCarriage> upserts,  bool reset)  $default,) {final _that = this;
switch (_that) {
case _ChannelSyncPage():
return $default(_that.deletedIds,_that.upserts,_that.reset);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'deleted_ids')  List<int> deletedIds,  List<SyncCarriage> upserts,  bool reset)?  $default,) {final _that = this;
switch (_that) {
case _ChannelSyncPage() when $default != null:
return $default(_that.deletedIds,_that.upserts,_that.reset);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChannelSyncPage implements ChannelSyncPage {
  const _ChannelSyncPage({@JsonKey(name: 'deleted_ids') required  List<int> deletedIds, required  List<SyncCarriage> upserts, this.reset = false}): _deletedIds = deletedIds,_upserts = upserts;
  factory _ChannelSyncPage.fromJson(Map<String, dynamic> json) => _$ChannelSyncPageFromJson(json);

 final  List<int> _deletedIds;
@override@JsonKey(name: 'deleted_ids') List<int> get deletedIds {
  if (_deletedIds is EqualUnmodifiableListView) return _deletedIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_deletedIds);
}

 final  List<SyncCarriage> _upserts;
@override List<SyncCarriage> get upserts {
  if (_upserts is EqualUnmodifiableListView) return _upserts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_upserts);
}

@override@JsonKey() final  bool reset;

/// Create a copy of ChannelSyncPage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChannelSyncPageCopyWith<_ChannelSyncPage> get copyWith => __$ChannelSyncPageCopyWithImpl<_ChannelSyncPage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChannelSyncPageToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChannelSyncPage&&const DeepCollectionEquality().equals(other.deletedIds, _deletedIds)&&const DeepCollectionEquality().equals(other.upserts, _upserts)&&(identical(other.reset, reset) || other.reset == reset));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_deletedIds),const DeepCollectionEquality().hash(_upserts),reset);
}

@override
String toString() {
    return 'ChannelSyncPage(deletedIds: $deletedIds, upserts: $upserts, reset: $reset)';
}


}

/// @nodoc
abstract mixin class _$ChannelSyncPageCopyWith<$Res> implements $ChannelSyncPageCopyWith<$Res> {
  factory _$ChannelSyncPageCopyWith(_ChannelSyncPage value, $Res Function(_ChannelSyncPage) _then) = __$ChannelSyncPageCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'deleted_ids') List<int> deletedIds, List<SyncCarriage> upserts, bool reset
});




}
/// @nodoc
class __$ChannelSyncPageCopyWithImpl<$Res>
    implements _$ChannelSyncPageCopyWith<$Res> {
  __$ChannelSyncPageCopyWithImpl(this._self, this._then);

  final _ChannelSyncPage _self;
  final $Res Function(_ChannelSyncPage) _then;

/// Create a copy of ChannelSyncPage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? deletedIds = null,Object? upserts = null,Object? reset = null,}) {
  return _then(_ChannelSyncPage(
deletedIds: null == deletedIds ? _self._deletedIds : deletedIds // ignore: cast_nullable_to_non_nullable
as List<int>,upserts: null == upserts ? _self._upserts : upserts // ignore: cast_nullable_to_non_nullable
as List<SyncCarriage>,reset: null == reset ? _self.reset : reset // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
