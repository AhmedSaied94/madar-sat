import '../../../core/network/day_sports.dart';
import '../../../core/network/generated/models/sport.dart';

export '../../../core/network/day_sports.dart' show SportCount;

/// S13 on S2 (FR-062, contracts/app-screens.md): which sports the switcher offers for a
/// day, and which sport the day is shown in.
abstract final class DaySports {
  /// The switcher shows only when another sport than football has matches that day.
  static bool showsSwitcher(List<SportCount> sports) =>
      sports.any((entry) => entry.sport != Sport.football && entry.count > 0);

  /// The chips: football first (the default, even at 0), then every other sport with
  /// matches, in the product doc's order (كرة القدم, كرة السلة, كرة اليد, الكرة الطائرة,
  /// التنس). Empty when the switcher does not show.
  static List<SportCount> chips(List<SportCount> sports) {
    if (!showsSwitcher(sports)) return const [];
    final counts = {for (final entry in sports) entry.sport: entry.count};
    return [
      SportCount(Sport.football, counts[Sport.football] ?? 0),
      for (final sport in Sport.$valuesDefined)
        if (sport != Sport.football)
          if (counts[sport] case final count? when count > 0) SportCount(sport, count),
    ];
  }

  /// The sport a day is listed in: the chosen one while the day offers it, football
  /// otherwise, so a day with football only never strands the list on another sport.
  static Sport effective(Sport chosen, List<SportCount> sports) =>
      chips(sports).any((entry) => entry.sport == chosen) ? chosen : Sport.football;
}
