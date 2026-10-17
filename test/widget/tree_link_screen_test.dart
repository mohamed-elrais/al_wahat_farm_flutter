import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/scanned_tree.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_link_screen.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations_en.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/phase4_fakes.dart';

void main() {
  const token = 'd195fa5b-f0e0-4482-9b9e-510c1b207957';
  const scanned = ScannedTree(
    id: 'tree-id',
    farmId: 'farm-id',
    sectionId: 'section-id',
    sectionCode: 'B',
    sectionName: 'Section B',
    irrigationZoneId: 'zone-id',
    code: 'TREE-B-120',
    rowNumber: 4,
    treeNumber: 120,
    healthStatus: 'healthy',
    type: 'date_palm',
  );

  Future<void> pumpLink(WidgetTester tester, FakeTreeQrRepository repository) {
    final router = GoRouter(
      initialLocation: '/t/$token',
      routes: <RouteBase>[
        GoRoute(
          path: '/t/:token',
          builder: (_, state) => TreeLinkScreen(
            token: state.pathParameters['token']!,
            repository: repository,
          ),
        ),
        GoRoute(
          path: '/map/tree/:treeId',
          builder: (_, state) => Text('tree ${state.pathParameters['treeId']}'),
        ),
        GoRoute(path: '/scan', builder: (_, __) => const Text('scanner-stub')),
      ],
    );
    return tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
  }

  testWidgets('a label link opens its tree', (tester) async {
    final repository = FakeTreeQrRepository(result: scanned);
    await pumpLink(tester, repository);
    await tester.pumpAndSettle();

    expect(repository.tokens, <String>[token]);
    expect(find.text('tree tree-id'), findsOneWidget);
  });

  testWidgets('an inactive label says so and offers the scanner',
      (tester) async {
    await pumpLink(tester, FakeTreeQrRepository());
    await tester.pumpAndSettle();

    expect(find.text(AppLocalizationsEn().scanQrInactive), findsOneWidget);
    await tester.tap(find.byKey(const Key('tree-link-scan')));
    await tester.pumpAndSettle();
    expect(find.text('scanner-stub'), findsOneWidget);
  });

  testWidgets('a failed lookup shows the reason', (tester) async {
    await pumpLink(
      tester,
      FakeTreeQrRepository(
        failure: const OperationFailure(
          OperationFailureKind.authorization,
          'Your account is not authorized to scan this farm.',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Your account is not authorized to scan this farm.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('tree-link-scan')), findsOneWidget);
  });
}
