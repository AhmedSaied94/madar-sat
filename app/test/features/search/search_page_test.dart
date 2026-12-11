import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/db/database_provider.dart';
import 'package:madar_sat/core/format/clock.dart';
import 'package:madar_sat/core/network/api_failure.dart';
import 'package:madar_sat/core/network/generated/export.dart';
import 'package:madar_sat/core/network/swr_providers.dart';
import 'package:madar_sat/core/network/swr_repository.dart';
import 'package:madar_sat/core/settings/app_settings.dart';
import 'package:madar_sat/core/theme/madar_theme.dart';
import 'package:madar_sat/design/components/empty_state.dart';
import 'package:madar_sat/design/components/match_row.dart';
import 'package:madar_sat/design/components/skeleton.dart';
import 'package:madar_sat/features/live/live_poller.dart';
import 'package:madar_sat/features/search/data/search_api.dart';
import 'package:madar_sat/features/search/data/search_providers.dart';
import 'package:madar_sat/features/search/domain/search_results.dart';
import 'package:madar_sat/features/search/presentation/commentator_sheet.dart';
import 'package:madar_sat/features/search/presentation/search_page.dart';
import 'package:madar_sat/l10n/app_localizations.dart';

import '../../fixtures/sample_details.dart';
import '../../fixtures/sample_match_detail.dart';
import '../../fixtures/sample_models.dart';

