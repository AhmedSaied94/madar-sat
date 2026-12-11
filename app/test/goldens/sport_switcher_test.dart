import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/core/network/day_sports.dart';
import 'package:madar_sat/core/network/generated/models/sport.dart';
import 'package:madar_sat/core/theme/madar_tokens.dart';
import 'package:madar_sat/design/components/sport_switcher.dart';

import 'golden_harness.dart';

const _day = [
  SportCount(Sport.football, 85),
  SportCount(Sport.basketball, 9),
  SportCount(Sport.handball, 3),
  SportCount(Sport.volleyball, 2),
  SportCount(Sport.tennis, 12),
];

/// S13's `SportSwitcher` (Chip README, contracts/app-screens.md "Tests"): football
/// selected with every sport and its count; another sport selected; football at zero, its
/// count not drawn; and the disabled row. RTL, both themes, 1.0 and 1.3.
void main() {
  testWidgets('SportSwitcher golden variants', (tester) async {
    await goldenVariants(
      tester,
      'sport_switcher',
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SportSwitcher(sports: _day, selected: Sport.football, onSelected: (_) {}),
          const SizedBox(height: MadarSpace.s3),
          SportSwitcher(sports: _day, selected: Sport.basketball, onSelected: (_) {}),
          const SizedBox(height: MadarSpace.s3),
          SportSwitcher(
            sports: const [SportCount(Sport.football, 0), SportCount(Sport.volleyball, 4)],
            selected: Sport.volleyball,
            onSelected: (_) {},
          ),
          const SizedBox(height: MadarSpace.s3),
          const SportSwitcher(
            sports: [SportCount(Sport.football, 85), SportCount(Sport.basketball, 9)],
            selected: Sport.football,
            onSelected: null,
          ),
        ],
      ),
    );
  });
}
