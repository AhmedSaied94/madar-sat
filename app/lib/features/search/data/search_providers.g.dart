// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// S14's `/v1/search`. Tests override it with a fake; T071 points it at the generated
/// client.

@ProviderFor(searchApi)
final searchApiProvider = SearchApiProvider._();

/// S14's `/v1/search`. Tests override it with a fake; T071 points it at the generated
/// client.

final class SearchApiProvider
    extends $FunctionalProvider<SearchApi, SearchApi, SearchApi>
    with $Provider<SearchApi> {
  /// S14's `/v1/search`. Tests override it with a fake; T071 points it at the generated
  /// client.
  SearchApiProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchApiProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchApiHash();

  @$internal
  @override
  $ProviderElement<SearchApi> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SearchApi create(Ref ref) {
    return searchApi(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SearchApi value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SearchApi>(value),
    );
  }
}

String _$searchApiHash() => r'4ea1598583f22eb5246201ed7fc345a48dbf7179';

/// One query's answer. Results are an online feature and never stored in drift
/// (contracts/app-screens.md "Caching"), like S1.2's team search. No automatic retry: the
/// error state carries «إعادة المحاولة».

@ProviderFor(searchResults)
final searchResultsProvider = SearchResultsFamily._();

/// One query's answer. Results are an online feature and never stored in drift
/// (contracts/app-screens.md "Caching"), like S1.2's team search. No automatic retry: the
/// error state carries «إعادة المحاولة».

