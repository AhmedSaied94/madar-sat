import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/db/database_provider.dart';
import 'package:madar_sat/core/platform/install_guide.dart';
import 'package:madar_sat/core/platform/install_guide_provider.dart';
import 'package:madar_sat/core/theme/madar_theme.dart';
import 'package:madar_sat/features/more/presentation/more_page.dart';
import 'package:madar_sat/l10n/app_localizations.dart';

/// S16's «حقوق البث» row (FR-061, contracts/app-screens.md "S11" entry points): first in its
/// group with the board's subtitle, and it opens S11. The dropped الفيدات row is not drawn
/// (O8).
class _NoInstallSteps implements InstallGuide {
  const _NoInstallSteps();

  @override
  bool get isWeb => false;
  @override
  bool get isInstalled => true;
  @override
  bool get needsInstallSteps => false;
}

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), now: () => DateTime.utc(2026, 11, 1, 9));
  });
  tearDown(() => database.close());

  Future<void> pump(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: '/more',
      routes: [
        GoRoute(path: '/more', builder: (context, state) => const MorePage()),
        GoRoute(path: '/rights', builder: (context, state) => const Text('S11')),
        GoRoute(path: '/settings', builder: (context, state) => const Text('settings')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          installGuideProvider.overrideWithValue(const _NoInstallSteps()),
        ],
        child: MaterialApp.router(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: MadarTheme.dark,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('«حقوق البث» comes first with its subtitle, and no الفيدات row', (tester) async {
    await pump(tester);

    expect(find.text('حقوق البث'), findsOneWidget);
    expect(find.text('من يملك حقوق كل بطولة وعلى أي قمر'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('حقوق البث')).dy,
      lessThan(tester.getTopLeft(find.text('الإعدادات')).dy),
    );
    expect(find.text('الفيدات'), findsNothing);
  });

  testWidgets('a tap opens S11', (tester) async {
    await pump(tester);

    await tester.tap(find.text('حقوق البث'));
    await tester.pumpAndSettle();

    expect(find.text('S11'), findsOneWidget);
  });
}
