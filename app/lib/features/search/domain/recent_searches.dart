import 'dart:convert';

import '../../frequencies/domain/search_normalize.dart';

/// S14's recent searches (FR-060, research R11): at most [cap], newest first, kept only on
/// the device under `app_settings` `search.recent`.
///
/// A query counts as a repeat when it folds to the same text, so «الأهلي» and «الاهلي» are
/// one entry, spelled as it was typed last.
abstract final class RecentSearches {
  static const int cap = 10;

  /// The shortest query S14 sends, after folding.
  static const int minLength = 2;

  /// [query] put first. A query under [minLength] letters after folding is not kept.
  static List<String> add(List<String> current, String query) {
    final text = query.trim();
    final key = normalizeSearch(text);
    if (key.length < minLength) return current;
    return [
      text,
      for (final kept in current)
        if (normalizeSearch(kept) != key) kept,
    ].take(cap).toList(growable: false);
  }

  static List<String> remove(List<String> current, String query) =>
      [for (final kept in current) if (kept != query) kept];

  static String encode(List<String> list) => jsonEncode(list);

  /// The stored list back. Anything unreadable is an empty list, like every setting.
  static List<String> decode(String? stored) {
    if (stored == null) return const [];
    final Object? decoded;
    try {
      decoded = jsonDecode(stored);
    } on FormatException {
      return const [];
    }
    if (decoded is! List) return const [];
    return [
      for (final item in decoded)
        if (item is String && item.trim().isNotEmpty) item,
    ].take(cap).toList(growable: false);
  }
}
