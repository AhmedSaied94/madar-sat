import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/segmented.dart';
import '../../../design/components/top_bar.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/rights_views.dart';
import 'rights_choices.dart';
import 'rights_holders_page.dart';

/// `/rights`'s screen for a route's query: once a satellite or a competition is chosen, its
/// holders; otherwise S11.1 on the segment the URL names.
Widget rightsScreen(Map<String, String> query) {
  final parsed = RightsQuery.parse(query);
  return parsed.listsHolders ? RightsHoldersPage(query: parsed) : RightsPage(by: parsed.by);
}

/// S11.1 Broadcast rights (FR-061, contracts/app-screens.md "S11"): «حسب القمر» lists the
/// satellites (S11.2) and «حسب البطولة» the competitions (S11.3).
///
/// The segment lives in the URL (`?by=satellite|competition`): switching replaces the route
/// in place, so the page keeps its state and back still leaves S11.
class RightsPage extends StatelessWidget {
  const RightsPage({super.key, required this.by});

  final RightsBy by;

  void _choose(BuildContext context, RightsBy next) {
    if (next == by) return;
    context.replace(RightsQuery(by: next).location);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MadarTopBar.detail(
              title: l.s11Title,
              // A deep link has nothing under it: back goes to S16, where S11 is reached.
              onBack: () => context.canPop() ? context.pop() : context.go('/more'),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s4),
              child: Segmented<RightsBy>(
                options: [
                  SegmentedOption(
                    value: RightsBy.satellite,
                    label: l.s11BySatellite,
                    icon: Icons.satellite_alt_outlined,
                  ),
                  SegmentedOption(
                    value: RightsBy.competition,
                    label: l.s11ByCompetition,
                    icon: Icons.emoji_events_outlined,
                  ),
                ],
                selected: by,
                onChanged: (next) => _choose(context, next),
              ),
            ),
            Expanded(
              child: switch (by) {
                RightsBy.satellite => const SatelliteChoices(),
                RightsBy.competition => const CompetitionChoices(),
              },
            ),
          ],
        ),
      ),
    );
  }
}
