import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' show Headers, RequestOptions, ResponseBody;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/db/database_provider.dart';
import 'package:madar_sat/core/format/clock.dart';
import 'package:madar_sat/core/format/local_day.dart';
import 'package:madar_sat/core/network/day_sports.dart';
import 'package:madar_sat/core/network/generated/export.dart';
import 'package:madar_sat/core/network/swr_providers.dart';
import 'package:madar_sat/core/network/swr_repository.dart';
import 'package:madar_sat/core/theme/madar_theme.dart';
import 'package:madar_sat/design/components/date_strip.dart';
import 'package:madar_sat/design/components/filter_chip_row.dart';
import 'package:madar_sat/design/components/match_row.dart';
import 'package:madar_sat/design/components/sport_switcher.dart';
import 'package:madar_sat/features/live/live_poller.dart';
import 'package:madar_sat/features/matches/presentation/matches_page.dart';
import 'package:madar_sat/l10n/app_localizations.dart';

import '../../fixtures/fake_http_adapter.dart';
import '../../fixtures/sample_models.dart';

const _today = '2026-10-28';
const _tomorrow = '2026-10-29';

MatchSummary _match(int id, {Sport sport = Sport.football, int dayOffset = 0}) => sampleMatch(
  id: id,
  sport: sport,
  kickoff: DateTime(2026, 10, 28 + dayOffset, 20 + id % 3).toUtc(),
  home: 'فريق $id',
  away: 'ضيف $id',
).copyWith(matchDate: DateTime(2026, 10, 28 + dayOffset));

/// The local day a `/v1/matches` request asks for: its window starts at that midnight.
String _dayOf(RequestOptions options) {
  final from = DateTime.parse(options.uri.queryParameters['from']!).toLocal();
  return LocalDays.key(DateTime(from.year, from.month, from.day));
}

Map<String, Object?> _json(MatchSummary match) =>
    jsonDecode(jsonEncode(match.toJson())) as Map<String, Object?>;

/// `/v1/matches` by local day and `sport` (absent is football), each answer carrying the
/// day's `meta.sports` whatever sport was asked for (contracts/public-api.md, R5).
class _SportsAdapter extends FakeHttpAdapter {
  /// Rows by `yyyy-MM-dd`, then by sport.
  final Map<String, Map<Sport, List<MatchSummary>>> days = {};

  /// `meta.sports` by `yyyy-MM-dd`; a missing day sends no `sports` (a server before D7).
  final Map<String, List<Map<String, Object?>>> sports = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final key = _dayOf(options);
    final sport = Sport.fromJson(options.uri.queryParameters['sport'] ?? 'football');
    final rows = days[key]?[sport] ?? const <MatchSummary>[];
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': [for (final row in rows) _json(row)],
        'error': null,
        'meta': {'sports': ?sports[key]},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
        'etag': ['"$key:${sport.json}:${rows.length}"'],
      },
    );
  }
}

class _Harness {
  _Harness() {
    database = AppDatabase(NativeDatabase.memory(), now: () => clock);
    repository = SwrRepository(dio: fakeDio(http), database: database);
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const MatchesPage()),
        GoRoute(
          path: '/match/:id',
          builder: (context, state) => Text('/match/${state.pathParameters['id']}'),
        ),
      ],
    );
  }

  final DateTime clock = DateTime(2026, 10, 28, 12);
  final _SportsAdapter http = _SportsAdapter();
  late final AppDatabase database;
  late final SwrRepository repository;
  late final GoRouter router;

  void serve(
    String day, {
    List<MatchSummary> football = const [],
    Map<Sport, List<MatchSummary>> others = const {},
    Map<Sport, int>? sports,
  }) {
    http.days[day] = {Sport.football: football, ...others};
    if (sports != null) {
      http.sports[day] = [
        for (final MapEntry(:key, :value) in sports.entries) {'sport': key.json, 'count': value},
      ];
    }
  }

  List<RequestOptions> get matchRequests =>
      http.requests.where((r) => r.path == '/v1/matches').toList();

  bool _closes = false;

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1080, 4800)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    if (!_closes) {
      _closes = true;
      addTearDown(database.close);
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          swrRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => clock),
          liveFetcherProvider.overrideWithValue(() async => const []),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: MadarTheme.dark,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Finder _row(int id) =>
    find.byWidgetPredicate((w) => w is MatchRow && w.match.id == id, description: 'MatchRow $id');

Finder get _switcher => find.byType(SportSwitcher);

Finder _chip(String label) => find.descendant(
  of: _switcher,
  matching: find.byWidgetPredicate((w) => w is MadarChip && w.label == label),
);

SportSwitcher _switcherWidget(WidgetTester tester) => tester.widget<SportSwitcher>(_switcher);

