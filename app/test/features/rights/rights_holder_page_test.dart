import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:madar_sat/design/components/frequency_readout.dart';
import 'package:madar_sat/design/components/stale_hint.dart';
import 'package:madar_sat/features/rights/presentation/rights_holder_page.dart';
import 'package:madar_sat/features/rights/presentation/rights_holder_sections.dart';
import 'package:madar_sat/l10n/app_localizations.dart';

import '../../fixtures/sample_match_detail.dart';
import '../../fixtures/sample_models.dart';
import '../../fixtures/sample_rights.dart';
import '../../fixtures/semantics_actions.dart';

const int _holderId = 3;
const String _holderPath = '/v1/rights-holders/$_holderId';

/// S11.4 (FR-061, contracts/app-screens.md "S11"): the header, «حقوق البث» with the
/// competitions (each opening S8, «+N» past the list), and «الترددات» with a card per
/// carriage per satellite, primary frequency first, each card one Arabic label and each
/// frequency a node that copies it. Requests go through the real repository and drift.
void main() {
  late AppDatabase db;
  late RoutedApi api;
  late GoRouter router;

  setUp(() {
    api = RoutedApi();
    db = AppDatabase(NativeDatabase.memory(), now: sampleNow);
  });

  tearDown(() => db.close());

  void answerHolder(RightsHolderDetail detail) =>
      api.answer(_holderPath, rightsHolderDetailJson(detail), etag: '"r1"');

  Future<void> open(WidgetTester tester, {double height = 2000}) async {
    tester.view
      ..physicalSize = Size(360, height)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget stub(String text) => Scaffold(body: Center(child: Text(text)));
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => stub('home')),
        GoRoute(
          path: '/rights/:id',
          builder: (_, s) =>
              RightsHolderPage(rightsHolderId: int.parse(s.pathParameters['id']!)),
        ),
        GoRoute(
          path: '/competition/:id',
          builder: (_, s) => stub('competition ${s.pathParameters['id']}'),
        ),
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
    unawaited(router.push('/rights/$_holderId'));
    await tester.pumpAndSettle();
  }

  /// Mocks the platform clipboard and returns what was copied.
  String? Function() mockClipboard(WidgetTester tester) {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      call,
    ) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    return () => copied;
  }

  group('the header', () {
    testWidgets('names the holder and counts its competitions and satellites', (tester) async {
      answerHolder(sampleHolderDetail());
      await open(tester);

      expect(find.text('beIN SPORTS'), findsOneWidget);
      expect(find.text('5 بطولات · على قمرين'), findsOneWidget);
    });

    testWidgets('reads as one Arabic label', (tester) async {
      final semantics = tester.ensureSemantics();
      answerHolder(sampleHolderDetail());
      await open(tester);

      expect(find.semantics.byLabel('beIN SPORTS، 5 بطولات · على قمرين'), findsOne);
      semantics.dispose();
    });
  });

  group('«حقوق البث»', () {
    testWidgets('lists the competitions it holds, each opening S8', (tester) async {
      answerHolder(sampleHolderDetail());
      await open(tester);

      for (final name in [
        'الدوري الإنجليزي الممتاز',
        'الدوري الإسباني',
        'دوري أبطال أوروبا',
        'الدوري الفرنسي',
        'دوري أبطال أفريقيا',
      ]) {
        expect(find.text(name), findsOneWidget, reason: name);
      }

      await tester.tap(find.text('الدوري الإسباني'));
      await tester.pumpAndSettle();

      expect(find.text('competition 22'), findsOneWidget);
    });

    testWidgets('a screen reader reaches each competition as a button', (tester) async {
      final semantics = tester.ensureSemantics();
      answerHolder(sampleHolderDetail());
      await open(tester);

      expect(semanticAction('دوري أبطال أوروبا'), findsOne);
      tapSemanticAction(tester, 'دوري أبطال أوروبا');
      await tester.pumpAndSettle();

      expect(find.text('competition 23'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('says «+N» when it holds more than the list', (tester) async {
      answerHolder(sampleHolderDetail(competitionsCount: 20));
      await open(tester);

      expect(find.text('+15'), findsOneWidget);
      expect(find.text('بطولة'), findsOneWidget);
    });

    testWidgets('lists at most 29 competitions', (tester) async {
      final many = [
        for (var id = 100; id < 135; id++) NamedRef(id: id, name: 'بطولة $id', logo: null),
      ];
      answerHolder(sampleHolderDetail(competitions: many));
      await open(tester, height: 4000);

      expect(find.text('بطولة 128'), findsOneWidget);
      expect(find.text('بطولة 129'), findsNothing);
      expect(find.text('+6'), findsOneWidget);
    });
  });

  group('«الترددات»', () {
    testWidgets('draws a card per carriage per satellite, none for a carriage with no tuning',
        (tester) async {
      answerHolder(sampleHolderDetail());
      await open(tester);

      expect(find.byType(RightsCarriageCard), findsNWidgets(2));
      expect(find.text('نايل سات'), findsOneWidget);
      expect(find.text('بدر'), findsOneWidget);
      expect(find.text('هوت بيرد'), findsNothing);
    });

    testWidgets('lists the primary frequency first, marked «أساسي»', (tester) async {
      answerHolder(sampleHolderDetail());
      await open(tester);

      final firstCard = find.byType(RightsCarriageCard).first;
      final readouts = tester
          .widgetList<FrequencyReadout>(
            find.descendant(of: firstCard, matching: find.byType(FrequencyReadout)),
          )
          .map((readout) => readout.mhz)
          .toList();
      expect(readouts, [11054, 11013, 12245]);
      expect(find.text('أساسي'), findsNWidgets(2), reason: 'one primary per card');
    });

    testWidgets('each card reads as one Arabic label with its access and package',
        (tester) async {
      final semantics = tester.ensureSemantics();
      answerHolder(sampleHolderDetail());
      await open(tester);

      for (final satellite in ['نايل سات', 'بدر']) {
        expect(
          find.semantics.byLabel(
            'beIN SPORTS، $satellite، التردد 11054 أفقي 27500، مشفرة، beIN Premium',
          ),
          findsOne,
          reason: satellite,
        );
      }
      semantics.dispose();
    });

    testWidgets('each frequency is one node that copies it', (tester) async {
      final semantics = tester.ensureSemantics();
      final copied = mockClipboard(tester);
      answerHolder(sampleHolderDetail());
      await open(tester);

      const primary = 'التردد 11054، أفقي، معدل الترميز 27500، أساسي';
      expect(semanticAction(primary), findsExactly(2));
      tester.semantics.tap(semanticAction(primary).first);
      await tester.pumpAndSettle();

      expect(copied(), '11054 H 27500');
      expect(find.text('تم نسخ التردد'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the copy button copies the tuning and says so', (tester) async {
      final copied = mockClipboard(tester);
      answerHolder(sampleHolderDetail());
      await open(tester);

      await tester.tap(find.byTooltip('نسخ التردد').at(1));
      await tester.pumpAndSettle();

      expect(copied(), '11013 H 27500');
      expect(find.text('تم نسخ التردد'), findsOneWidget);
    });
  });

  group('states', () {
    testWidgets('offline with nothing cached: the no-connection copy, and retry reads again',
        (tester) async {
      api.offline(_holderPath);
      await open(tester);

      expect(find.text('لا يوجد اتصال بالإنترنت'), findsOneWidget);
      expect(find.text('حقوق البث'), findsOneWidget, reason: 'the bar has a title');

      answerHolder(sampleHolderDetail());
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();

      expect(find.text('beIN SPORTS'), findsOneWidget);
      expect(api.requestsTo(_holderPath), hasLength(2));
    });

    testWidgets('an unknown holder says it was not found', (tester) async {
      api.failWith(_holderPath, 'rights_holder_not_found');
      await open(tester);

      expect(find.text('تعذّر تحميل البيانات'), findsOneWidget);
    });

    testWidgets('a cached copy older than 24 h shows its age when offline', (tester) async {
      await db.putDocument(
        key: 'rights:$_holderId',
        etag: '"r0"',
        body: jsonEncode(rightsHolderDetailJson(sampleHolderDetail())),
        fetchedAt: sampleNow().subtract(const Duration(hours: 30)).toUtc(),
      );
      api.offline(_holderPath);
      await open(tester);

      expect(find.text('beIN SPORTS'), findsOneWidget);
      expect(find.byType(StaleHint), findsOneWidget);
    });
  });
}
