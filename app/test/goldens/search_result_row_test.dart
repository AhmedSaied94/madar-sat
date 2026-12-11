import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/design/components/list_row.dart';
import 'package:madar_sat/features/search/domain/search_results.dart';
import 'package:madar_sat/features/search/presentation/search_result_row.dart';

import 'golden_harness.dart';

/// S14's result row (contracts/app-screens.md "Tests"): the highlight mapped back through
/// the hamza, a followed and an unfollowed star, a Latin channel name as an LTR island, a
/// satellite in «أقماري» with its Latin subtitle, and a commentator. RTL, both themes, 1.0
/// and 1.3.
void main() {
  testWidgets('SearchResultRow golden variants', (tester) async {
    await goldenVariants(
      tester,
      'search_result_row',
      (context) => MadarListGroup(
        children: [
          SearchResultRow(
            kind: SearchKind.team,
            row: const SearchRow(id: 5, name: 'الأهلي', subtitle: 'الدوري المصري الممتاز'),
            query: 'الاهلي',
            selected: true,
            onOpen: () {},
            onToggle: () {},
          ),
          SearchResultRow(
            kind: SearchKind.team,
            row: const SearchRow(id: 6, name: 'البنك الأهلي', subtitle: 'الدوري المصري الممتاز'),
            query: 'الاهلي',
            selected: false,
            onOpen: () {},
            onToggle: () {},
          ),
          SearchResultRow(
            kind: SearchKind.channel,
            row: const SearchRow(id: 3, name: 'Al Ahly TV', subtitle: 'نايل سات'),
            query: 'ahly',
            selected: false,
            onOpen: () {},
            onToggle: () {},
          ),
          SearchResultRow(
            kind: SearchKind.satellite,
            row: const SearchRow(id: 2, name: 'نايل سات', subtitle: 'Nilesat 7.0W'),
            query: 'نايل',
            selected: true,
            onOpen: () {},
            onToggle: () {},
          ),
          SearchResultRow(
            kind: SearchKind.commentator,
            row: const SearchRow(id: 9, name: 'عصام الشوالي'),
            query: 'الشوالى',
            selected: false,
            onOpen: () {},
            onToggle: () {},
          ),
        ],
      ),
    );
  });
}