final class SearchResultsProvider
    extends
        $FunctionalProvider<
          AsyncValue<SearchAnswer>,
          SearchAnswer,
          FutureOr<SearchAnswer>
        >
    with $FutureModifier<SearchAnswer>, $FutureProvider<SearchAnswer> {
  /// One query's answer. Results are an online feature and never stored in drift
  /// (contracts/app-screens.md "Caching"), like S1.2's team search. No automatic retry: the
  /// error state carries «إعادة المحاولة».
  SearchResultsProvider._({
    required SearchResultsFamily super.from,
    required String super.argument,
  }) : super(
         retry: _never,
         name: r'searchResultsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$searchResultsHash();

  @override
  String toString() {
    return r'searchResultsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<SearchAnswer> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<SearchAnswer> create(Ref ref) {
    final argument = this.argument as String;
    return searchResults(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is SearchResultsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$searchResultsHash() => r'dfe3485f08b307f527975ffd9dce3b682a25c6b0';

/// One query's answer. Results are an online feature and never stored in drift
/// (contracts/app-screens.md "Caching"), like S1.2's team search. No automatic retry: the
/// error state carries «إعادة المحاولة».

final class SearchResultsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<SearchAnswer>, String> {
  SearchResultsFamily._()
    : super(
        retry: _never,
        name: r'searchResultsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// One query's answer. Results are an online feature and never stored in drift
  /// (contracts/app-screens.md "Caching"), like S1.2's team search. No automatic retry: the
  /// error state carries «إعادة المحاولة».

  SearchResultsProvider call(String query) =>
      SearchResultsProvider._(argument: query, from: this);

  @override
  String toString() => r'searchResultsProvider';
}

/// What S14 sends: the field's text once it has stood for 300 ms and folds to at least 2
/// letters, otherwise nothing (`''`).
///
/// The debounce lives here, not in the widget, so the field only reports key presses.
/// [initial] is the route's `?q=`, which is sent at once.

@ProviderFor(SearchQuery)
final searchQueryProvider = SearchQueryFamily._();

/// What S14 sends: the field's text once it has stood for 300 ms and folds to at least 2
/// letters, otherwise nothing (`''`).
///
/// The debounce lives here, not in the widget, so the field only reports key presses.
/// [initial] is the route's `?q=`, which is sent at once.
final class SearchQueryProvider extends $NotifierProvider<SearchQuery, String> {
  /// What S14 sends: the field's text once it has stood for 300 ms and folds to at least 2
  /// letters, otherwise nothing (`''`).
  ///
  /// The debounce lives here, not in the widget, so the field only reports key presses.
  /// [initial] is the route's `?q=`, which is sent at once.
  SearchQueryProvider._({
    required SearchQueryFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'searchQueryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$searchQueryHash();

  @override
  String toString() {
    return r'searchQueryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  SearchQuery create() => SearchQuery();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SearchQueryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$searchQueryHash() => r'b61a2e00a77e4fc536301d0d8e67cb14f1a4bac2';

/// What S14 sends: the field's text once it has stood for 300 ms and folds to at least 2
/// letters, otherwise nothing (`''`).
///
/// The debounce lives here, not in the widget, so the field only reports key presses.
/// [initial] is the route's `?q=`, which is sent at once.

final class SearchQueryFamily extends $Family
    with $ClassFamilyOverride<SearchQuery, String, String, String, String?> {
  SearchQueryFamily._()
    : super(
        retry: null,
        name: r'searchQueryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// What S14 sends: the field's text once it has stood for 300 ms and folds to at least 2
  /// letters, otherwise nothing (`''`).
  ///
  /// The debounce lives here, not in the widget, so the field only reports key presses.
  /// [initial] is the route's `?q=`, which is sent at once.

  SearchQueryProvider call(String? initial) =>
      SearchQueryProvider._(argument: initial, from: this);

  @override
  String toString() => r'searchQueryProvider';
}

/// What S14 sends: the field's text once it has stood for 300 ms and folds to at least 2
/// letters, otherwise nothing (`''`).
///
/// The debounce lives here, not in the widget, so the field only reports key presses.
/// [initial] is the route's `?q=`, which is sent at once.

abstract class _$SearchQuery extends $Notifier<String> {
  late final _$args = ref.$arg as String?;
  String? get initial => _$args;

  String build(String? initial);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String, String>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String, String>,
              String,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// S14's recent searches, kept in `app_settings` `search.recent` (research R11). They never
/// leave the device.

@ProviderFor(RecentSearchList)
final recentSearchListProvider = RecentSearchListProvider._();

/// S14's recent searches, kept in `app_settings` `search.recent` (research R11). They never
/// leave the device.
final class RecentSearchListProvider
    extends $AsyncNotifierProvider<RecentSearchList, List<String>> {
  /// S14's recent searches, kept in `app_settings` `search.recent` (research R11). They never
  /// leave the device.
  RecentSearchListProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'recentSearchListProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$recentSearchListHash();

  @$internal
  @override
  RecentSearchList create() => RecentSearchList();
}

String _$recentSearchListHash() => r'99d9d6af9b533669dd9f5a5c3dc7073f0622f2cf';

/// S14's recent searches, kept in `app_settings` `search.recent` (research R11). They never
/// leave the device.

abstract class _$RecentSearchList extends $AsyncNotifier<List<String>> {
  FutureOr<List<String>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<String>>, List<String>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<String>>, List<String>>,
              AsyncValue<List<String>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// `GET /v1/commentators/{id}` for S14's commentator sheet, stale-while-revalidate under
/// `commentator:<id>` (research R12).

@ProviderFor(commentatorDetail)
final commentatorDetailProvider = CommentatorDetailFamily._();

/// `GET /v1/commentators/{id}` for S14's commentator sheet, stale-while-revalidate under
/// `commentator:<id>` (research R12).

final class CommentatorDetailProvider
    extends
        $FunctionalProvider<
          AsyncValue<SwrSnapshot<CommentatorDetail>>,
          SwrSnapshot<CommentatorDetail>,
          Stream<SwrSnapshot<CommentatorDetail>>
        >
    with
        $FutureModifier<SwrSnapshot<CommentatorDetail>>,
        $StreamProvider<SwrSnapshot<CommentatorDetail>> {
  /// `GET /v1/commentators/{id}` for S14's commentator sheet, stale-while-revalidate under
  /// `commentator:<id>` (research R12).
  CommentatorDetailProvider._({
    required CommentatorDetailFamily super.from,
    required int super.argument,
  }) : super(
         retry: _never,
         name: r'commentatorDetailProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$commentatorDetailHash();

  @override
  String toString() {
    return r'commentatorDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<SwrSnapshot<CommentatorDetail>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<SwrSnapshot<CommentatorDetail>> create(Ref ref) {
    final argument = this.argument as int;
    return commentatorDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CommentatorDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$commentatorDetailHash() => r'7b09b42e31715998480006aee3b66acb08652ffa';

/// `GET /v1/commentators/{id}` for S14's commentator sheet, stale-while-revalidate under
/// `commentator:<id>` (research R12).

final class CommentatorDetailFamily extends $Family
    with
        $FunctionalFamilyOverride<Stream<SwrSnapshot<CommentatorDetail>>, int> {
  CommentatorDetailFamily._()
    : super(
        retry: _never,
        name: r'commentatorDetailProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// `GET /v1/commentators/{id}` for S14's commentator sheet, stale-while-revalidate under
  /// `commentator:<id>` (research R12).

  CommentatorDetailProvider call(int commentatorId) =>
      CommentatorDetailProvider._(argument: commentatorId, from: this);

  @override
  String toString() => r'commentatorDetailProvider';
}
