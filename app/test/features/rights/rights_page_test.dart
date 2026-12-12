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
import 'package:madar_sat/core/network/generated/export.dart';
import 'package:madar_sat/core/network/swr_providers.dart';
import 'package:madar_sat/core/network/swr_repository.dart';
import 'package:madar_sat/core/theme/madar_theme.dart';
import 'package:madar_sat/design/components/badges.dart';
import 'package:madar_sat/design/components/empty_state.dart';
import 'package:madar_sat/design/components/stale_hint.dart';
import 'package:madar_sat/features/rights/presentation/rights_holder_row.dart';
import 'package:madar_sat/features/rights/presentation/rights_page.dart';
import 'package:madar_sat/l10n/app_localizations.dart';

import '../../fixtures/sample_match_detail.dart';
import '../../fixtures/sample_models.dart';
import '../../fixtures/sample_rights.dart';
import '../../fixtures/sample_satellites.dart';
import '../../fixtures/semantics_actions.dart';

const String _satellitesPath = '/v1/satellites';
const String _competitionsPath = '/v1/competitions';
const String _holdersPath = '/v1/rights-holders';

/// S11.1–S11.3 (FR-061, contracts/app-screens.md "S11"): the two segments kept in the URL,
/// the satellites with «أقماري» first, the competitions searched on the device, and the
/// holders of the one chosen, each row one Arabic label that opens S11.4. Requests go through
/// the real repository and drift, answered by path.
void main() {
  late AppDatabase db;
  late RoutedApi api;
  late GoRouter router;

  setUp(() {
    api = RoutedApi();
    db = AppDatabase(NativeDatabase.memory(), now: sampleNow);
  });

  tearDown(() => db.close());

  Future<void> open(WidgetTester tester, {String location = '/rights'}) async {
    tester.view
      ..physicalSize = const Size(360, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget stub(String text) => Scaffold(body: Center(child: Text(text)));
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => stub('home')),
        GoRoute(path: '/rights', builder: (_, state) => rightsScreen(state.uri.queryParameters)),
        GoRoute(path: '/rights/:id', builder: (_, s) => stub('holder ${s.pathParameters['id']}')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          swrRepositoryProvider.overrideWithValue(SwrRepository(dio: api.dio, database: db)),
          clockProvider.overrideWithValue(sampleNow),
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

  void answerSatellites() => api.answer(
        _satellitesPath,
        satellitesJson(sampleSatellites()),
        etag: '"s1"',
      );

  void answerCompetitions() => api.answer(
        _competitionsPath,
        competitionsJson(sampleCompetitions()),
        etag: '"c1"',
      );

  void answerHolders([List<RightsHolder>? holders]) => api.answer(
        _holdersPath,
        rightsHoldersJson(holders ?? [sampleListedHolder()]),
        etag: '"h1"',
      );

  double top(WidgetTester tester, String text) => tester.getTopLeft(find.text(text).first).dy;

  group('S11.1', () {
    testWidgets('opens by satellite: the two segments and the satellites', (tester) async {
      answerSatellites();
      await open(tester);

      expect(find.text('حقوق البث'), findsOneWidget);
      expect(find.text('حسب القمر'), findsOneWidget);
      expect(find.text('حسب البطولة'), findsOneWidget);
      expect(find.text('هوت بيرد'), findsOneWidget);
      expect(api.requestsTo(_competitionsPath), isEmpty, reason: 'S11.3 is not open');
    });

    testWidgets('keeps the segment in the URL as ?by=', (tester) async {
      answerSatellites();
      answerCompetitions();
      await open(tester);

      await tester.tap(find.text('حسب البطولة'));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/rights?by=competition');
      expect(find.text('الدوري المصري الممتاز'), findsOneWidget);
      expect(find.text('هوت بيرد'), findsNothing);

      await tester.tap(find.text('حسب القمر'));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/rights?by=satellite');
      expect(find.text('هوت بيرد'), findsOneWidget);
    });

    testWidgets('?by=competition opens on the competitions', (tester) async {
      answerCompetitions();
      await open(tester, location: '/rights?by=competition');

      expect(find.text('دوري أبطال أفريقيا'), findsOneWidget);
      expect(find.text('ابحث عن بطولة...'), findsOneWidget);
    });
  });

  group('S11.2', () {
    testWidgets('lists «أقماري» first, then the rest', (tester) async {
      answerSatellites();
      await open(tester);

      // The default set (O10) is Nilesat and Badr; Hotbird is first in the server's order.
      expect(top(tester, 'أقماري'), lessThan(top(tester, 'نايل سات')));
      expect(top(tester, 'نايل سات'), lessThan(top(tester, 'بدر')));
      expect(top(tester, 'بدر'), lessThan(top(tester, 'كل الأقمار')));
      expect(top(tester, 'كل الأقمار'), lessThan(top(tester, 'هوت بيرد')));
    });

    testWidgets('a satellite chosen in S15 is the one under «أقماري»', (tester) async {
      await db.writeSetting('satellites.my', '${hotbirdRef.id}');
      answerSatellites();
      await open(tester);

      expect(top(tester, 'هوت بيرد'), lessThan(top(tester, 'كل الأقمار')));
      expect(top(tester, 'كل الأقمار'), lessThan(top(tester, 'نايل سات')));
    });

    testWidgets('choosing a satellite lists the holders on it', (tester) async {
      answerSatellites();
      answerHolders();
      await open(tester);

      await tester.tap(find.text('بدر'));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/rights?by=satellite&satellite_id=5');
      final request = api.requestsTo(_holdersPath).single;
      expect(request.queryParameters['satellite_id'], badrRef.id);
      expect(request.queryParameters.containsKey('competition_id'), isFalse);
      expect(find.text('بدر'), findsOneWidget, reason: 'the title names the satellite');
      expect(find.text('beIN SPORTS'), findsOneWidget);
    });

    testWidgets('back from the holders returns to the satellites', (tester) async {
      answerSatellites();
      answerHolders();
      await open(tester);
      await tester.tap(find.text('بدر'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('رجوع'));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/rights');
      expect(find.text('هوت بيرد'), findsOneWidget);
    });
  });

  group('S11.3', () {
    testWidgets('searches the competitions on the device, through letter variants', (tester) async {
      answerCompetitions();
      await open(tester, location: '/rights?by=competition');

      await tester.enterText(find.byType(EditableText), 'الدورى');
      await tester.pumpAndSettle();

      expect(find.text('الدوري المصري الممتاز'), findsOneWidget);
      expect(find.text('الدوري الإنجليزي الممتاز'), findsOneWidget);
      expect(find.text('دوري أبطال أفريقيا'), findsNothing);
      expect(api.requestsTo(_competitionsPath), hasLength(1), reason: 'no request per key');
    });

    testWidgets('says so when no competition matches', (tester) async {
      answerCompetitions();
      await open(tester, location: '/rights?by=competition');

      await tester.enterText(find.byType(EditableText), 'كأس');
      await tester.pumpAndSettle();

      expect(find.text('لا توجد بطولة بهذا الاسم'), findsOneWidget);
    });

    testWidgets('choosing a competition lists its holders', (tester) async {
      answerCompetitions();
      answerHolders();
      await open(tester, location: '/rights?by=competition');

      await tester.tap(find.text('دوري أبطال أفريقيا'));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/rights?by=competition&competition_id=25');
      final request = api.requestsTo(_holdersPath).single;
      expect(request.queryParameters['competition_id'], 25);
      expect(request.queryParameters.containsKey('satellite_id'), isFalse);
      expect(find.text('دوري أبطال أفريقيا'), findsOneWidget, reason: 'the title');
      expect(find.byType(ListedRightsHolderRow), findsOneWidget);
    });
  });

  group('the holders', () {
    testWidgets('a row shows the first 4 competitions, «+N» and the package count',
        (tester) async {
      answerHolders();
      await open(tester, location: '/rights?by=satellite&satellite_id=5');

      expect(find.text('beIN SPORTS'), findsOneWidget);
      expect(find.textContaining('الدوري الإنجليزي الممتاز · الدوري الإسباني'), findsOneWidget);
      expect(find.textContaining('+16'), findsOneWidget);
      expect(
        tester.widget<CountBadge>(find.byType(CountBadge)).label,
        '3 باقات',
      );
    });

    testWidgets('a row reads as one Arabic label and opens S11.4', (tester) async {
      final semantics = tester.ensureSemantics();
      answerHolders();
      await open(tester, location: '/rights?by=satellite&satellite_id=5');

      const label = 'beIN SPORTS، الدوري الإنجليزي الممتاز، الدوري الإسباني، '
          'دوري أبطال أوروبا، الدوري الفرنسي، و16 غيرها، 3 باقات';
      expect(semanticAction(label), findsOne);
      expect(find.semantics.byLabel('3 باقات'), findsNothing, reason: 'read once, in the row');

      tapSemanticAction(tester, label);
      await tester.pumpAndSettle();

      expect(find.text('holder 3'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a tap opens /rights/:id', (tester) async {
      answerHolders([sampleListedHolder(id: 8, name: 'Eleven Sports', packageCount: 1)]);
      await open(tester, location: '/rights?by=competition&competition_id=12');

      expect(tester.widget<CountBadge>(find.byType(CountBadge)).label, 'باقة');
      await tester.tap(find.text('Eleven Sports'));
      await tester.pumpAndSettle();

      expect(find.text('holder 8'), findsOneWidget);
    });

    testWidgets('none: the empty state', (tester) async {
      answerHolders(const []);
      await open(tester, location: '/rights?by=satellite&satellite_id=5');

      expect(find.text('لا توجد جهات بث هنا بعد'), findsOneWidget);
    });

    testWidgets('offline with nothing cached: the no-connection copy, and retry reads again',
        (tester) async {
      api.offline(_holdersPath);
      await open(tester, location: '/rights?by=satellite&satellite_id=5');

      expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);

      answerHolders();
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();

      expect(find.text('beIN SPORTS'), findsOneWidget);
      expect(api.requestsTo(_holdersPath), hasLength(2));
    });

    testWidgets('a cached list older than 24 h shows its age when offline', (tester) async {
      await db.putDocument(
        key: 'rights:list:sat=5',
        etag: '"h0"',
        body: jsonEncode(rightsHoldersJson([sampleListedHolder()])),
        fetchedAt: sampleNow().subtract(const Duration(hours: 30)).toUtc(),
      );
      api.offline(_holdersPath);
      await open(tester, location: '/rights?by=satellite&satellite_id=5');

      expect(find.text('beIN SPORTS'), findsOneWidget);
      expect(find.byType(StaleHint), findsOneWidget);
      expect(find.byType(EmptyState), findsNothing);
    });

    testWidgets('a cached list inside 24 h shows no age', (tester) async {
      await db.putDocument(
        key: 'rights:list:sat=5',
        etag: '"h0"',
        body: jsonEncode(rightsHoldersJson([sampleListedHolder()])),
        fetchedAt: sampleNow().subtract(const Duration(hours: 2)).toUtc(),
      );
      api.notModified(_holdersPath, etag: '"h0"');
      await open(tester, location: '/rights?by=satellite&satellite_id=5');

      expect(find.text('beIN SPORTS'), findsOneWidget);
      expect(find.byType(StaleHint), findsNothing);
      expect(
        api.requestsTo(_holdersPath).single.headers['If-None-Match'],
        '"h0"',
        reason: 'revalidated with the stored ETag',
      );
    });
  });
}