/// T077 (FR-062, S13, contracts/app-screens.md "S13 Sport switcher (S2)").
void main() {
  late _Harness h;

  setUp(() => h = _Harness());

  testWidgets('no switcher when meta.sports has football only', (tester) async {
    h.serve(_today, football: [_match(1)], sports: {Sport.football: 1, Sport.tennis: 0});
    await h.pump(tester);

    expect(_row(1), findsOneWidget);
    expect(_switcher, findsNothing);
    // Football is asked for as before D7: no `sport` parameter.
    expect(h.matchRequests.first.uri.queryParameters.containsKey('sport'), isFalse);
  });

  testWidgets('no switcher from a server that sends no meta.sports', (tester) async {
    h.serve(_today, football: [_match(1)]);
    await h.pump(tester);

    expect(_row(1), findsOneWidget);
    expect(_switcher, findsNothing);
  });

  testWidgets('another sport with matches shows the switcher, football selected, between the date '
      'row and the filter chips', (tester) async {
    h.serve(
      _today,
      football: [_match(1)],
      others: {
        Sport.basketball: [_match(2, sport: Sport.basketball)],
      },
      sports: {Sport.football: 1, Sport.basketball: 3, Sport.tennis: 0},
    );
    await h.pump(tester);

    expect(_switcher, findsOneWidget);
    expect(_switcherWidget(tester).selected, Sport.football);
    expect(_switcherWidget(tester).sports, const [
      SportCount(Sport.football, 1),
      SportCount(Sport.basketball, 3),
    ]);
    expect(_chip('كرة القدم'), findsOneWidget);
    expect(_chip('كرة السلة'), findsOneWidget);
    expect(_chip('التنس'), findsNothing);
    expect(_row(1), findsOneWidget);
    expect(_row(2), findsNothing);

    final switcherTop = tester.getTopLeft(_switcher).dy;
    expect(switcherTop, greaterThanOrEqualTo(tester.getBottomLeft(find.byType(DateStrip)).dy));
    expect(
      tester.getBottomLeft(_switcher).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byWidgetPredicate((w) => w is FilterChipRow)).dy),
    );
  });

  testWidgets('choosing a sport re-reads the day with sport=<s> under <day>|sport=<s>', (
    tester,
  ) async {
    h.serve(
      _today,
      football: [_match(1)],
      others: {
        Sport.basketball: [_match(2, sport: Sport.basketball), _match(3, sport: Sport.basketball)],
      },
      sports: {Sport.football: 1, Sport.basketball: 2},
    );
    await h.pump(tester);

    await tester.tap(_chip('كرة السلة'));
    await tester.pumpAndSettle();

    final asked = h.matchRequests.where((r) => r.uri.queryParameters['sport'] == 'basketball');
    expect(asked, isNotEmpty);
    expect(_switcherWidget(tester).selected, Sport.basketball);
    expect(_row(2), findsOneWidget);
    expect(_row(3), findsOneWidget);
    expect(_row(1), findsNothing);

    final windows = await tester.runAsync(
      () async => (
        basketball: await h.database.windowFor('$_today|sport=basketball'),
        football: await h.database.windowFor(_today),
      ),
    );
    expect(windows!.basketball, isNotNull);
    // Football's own window and rows are still there to switch back to.
    expect(windows.football, isNotNull);

    await tester.tap(_chip('كرة القدم'));
    await tester.pumpAndSettle();
    expect(_switcherWidget(tester).selected, Sport.football);
    expect(_row(1), findsOneWidget);
    expect(_row(2), findsNothing);
  });

  testWidgets('a chosen sport with no matches shows S2\'s empty state', (tester) async {
    // The count says 1, but the match is gone by the time the sport is read.
    h.serve(_today, football: [_match(1)], sports: {Sport.football: 1, Sport.handball: 1});
    await h.pump(tester);

    await tester.tap(_chip('كرة اليد'));
    await tester.pumpAndSettle();

    expect(find.text('لا توجد مباريات في هذا اليوم'), findsOneWidget);
    expect(find.byType(MatchRow), findsNothing);
    // The switcher stays, so the way back to football is on screen.
    expect(_switcherWidget(tester).selected, Sport.handball);
  });

  testWidgets('a day without the chosen sport is listed in football', (tester) async {
    h
      ..serve(
        _today,
        football: [_match(1)],
        others: {
          Sport.basketball: [_match(2, sport: Sport.basketball)],
        },
        sports: {Sport.football: 1, Sport.basketball: 1},
      )
      ..serve(_tomorrow, football: [_match(4, dayOffset: 1)], sports: {Sport.football: 1});
    await h.pump(tester);
    await tester.tap(_chip('كرة السلة'));
    await tester.pumpAndSettle();

    // In RTL the next day sits on the left: swipe toward the right to reach it.
    await tester.fling(find.byType(PageView), const Offset(300, 0), 2000);
    await tester.pumpAndSettle();

    expect(_row(4), findsOneWidget);
    expect(_switcher, findsNothing);
    expect(
      h.matchRequests.where(
        (r) => r.uri.queryParameters['sport'] == 'basketball' && _dayOf(r) == _tomorrow,
      ),
      isEmpty,
    );
  });

  testWidgets('each chip reads its sport, its count and whether it is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    h.serve(
      _today,
      football: [_match(1)],
      others: {
        Sport.basketball: [_match(2, sport: Sport.basketball)],
      },
      sports: {Sport.football: 1, Sport.basketball: 3},
    );
    await h.pump(tester);

    expect(
      tester.getSemantics(_chip('كرة القدم')),
      isSemantics(
        label: 'كرة القدم، مباراة واحدة',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(_chip('كرة السلة')),
      isSemantics(
        label: 'كرة السلة، 3 مباريات',
        isButton: true,
        hasSelectedState: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    expect(find.bySemanticsLabel('الرياضة'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('football is the default again on a new launch', (tester) async {
    h.serve(
      _today,
      football: [_match(1)],
      others: {
        Sport.basketball: [_match(2, sport: Sport.basketball)],
      },
      sports: {Sport.football: 1, Sport.basketball: 1},
    );
    await h.pump(tester);
    await tester.tap(_chip('كرة السلة'));
    await tester.pumpAndSettle();
    expect(_switcherWidget(tester).selected, Sport.basketball);

    // A new ProviderScope is a new launch: the choice is not persisted.
    await tester.pumpWidget(const SizedBox.shrink());
    await h.pump(tester);
    expect(_switcherWidget(tester).selected, Sport.football);
    expect(_row(1), findsOneWidget);
  });
}
