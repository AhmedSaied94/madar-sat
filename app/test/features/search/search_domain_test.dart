import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/features/frequencies/domain/search_normalize.dart';
import 'package:madar_sat/features/search/domain/recent_searches.dart';
import 'package:madar_sat/features/search/domain/search_results.dart';

/// S14's pure parts (FR-060, contracts/app-screens.md): the groups and their order, where
/// a row highlights the match, and the recent searches kept on the device.
void main() {
  group('grouping', () {
    SearchRow row(int id, String name) => SearchRow(id: id, name: name);

    test('groups come in the order فرق · بطولات · قنوات · أقمار · معلقون', () {
      final answer = SearchAnswer(
        commentators: [row(1, 'عصام الشوالي')],
        satellites: [row(2, 'نايل سات')],
        channels: [row(3, 'beIN SPORTS 1')],
        competitions: [row(4, 'الدوري المصري')],
        teams: [row(5, 'الأهلي')],
      );

      expect(
        [for (final group in answer.groups) group.kind],
        [
          SearchKind.team,
          SearchKind.competition,
          SearchKind.channel,
          SearchKind.satellite,
          SearchKind.commentator,
        ],
      );
      expect(answer.groups.first.rows.single.id, 5);
      expect(answer.isEmpty, isFalse);
    });

    test('empty groups are hidden, and an answer with none is empty', () {
      final answer = SearchAnswer(channels: [row(3, 'ON Sport')]);

      expect([for (final group in answer.groups) group.kind], [SearchKind.channel]);
      expect(const SearchAnswer().groups, isEmpty);
      expect(const SearchAnswer().isEmpty, isTrue);
    });

    test('a group keeps the server order of its rows', () {
      final answer = SearchAnswer(teams: [row(9, 'الأهلي'), row(3, 'الأهلي طرابلس')]);

      expect([for (final r in answer.groups.single.rows) r.id], [9, 3]);
    });

    test('each kind names its follow target, and a satellite has none', () {
      expect(SearchKind.team.wireName, 'team');
      expect(SearchKind.commentator.wireName, 'commentator');
      expect(SearchKind.values.map((kind) => kind.wireName), [
        'team',
        'competition',
        'channel',
        'satellite',
        'commentator',
      ]);
    });
  });

  group('the highlight index map', () {
    String marked(String display, String query) {
      final ranges = highlightRanges(display, query);
      final out = StringBuffer();
      var at = 0;
      for (final range in ranges) {
        out
          ..write(display.substring(at, range.start))
          ..write('[')
          ..write(display.substring(range.start, range.end))
          ..write(']');
        at = range.end;
      }
      out.write(display.substring(at));
      return out.toString();
    }

    test('maps every normalized character back to the display character it came from', () {
      final mapped = normalizeSearchMapped('الأهلي');
      expect(mapped.text, 'الاهلي');
      expect(mapped.start, [0, 1, 2, 3, 4, 5]);
      expect(mapped.end, [1, 2, 3, 4, 5, 6]);
    });

    test('hamza forms: «الاهلي» highlights «الأهلي»', () {
      expect(marked('البنك الأهلي', 'الاهلي'), 'البنك [الأهلي]');
      expect(marked('الأهلي طرابلس', 'اهلي'), 'ال[أهلي] طرابلس');
    });

    test('tashkeel inside the match stays inside the highlight', () {
      expect(marked('الأَهْلِي', 'الاهلي'), '[الأَهْلِي]');
    });

    test('tatweel inside the match stays inside the highlight', () {
      expect(marked('الأهـــلي', 'الاهلي'), '[الأهـــلي]');
    });

    test('ta marbuta and alif maqsura match their plain forms', () {
      expect(marked('قناة الرياضية', 'قناه'), '[قناة] الرياضية');
      expect(marked('مصطفى', 'مصطفي'), '[مصطفى]');
    });

    test('Latin case and punctuation: «bein sports» highlights «beIN-SPORTS»', () {
      expect(marked('beIN-SPORTS 1', 'bein sports'), '[beIN-SPORTS] 1');
    });

    test('each word is highlighted when the whole query is not found together', () {
      expect(marked('الأهلي السعودي جدة', 'اهلي جدة'), 'ال[أهلي] السعودي [جدة]');
    });

    test('no match, an empty query or a one-letter word highlights nothing', () {
      expect(highlightRanges('الزمالك', 'الزملك'), isEmpty);
      expect(highlightRanges('الزمالك', ''), isEmpty);
      expect(highlightRanges('الزمالك', 'ا'), isEmpty);
    });

    test('normalizeSearch is the mapped text, so both sides fold the same way', () {
      for (final text in ['  7.0W!  ', 'Café', '١١٨٤٣', 'الأَهْلِي', 'Straße', 'beIN—SPORTS']) {
        expect(normalizeSearchMapped(text).text, normalizeSearch(text), reason: text);
      }
    });
  });

  group('recent searches', () {
    test('newest first, at most 10', () {
      var list = const <String>[];
      for (var i = 1; i <= 12; i++) {
        list = RecentSearches.add(list, 'بحث $i');
      }

      expect(list, hasLength(10));
      expect(list.first, 'بحث 12');
      expect(list.last, 'بحث 3');
    });

    test('a repeat moves to the top once, spelled as typed last', () {
      var list = RecentSearches.add(const [], 'الأهلي');
      list = RecentSearches.add(list, 'الزمالك');
      list = RecentSearches.add(list, 'الاهلي');

      expect(list, ['الاهلي', 'الزمالك']);
    });

    test('the text is trimmed, and a query under 2 letters is not kept', () {
      expect(RecentSearches.add(const [], '  الزمالك  '), ['الزمالك']);
      expect(RecentSearches.add(const [], 'ا'), isEmpty);
      expect(RecentSearches.add(const [], ' ، '), isEmpty);
    });

    test('remove takes one out and leaves the order', () {
      final list = RecentSearches.remove(['ج', 'ب ب', 'أ أ'], 'ب ب');
      expect(list, ['ج', 'أ أ']);
    });

    test('encode and decode round-trip, and anything unreadable is an empty list', () {
      final list = ['الأهلي', 'beIN'];
      expect(RecentSearches.decode(RecentSearches.encode(list)), list);
      expect(RecentSearches.decode('not json'), isEmpty);
      expect(RecentSearches.decode('{"a":1}'), isEmpty);
      expect(RecentSearches.decode('[1, "الأهلي", null]'), ['الأهلي']);
      expect(RecentSearches.decode(null), isEmpty);
    });

    test('decode keeps at most 10, even from a hand-edited row', () {
      final many = [for (var i = 0; i < 15; i++) 'بحث $i'];
      expect(RecentSearches.decode(RecentSearches.encode(many)), hasLength(10));
    });
  });
}
