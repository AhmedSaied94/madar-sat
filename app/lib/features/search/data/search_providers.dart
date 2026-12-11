import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/db/database_provider.dart';
import '../../../core/network/generated/models/commentator_detail.dart';
import '../../../core/network/swr_providers.dart';
import '../../../core/network/swr_repository.dart';
import '../../../core/settings/app_settings.dart';
import '../../frequencies/domain/search_normalize.dart';
import '../domain/recent_searches.dart';
import '../domain/search_results.dart';
import 'search_api.dart';

part 'search_providers.g.dart';

/// S14's `/v1/search` through the generated client. Tests override it with a fake.
@Riverpod(keepAlive: true)
SearchApi searchApi(Ref ref) => GeneratedSearchApi(ref.watch(swrRepositoryProvider));

/// One query's answer. Results are an online feature and never stored in drift
/// (contracts/app-screens.md "Caching"), like S1.2's team search. No automatic retry: the
/// error state carries «إعادة المحاولة».
@Riverpod(retry: _never)
Future<SearchAnswer> searchResults(Ref ref, String query) =>
    ref.watch(searchApiProvider).search(query);

/// What S14 sends: the field's text once it has stood for 300 ms and folds to at least 2
/// letters, otherwise nothing (`''`).
///
/// The debounce lives here, not in the widget, so the field only reports key presses.
/// [initial] is the route's `?q=`, which is sent at once.
@riverpod
class SearchQuery extends _$SearchQuery {
  static const Duration debounce = Duration(milliseconds: 300);

  Timer? _pending;

  @override
  String build(String? initial) {
    ref.onDispose(() => _pending?.cancel());
    return sendable(initial ?? '');
  }

  /// A key press. Emptying the field shows the recent searches at once; anything else waits
  /// for the typing to stop.
  void type(String text) {
    _pending?.cancel();
    final next = sendable(text);
    if (next.isEmpty) {
      state = '';
      return;
    }
    _pending = Timer(debounce, () => state = next);
  }

  /// The keyboard's search key or a recent search: sent now.
  void submit(String text) {
    _pending?.cancel();
    state = sendable(text);
  }

  /// [text] trimmed when it folds to at least [RecentSearches.minLength] letters, else `''`
  /// (FR-060: nothing goes out under 2 characters after normalizing).
  static String sendable(String text) {
    final trimmed = text.trim();
    return normalizeSearch(trimmed).length >= RecentSearches.minLength ? trimmed : '';
  }
}

/// S14's recent searches, kept in `app_settings` `search.recent` (research R11). They never
/// leave the device.
@riverpod
class RecentSearchList extends _$RecentSearchList {
  @override
  Future<List<String>> build() async => RecentSearches.decode(
        await ref.watch(appDatabaseProvider).readSetting(SettingsKeys.searchRecent),
      );

  /// A query the person submitted or opened a result of: first, once.
  Future<void> add(String query) => _update((list) => RecentSearches.add(list, query));

  Future<void> remove(String query) => _update((list) => RecentSearches.remove(list, query));

  Future<void> clear() => _update((_) => const []);

  /// Reads the stored list, not the state: a write right after the screen opens must not
  /// lose what an earlier session kept.
  Future<void> _update(List<String> Function(List<String>) change) async {
    final database = ref.read(appDatabaseProvider);
    final next = change(
      RecentSearches.decode(await database.readSetting(SettingsKeys.searchRecent)),
    );
    await database.writeSetting(
      SettingsKeys.searchRecent,
      next.isEmpty ? null : RecentSearches.encode(next),
    );
    if (!ref.mounted) return;
    state = AsyncData(next);
  }
}

/// `GET /v1/commentators/{id}` for S14's commentator sheet, stale-while-revalidate under
/// `commentator:<id>` (research R12).
@Riverpod(retry: _never)
Stream<SwrSnapshot<CommentatorDetail>> commentatorDetail(Ref ref, int commentatorId) =>
    ref.watch(swrRepositoryProvider).watchCommentatorDetail(commentatorId);

Duration? _never(int retryCount, Object error) => null;
