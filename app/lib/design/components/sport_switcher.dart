import 'package:flutter/material.dart';

import '../../core/network/day_sports.dart';
import '../../core/network/generated/models/sport.dart';
import '../../core/theme/madar_tokens.dart';
import '../../l10n/app_localizations.dart';
import 'filter_chip_row.dart';

/// S13's sport switcher on S2 (Chip README, PB S2 "Sport switcher"): one chip per sport the
/// day has, football first, each with its glyph, its Arabic name and its count. Single
/// select, one row that scrolls sideways and never wraps.
///
/// A count of zero is not drawn. Each chip reads «كرة السلة، 9 مباريات» and says whether it
/// is selected. The screen decides when the switcher shows (only when another sport has
/// matches) and keeps football the default.
class SportSwitcher extends StatelessWidget {
  const SportSwitcher({
    super.key,
    required this.sports,
    required this.selected,
    required this.onSelected,
  });

  /// The chips, in order, with their counts.
  final List<SportCount> sports;
  final Sport selected;

  /// Null draws every chip disabled.
  final ValueChanged<Sport>? onSelected;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // The row is one group, «الرياضة», so a screen reader hears what the chips choose.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l.s13SwitcherLabel,
      child: _chips(l),
    );
  }

  Widget _chips(AppLocalizations l) {
    final onSelected = this.onSelected;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: MadarSpace.s4,
        vertical: MadarSpace.s1,
      ),
      child: Row(
        children: [
          for (final (index, entry) in sports.indexed) ...[
            if (index != 0) const SizedBox(width: MadarSpace.s2),
            MadarChip(
              label: sportName(l, entry.sport),
              icon: sportIcon(entry.sport),
              count: entry.count,
              selected: entry.sport == selected,
              semanticLabel: [
                sportName(l, entry.sport),
                l.s13MatchCount(entry.count),
              ].join(l.listSeparator),
              onTap: onSelected == null ? null : () => onSelected(entry.sport),
            ),
          ],
        ],
      ),
    );
  }

  /// The product doc's names: كرة القدم, كرة السلة, كرة اليد, الكرة الطائرة, التنس.
  static String sportName(AppLocalizations l, Sport sport) => switch (sport) {
    Sport.football || Sport.$unknown => l.sportFootball,
    Sport.basketball => l.sportBasketball,
    Sport.handball => l.sportHandball,
    Sport.volleyball => l.sportVolleyball,
    Sport.tennis => l.sportTennis,
  };

  /// Material glyphs, never an emoji (constitution IV).
  static IconData sportIcon(Sport sport) => switch (sport) {
    Sport.football || Sport.$unknown => Icons.sports_soccer,
    Sport.basketball => Icons.sports_basketball,
    Sport.handball => Icons.sports_handball,
    Sport.volleyball => Icons.sports_volleyball,
    Sport.tennis => Icons.sports_tennis,
  };
}
