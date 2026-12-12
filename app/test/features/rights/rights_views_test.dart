import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/core/network/generated/export.dart';
import 'package:madar_sat/features/rights/domain/rights_views.dart';
import 'package:madar_sat/features/rights/presentation/rights_holder_row.dart';
import 'package:madar_sat/l10n/app_localizations.dart';

import '../../fixtures/sample_rights.dart';
import '../../fixtures/sample_satellites.dart';

/// S11's pure parts (FR-061, contracts/app-screens.md "S11"): the package-count wording,
/// a holder row's preview and label, the URL state, S11.3's local search, and S11.4's cards
/// with the primary frequency first.
void main() {
  final l = lookupAppLocalizations(const Locale('ar'));

  group('the package count', () {
    test('reads 1 «باقة», 2 «باقتان», 3–10 «N باقات» and 11+ «N باقة», in Western digits', () {
      expect(l.s11PackageCount(1), 'باقة');
      expect(l.s11PackageCount(2), 'باقتان');
      expect(l.s11PackageCount(3), '3 باقات');
      expect(l.s11PackageCount(10), '10 باقات');
      expect(l.s11PackageCount(11), '11 باقة');
      expect(l.s11PackageCount(25), '25 باقة');
      for (final count in [3, 10, 11, 25]) {
        expect(
          l.s11PackageCount(count),
          isNot(contains(RegExp('[٠-٩]'))),
          reason: 'never Arabic-Indic digits',
        );
      }
    });
  });

  group('a holder row', () {
    test('previews at most 4 competitions and counts the rest as «+N»', () {
      final preview = HolderPreview.of(sampleListedHolder());

      expect(preview.names, [
        'الدوري الإنجليزي الممتاز',
        'الدوري الإسباني',
        'دوري أبطال أوروبا',
        'الدوري الفرنسي',
      ]);
      expect(preview.more, 16);
    });

    test('has no «+N» when the preview is all it holds', () {
      final preview = HolderPreview.of(
        sampleListedHolder(preview: const [premierLeague], competitionsCount: 1),
      );

      expect(preview.more, 0);
    });

    test('reads its name, competitions, «و16 غيرها» and package count as one label', () {
      final holder = sampleListedHolder();

      expect(
        ListedRightsHolderRow.holderLabel(
          l,
          preview: HolderPreview.of(holder),
          name: holder.name,
          packages: l.s11PackageCount(holder.packageCount),
        ),
        'beIN SPORTS، الدوري الإنجليزي الممتاز، الدوري الإسباني، دوري أبطال أوروبا، '
        'الدوري الفرنسي، و16 غيرها، 3 باقات',
      );
    });

    test('leaves out a package count it does not have', () {
      final holder = sampleListedHolder(
        preview: const [laLiga],
        competitionsCount: 1,
        packageCount: 0,
      );

      expect(
        ListedRightsHolderRow.holderLabel(
          l,
          preview: HolderPreview.of(holder),
          name: holder.name,
          packages: null,
        ),
        'beIN SPORTS، الدوري الإسباني',
      );
    });
  });

  group('the URL', () {
    test('keeps the segment as ?by=satellite|competition, satellite by default', () {
      expect(RightsQuery.parse(const {}).by, RightsBy.satellite);
      expect(RightsQuery.parse(const {'by': 'competition'}).by, RightsBy.competition);
      expect(RightsQuery.parse(const {'by': 'nonsense'}).by, RightsBy.satellite);
      expect(const RightsQuery(by: RightsBy.competition).location, '/rights?by=competition');
    });

    test('carries the chosen satellite or competition, and lists its holders', () {
      final satellite = RightsQuery.parse(const {'by': 'satellite', 'satellite_id': '5'});
      final competition = RightsQuery.parse(const {'competition_id': '12'});

      expect(satellite, const RightsQuery.satellite(5));
      expect(satellite.listsHolders, isTrue);
      expect(satellite.location, '/rights?by=satellite&satellite_id=5');
      expect(competition, const RightsQuery.competition(12));
      expect(competition.by, RightsBy.competition);
      expect(competition.location, '/rights?by=competition&competition_id=12');
    });

    test('ignores an id that is not a whole positive number', () {
      for (final bad in ['abc', '-5', '0', '0x10', ' 5', '12345678901']) {
        final query = RightsQuery.parse({'by': 'competition', 'competition_id': bad});
        expect(query.listsHolders, isFalse, reason: bad);
        expect(query.by, RightsBy.competition, reason: bad);
      }
    });
  });

  group('S11.3', () {
    test('finds a competition through hamza, alef maqsura and tashkeel variants', () {
      final all = sampleCompetitions();

      expect(
        filterCompetitions(all, 'الدورى').map((c) => c.id),
        [12, 21],
      );
      expect(filterCompetitions(all, 'ابطال افريقيا').map((c) => c.id), [25]);
      expect(filterCompetitions(all, 'الدَّوري المصري').map((c) => c.id), [12]);
    });

    test('keeps every competition for a blank query, and none for no match', () {
      final all = sampleCompetitions();

      expect(filterCompetitions(all, '  '), all);
      expect(filterCompetitions(all, 'كأس'), isEmpty);
    });
  });

  group('S11.4', () {
    test('draws a card per carriage per satellite, with the primary frequency first', () {
      final cards = carriageCards(sampleHolderDetail());

      expect(cards.map((card) => card.satellite.id), [nilesatRef.id, badrRef.id]);
      for (final card in cards) {
        expect(card.frequencies.map((f) => f.mhz), [11054, 11013, 12245]);
        expect(card.frequencies.first.isPrimary, isTrue);
        expect(card.package, 'beIN Premium');
        expect(card.access, Access.encrypted);
      }
    });

    test('draws no card for a carriage with no tuning, and counts the satellites', () {
      final cards = carriageCards(sampleHolderDetail());

      expect(cards.where((card) => card.carriageId == 5513), isEmpty);
      expect(satelliteCount(cards), 2);
    });
  });
}