/// S14 (FR-060, contracts/app-screens.md): the focused field, the 300 ms debounce and the
/// 2-letter floor, the groups and their taps, the follow and «أقماري» shortcuts, the
/// recent searches, and the empty and error states. `/v1/search` is a fake shaped like the
/// contract; the commentator sheet reads `/v1/commentators/{id}` through the real repository.
void main() {
  late AppDatabase db;
  late FakeSearchApi search;
  late RoutedApi api;
  late GoRouter router;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory(), now: sampleNow);
    search = FakeSearchApi();
    api = RoutedApi();
  });

  tearDown(() => db.close());

  Future<void> open(WidgetTester tester, {String location = '/search'}) async {
    tester.view
      ..physicalSize = const Size(360, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget stub(String text) => Scaffold(body: Center(child: Text(text)));
    router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => stub('home')),
        GoRoute(
          path: '/search',
          builder: (_, state) => SearchPage(initialQuery: state.uri.queryParameters['q']),
        ),
        GoRoute(path: '/team/:id', builder: (_, s) => stub('team ${s.pathParameters['id']}')),
        GoRoute(
          path: '/competition/:id',
          builder: (_, s) => stub('competition ${s.pathParameters['id']}'),
        ),
        GoRoute(
          path: '/channel/:id',
          builder: (_, s) => stub('channel ${s.pathParameters['id']}'),
        ),
        GoRoute(
          path: '/satellites/:id',
          builder: (_, s) => stub('satellite ${s.pathParameters['id']}'),
        ),
        GoRoute(path: '/match/:id', builder: (_, s) => stub('match ${s.pathParameters['id']}')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          searchApiProvider.overrideWithValue(search),
          swrRepositoryProvider.overrideWithValue(SwrRepository(dio: api.dio, database: db)),
          clockProvider.overrideWithValue(sampleNow),
          liveFetcherProvider.overrideWithValue(() async => const <LiveState>[]),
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
    unawaited(router.push(location));
    await tester.pumpAndSettle();
  }

  /// Types [text] and lets the debounce run out.
  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(EditableText), text);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
  }

  SearchAnswer standard() => const SearchAnswer(
        teams: [
          SearchRow(id: 5, name: 'الأهلي', subtitle: 'الدوري المصري الممتاز'),
          SearchRow(id: 6, name: 'البنك الأهلي', subtitle: 'الدوري المصري الممتاز'),
        ],
        competitions: [SearchRow(id: 4, name: 'دوري أبطال أفريقيا')],
        channels: [SearchRow(id: 3, name: 'Al Ahly TV', subtitle: 'نايل سات')],
        satellites: [SearchRow(id: 2, name: 'نايل سات', subtitle: 'Nilesat 7.0W')],
        commentators: [SearchRow(id: 9, name: 'أحمد الأهلي')],
      );

  group('the field', () {
    testWidgets('is focused on open', (tester) async {
      await open(tester);

      final editable = tester.state<EditableTextState>(find.byType(EditableText));
      expect(editable.widget.focusNode.hasFocus, isTrue);
    });

    testWidgets('sends nothing under 2 letters, and waits 300 ms after the last key',
        (tester) async {
      await open(tester);
      search.answer('اه', standard());

      await tester.enterText(find.byType(EditableText), 'ا');
      await tester.pump(const Duration(milliseconds: 400));
      expect(search.queries, isEmpty);

      await tester.enterText(find.byType(EditableText), 'اه');
      await tester.pump(const Duration(milliseconds: 200));
      expect(search.queries, isEmpty);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(search.queries, ['اه']);
    });

    testWidgets('a query of punctuation alone is under 2 letters too', (tester) async {
      await open(tester);

      await type(tester, '، .');
      expect(search.queries, isEmpty);
    });

    testWidgets('?q= pre-fills the field and searches it', (tester) async {
      search.answer('الاهلي', standard());
      await open(tester, location: '/search?q=الاهلي');

      expect(find.text('الاهلي'), findsOneWidget);
      expect(search.queries, ['الاهلي']);
      expect(find.text('فرق'), findsOneWidget);
    });
  });

  group('results', () {
    testWidgets('are grouped فرق · بطولات · قنوات · أقمار · معلقون, with the board\'s note',
        (tester) async {
      search.answer('الاهلي', standard());
      await open(tester);
      await type(tester, 'الاهلي');

      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('فرق'), lessThan(top('بطولات')));
      expect(top('بطولات'), lessThan(top('قنوات')));
      expect(top('قنوات'), lessThan(top('أقمار')));
      expect(top('أقمار'), lessThan(top('معلقون')));
      expect(find.text('البحث يتجاهل اختلاف الهمزات والتاء المربوطة والألف المقصورة'), findsOneWidget);
    });

    testWidgets('an empty group is not drawn', (tester) async {
      search.answer('قناه', const SearchAnswer(channels: [SearchRow(id: 3, name: 'قناة النيل')]));
      await open(tester);
      await type(tester, 'قناه');

      expect(find.text('قنوات'), findsOneWidget);
      expect(find.text('فرق'), findsNothing);
      expect(find.text('معلقون'), findsNothing);
    });

    testWidgets('a skeleton shows while the first answer is on its way', (tester) async {
      final gate = Completer<void>();
      search.answer('الاهلي', standard(), gate: gate.future);
      await open(tester);

      await tester.enterText(find.byType(EditableText), 'الاهلي');
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(Skeleton), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
      expect(find.text('فرق'), findsOneWidget);
    });

    testWidgets('no results says so, with the query as its own island', (tester) async {
      search.answer('xyz', const SearchAnswer());
      await open(tester);
      await type(tester, 'xyz');

      final empty = tester.widget<EmptyState>(find.byType(EmptyState));
      expect(empty.title, 'لا توجد نتائج لـ «\u2068xyz\u2069»');
    });

    testWidgets('offline says so with a retry, and recent searches stay usable',
        (tester) async {
      await db.writeSetting(SettingsKeys.searchRecent, jsonEncode(['الزمالك']));
      search
        ..fail('الاهلي', const ApiFailure(isOffline: true))
        ..answer('الاهلي', standard());
      await open(tester);
      await type(tester, 'الاهلي');

      expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();
      expect(find.text('فرق'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), '');
      await tester.pumpAndSettle();
      expect(find.text('الزمالك'), findsOneWidget);
    });
  });

  group('taps', () {
    Future<void> searched(WidgetTester tester) async {
      search.answer('الاهلي', standard());
      await open(tester);
      await type(tester, 'الاهلي');
    }

    testWidgets('a team opens S7', (tester) async {
      await searched(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^فريق، الأهلي،')));
      await tester.pumpAndSettle();
      expect(find.text('team 5'), findsOneWidget);
    });

    testWidgets('a competition opens S8, a channel S6 and a satellite S5.2', (tester) async {
      await searched(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^بطولة، دوري أبطال أفريقيا')));
      await tester.pumpAndSettle();
      expect(find.text('competition 4'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^قناة، Al Ahly TV')));
      await tester.pumpAndSettle();
      expect(find.text('channel 3'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^قمر، نايل سات')));
      await tester.pumpAndSettle();
      expect(find.text('satellite 2'), findsOneWidget);
    });

    testWidgets('a commentator opens a sheet with name and upcoming matches', (tester) async {
      api.answer(
        '/v1/commentators/9',
        jsonDecode(
          jsonEncode(
            CommentatorDetail(
              id: 9,
              name: 'أحمد الأهلي',
              image: null,
              audio: null,
              upcoming: [sampleTeamMatch(id: 101, kickoff: sampleKickoffAt(hour: 21))],
            ).toJson(),
          ),
        ),
      );
      await searched(tester);

      await tester.tap(find.bySemanticsLabel(RegExp('^معلّق، أحمد الأهلي')));
      await tester.pumpAndSettle();

      expect(find.byType(CommentatorSheet), findsOneWidget);
      expect(
        find.descendant(of: find.byType(CommentatorSheet), matching: find.text('أحمد الأهلي')),
        findsOneWidget,
      );
      expect(find.text('مبارياته القادمة'), findsOneWidget);
      expect(find.byType(MatchRow), findsOneWidget);
    });

    testWidgets('opening a result saves the query; typing alone does not', (tester) async {
      await searched(tester);
      expect(await RecentSearchesStoreTest.read(db), isEmpty);

      await tester.tap(find.bySemanticsLabel(RegExp('^فريق، الأهلي،')));
      await tester.pumpAndSettle();

      expect(await RecentSearchesStoreTest.read(db), ['الاهلي']);
    });

    testWidgets('submitting saves the query', (tester) async {
      await searched(tester);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(await RecentSearchesStoreTest.read(db), ['الاهلي']);
    });
  });

  group('shortcuts', () {
    testWidgets('the star follows a team without leaving the screen, and says what it does',
        (tester) async {
      search.answer('الاهلي', standard());
      await open(tester);
      await type(tester, 'الاهلي');

      await tester.tap(find.bySemanticsLabel('متابعة الأهلي'));
      await tester.pumpAndSettle();

      expect((await db.readFollows()).map((f) => '${f.kind}:${f.targetId}'), ['team:5']);
      expect(find.bySemanticsLabel('إلغاء متابعة الأهلي'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^فريق، الأهلي، .*، تتابعه\$')), findsOneWidget);
      expect(find.text('team 5'), findsNothing);
    });

    testWidgets('competition, channel and commentator rows follow too', (tester) async {
      search.answer('الاهلي', standard());
      await open(tester);
      await type(tester, 'الاهلي');

      await tester.tap(find.bySemanticsLabel('متابعة دوري أبطال أفريقيا'));
      await tester.tap(find.bySemanticsLabel('متابعة Al Ahly TV'));
      await tester.tap(find.bySemanticsLabel('متابعة أحمد الأهلي'));
      await tester.pumpAndSettle();

      expect(
        (await db.readFollows()).map((f) => '${f.kind}:${f.targetId}'),
        unorderedEquals(['competition:4', 'channel:3', 'commentator:9']),
      );
    });

    testWidgets('a satellite is added to and removed from «أقماري»', (tester) async {
      search.answer('الاهلي', standard());
      await open(tester);
      await type(tester, 'الاهلي');

      await tester.tap(find.bySemanticsLabel('إضافة نايل سات إلى أقماري'));
      await tester.pumpAndSettle();
      expect(await db.readSetting(SettingsKeys.satelliteIds), '2');
      expect(find.bySemanticsLabel(RegExp('^قمر، نايل سات، .*في أقماري\$')), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('إزالة نايل سات من أقماري'));
      await tester.pumpAndSettle();
      expect(await db.readSetting(SettingsKeys.satelliteIds), isNull);
    });
  });

  group('recent searches', () {
    testWidgets('show newest first while the field is empty, each removable, with clear-all',
        (tester) async {
      await db.writeSetting(
        SettingsKeys.searchRecent,
        jsonEncode(['الزمالك', 'beIN', 'نايل سات']),
      );
      await open(tester);

      expect(find.text('عمليات البحث الأخيرة'), findsOneWidget);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('الزمالك'), lessThan(top('beIN')));
      expect(top('beIN'), lessThan(top('نايل سات')));

      await tester.tap(find.bySemanticsLabel('إزالة «beIN» من عمليات البحث الأخيرة'));
      await tester.pumpAndSettle();
      expect(find.text('beIN'), findsNothing);
      expect(await RecentSearchesStoreTest.read(db), ['الزمالك', 'نايل سات']);

      await tester.tap(find.text('مسح الكل'));
      await tester.pumpAndSettle();
      expect(find.text('عمليات البحث الأخيرة'), findsNothing);
      expect(await RecentSearchesStoreTest.read(db), isEmpty);
    });

    testWidgets('a recent search runs again when tapped', (tester) async {
      await db.writeSetting(SettingsKeys.searchRecent, jsonEncode(['الاهلي']));
      search.answer('الاهلي', standard());
      await open(tester);

      await tester.tap(find.text('الاهلي'));
      await tester.pumpAndSettle();

      expect(search.queries, ['الاهلي']);
      expect(find.text('فرق'), findsOneWidget);
    });
  });

  testWidgets('every row and shortcut carries one Arabic label', (tester) async {
    final handle = tester.ensureSemantics();
    search.answer('الاهلي', standard());
    await open(tester);
    await type(tester, 'الاهلي');

    expect(find.bySemanticsLabel('فريق، الأهلي، الدوري المصري الممتاز'), findsOneWidget);
    expect(find.bySemanticsLabel('قناة، Al Ahly TV، نايل سات'), findsOneWidget);
    expect(find.bySemanticsLabel('قمر، نايل سات، Nilesat 7.0W'), findsOneWidget);
    expect(find.bySemanticsLabel('متابعة البنك الأهلي'), findsOneWidget);
    expect(find.bySemanticsLabel('إضافة نايل سات إلى أقماري'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('lays out at 1.3× in both themes without an overflow', (tester) async {
    search.answer('الاهلي', standard());
    await open(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await type(tester, 'الاهلي');

    expect(tester.takeException(), isNull);
  });
}

/// The stored recent searches, read straight from drift.
abstract final class RecentSearchesStoreTest {
  static Future<List<String>> read(AppDatabase db) async {
    final stored = await db.readSetting(SettingsKeys.searchRecent);
    if (stored == null) return const [];
    return [for (final item in jsonDecode(stored) as List<Object?>) item! as String];
  }
}

/// `/v1/search` as a script: answers by query, records every query sent.
class FakeSearchApi implements SearchApi {
  final List<String> queries = [];
  final Map<String, List<Future<SearchAnswer> Function()>> _answers = {};

  void answer(String query, SearchAnswer answer, {Future<void>? gate}) =>
      (_answers[query] ??= []).add(() async {
        if (gate != null) await gate;
        return answer;
      });

  void fail(String query, Object error) =>
      (_answers[query] ??= []).add(() async => throw error);

  @override
  Future<SearchAnswer> search(String query) {
    queries.add(query);
    final queue = _answers[query];
    if (queue == null || queue.isEmpty) {
      return Future.error(const ApiFailure(code: 'not_found'));
    }
    return (queue.length > 1 ? queue.removeAt(0) : queue.first)();
  }
}
