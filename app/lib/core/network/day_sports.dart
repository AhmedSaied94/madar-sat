import 'dart:convert';

import 'generated/models/sport.dart';

/// One entry of `/v1/matches`' `meta.sports`: the matches of [sport] in the requested
/// window, whatever sport was asked for (contracts/public-api.md, research R5).
///
/// The generated client types `meta` as `dynamic`, so the entry is read here, at the one
/// place the envelope is unwrapped. Unknown sports are dropped: an app build that cannot
/// name a sport cannot offer it.
class SportCount {
  const SportCount(this.sport, this.count);

  final Sport sport;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is SportCount && other.sport == sport && other.count == count;

  @override
  int get hashCode => Object.hash(sport, count);

  @override
  String toString() => 'SportCount(${sport.json}, $count)';
}

/// Reads and stores a day's `meta.sports`.
abstract final class DaySportsCodec {
  /// The entries of an envelope's `meta`, or null when it carries no `sports` (a server
  /// from before D7).
  static List<SportCount>? fromMeta(Object? meta) {
    if (meta is! Map) return null;
    final sports = meta['sports'];
    if (sports is! List) return null;
    return _entries(sports);
  }

  /// The JSON a day's entries are cached as.
  static String encode(List<SportCount> sports) => jsonEncode([
    for (final entry in sports) {'sport': entry.sport.json, 'count': entry.count},
  ]);

  /// The cached entries back; anything unreadable is no entries, so the switcher hides.
  static List<SportCount> decode(String? body) {
    if (body == null) return const [];
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return const [];
    }
    return decoded is List ? _entries(decoded) : const [];
  }

  static List<SportCount> _entries(List<Object?> items) => [
    for (final item in items)
      if (item is Map)
        if ((Sport.fromJson(item['sport'] as String? ?? ''), item['count'])
            case (final sport, final int count) when sport != Sport.$unknown && count >= 0)
          SportCount(sport, count),
  ];
}
