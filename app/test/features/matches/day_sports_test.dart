import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/network/day_sports.dart';
import 'package:madar_sat/core/network/generated/models/sport.dart';
import 'package:madar_sat/features/matches/domain/day_sports.dart';

import '../../fixtures/sample_models.dart';

/// T077 (FR-062, S13): what S2's switcher offers for a day, how `meta.sports` is read and
/// kept, and the drift windows a sport other than football lives under.
void main() {
  group('DaySports', () {
    test('football alone, or nothing, shows no switcher', () {
      expect(DaySports.chips(const []), isEmpty);
      expect(DaySports.chips(const [SportCount(Sport.football, 12)]), isEmpty);
      // Another sport with no matches does not count.
      expect(
        DaySports.chips(const [SportCount(Sport.football, 12), SportCount(Sport.tennis, 0)]),
        isEmpty,
      );
    });

    test('another sport with matches shows football first, then the others in PB order', () {
      final chips = DaySports.chips(const [
        SportCount(Sport.tennis, 2),
        SportCount(Sport.basketball, 9),
        SportCount(Sport.football, 85),
        SportCount(Sport.handball, 0),
      ]);

      expect(chips, const [
        SportCount(Sport.football, 85),
        SportCount(Sport.basketball, 9),
        SportCount(Sport.tennis, 2),
      ]);
    });

    test('football stays the first chip even with no football that day', () {
      expect(DaySports.chips(const [SportCount(Sport.volleyball, 4)]), const [
        SportCount(Sport.football, 0),
        SportCount(Sport.volleyball, 4),
      ]);
    });

    test('a day lists the chosen sport only while it offers it', () {
      const both = [SportCount(Sport.football, 3), SportCount(Sport.basketball, 2)];
      expect(DaySports.effective(Sport.basketball, both), Sport.basketball);
      expect(DaySports.effective(Sport.handball, both), Sport.football);
      expect(
        DaySports.effective(Sport.basketball, const [SportCount(Sport.football, 3)]),
        Sport.football,
      );
    });
  });

  group('DaySportsCodec', () {
    test('reads meta.sports and drops sports this build cannot name', () {
      expect(
        DaySportsCodec.fromMeta(const {
          'sports': [
            {'sport': 'football', 'count': 85},
            {'sport': 'basketball', 'count': 9},
            {'sport': 'cricket', 'count': 4},
            {'sport': 'tennis', 'count': -1},
            {'sport': 'handball'},
          ],
        }),
        const [SportCount(Sport.football, 85), SportCount(Sport.basketball, 9)],
      );
    });

    test('a meta without sports (a server from before D7) is null', () {
      expect(DaySportsCodec.fromMeta(const <String, Object?>{}), isNull);
      expect(DaySportsCodec.fromMeta(null), isNull);
      expect(DaySportsCodec.fromMeta(const {'sports': 'football'}), isNull);
    });

    test('encode and decode round-trip; anything unreadable is no sports', () {
      const sports = [SportCount(Sport.football, 1), SportCount(Sport.volleyball, 6)];
      expect(DaySportsCodec.decode(DaySportsCodec.encode(sports)), sports);
      expect(DaySportsCodec.decode(null), isEmpty);
      expect(DaySportsCodec.decode('not json'), isEmpty);
      expect(DaySportsCodec.decode('{"sport": "football"}'), isEmpty);
    });
  });

  group('MatchWindowKeys', () {
    final day = DateTime(2026, 10, 28);

    test('football keeps the keys it had before D7', () {
      expect(MatchWindowKeys.of(day), '2026-10-28');
      expect(MatchWindowKeys.of(day, ranking: '1,4'), '2026-10-28|1,4');
    });

    test('another sport adds |sport=<s> before the ranking', () {
      expect(MatchWindowKeys.of(day, sport: Sport.basketball), '2026-10-28|sport=basketball');
      expect(
        MatchWindowKeys.of(day, sport: Sport.tennis, ranking: '1,4'),
        '2026-10-28|sport=tennis|1,4',
      );
    });
  });

  group('a day per sport in drift', () {
    late AppDatabase database;
    final day = DateTime(2026, 10, 28);
    final fetchedAt = DateTime.utc(2026, 10, 28, 12);

    setUp(() => database = AppDatabase(NativeDatabase.memory(), now: () => fetchedAt));
    tearDown(() => database.close());

    final football = sampleMatch(id: 1, kickoff: DateTime(2026, 10, 28, 21).toUtc());
    final basketball = sampleMatch(
      id: 2,
      sport: Sport.basketball,
      kickoff: DateTime(2026, 10, 28, 19).toUtc(),
    );

    test('each sport reads and replaces only its own rows and windows', () async {
      await database.replaceDay(day, [football], etag: '"f"', fetchedAt: fetchedAt);
      await database.replaceDay(
        day,
        [basketball],
        etag: '"b"',
        fetchedAt: fetchedAt,
        sport: Sport.basketball,
      );

      expect((await database.readDay(day)).map((m) => m.id), [1]);
      expect((await database.readDay(day, sport: Sport.basketball)).map((m) => m.id), [2]);
      expect((await database.windowFor('2026-10-28'))?.etag, '"f"');
      expect((await database.windowFor('2026-10-28|sport=basketball'))?.etag, '"b"');

      // A new football answer leaves basketball's rows and window alone, and the other way.
      await database.replaceDay(day, const [], etag: '"f2"', fetchedAt: fetchedAt);
      expect(await database.readDay(day), isEmpty);
      expect((await database.readDay(day, sport: Sport.basketball)).map((m) => m.id), [2]);
      expect((await database.windowFor('2026-10-28|sport=basketball'))?.etag, '"b"');

      await database.replaceDay(
        day,
        const [],
        etag: '"b2"',
        fetchedAt: fetchedAt,
        sport: Sport.basketball,
      );
      expect((await database.windowFor('2026-10-28'))?.etag, '"f2"');
      expect((await database.windowFor('2026-10-28|sport=basketball'))?.etag, '"b2"');
    });

    test('football drops its ranked windows but never another sport\'s', () async {
      await database.replaceDay(
        day,
        [basketball],
        etag: '"b"',
        fetchedAt: fetchedAt,
        sport: Sport.basketball,
        windowKey: '2026-10-28|sport=basketball|1,4',
      );
      await database.replaceDay(
        day,
        [football],
        etag: '"ranked"',
        fetchedAt: fetchedAt,
        windowKey: '2026-10-28|1,4',
      );
      await database.replaceDay(day, [football], etag: '"plain"', fetchedAt: fetchedAt);

      expect(await database.windowFor('2026-10-28|1,4'), isNull);
      expect((await database.windowFor('2026-10-28'))?.etag, '"plain"');
      expect((await database.windowFor('2026-10-28|sport=basketball|1,4'))?.etag, '"b"');
    });
  });
}
