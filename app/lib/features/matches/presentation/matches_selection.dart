import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/network/generated/models/sport.dart';
import '../domain/matches_day.dart';

part 'matches_selection.g.dart';

/// What the user has picked on S2: a day among the kept days, a chip, and a sport.
class MatchesSelection {
  const MatchesSelection({
    required this.dayIndex,
    required this.filter,
    this.sport = Sport.football,
  });

  /// An index into the kept days (`matchesWindowProvider`).
  final int dayIndex;
  final MatchesFilter filter;

  /// S13's switcher (D7). Football is the default every launch, and the choice is never
  /// stored; a day that does not offer it is listed in football (`DaySports.effective`).
  final Sport sport;

  MatchesSelection copyWith({int? dayIndex, MatchesFilter? filter, Sport? sport}) =>
      MatchesSelection(
        dayIndex: dayIndex ?? this.dayIndex,
        filter: filter ?? this.filter,
        sport: sport ?? this.sport,
      );
}

/// Lives as long as the screen does: leaving S2 for a root tab starts again on today.
@Riverpod(name: 'matchesSelectionProvider')
class MatchesSelectionNotifier extends _$MatchesSelectionNotifier {
  @override
  MatchesSelection build() =>
      const MatchesSelection(dayIndex: MatchesDays.todayIndex, filter: MatchesFilter.all);

  void selectSport(Sport sport) {
    if (sport != state.sport) state = state.copyWith(sport: sport);
  }

  void selectDay(int index) {
    if (index != state.dayIndex) state = state.copyWith(dayIndex: index);
  }

  void selectFilter(MatchesFilter filter) {
    if (filter != state.filter) state = state.copyWith(filter: filter);
  }
}
