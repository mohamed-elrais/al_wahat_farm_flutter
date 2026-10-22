import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_identity.dart';
import 'package:al_wahat_farm_flutter/features/trees/domain/tree_photo.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_sheet.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/font_coverage.dart';

/// TREES_AND_WALK_PLAN.md T4: the selected tree's photos.
void main() {
  const tree = TreeIdentity(
    id: 'tree-id',
    farmId: 'farm-id',
    code: 'TREE-G-014',
    sectionCode: 'G',
    rowNumber: 3,
    treeNumber: 14,
    healthStatus: 'yellowing',
    type: 'date_palm',
  );

  final photos = <TreePhoto>[
    TreePhoto(
      id: 'p1',
      storagePath: 'u/f/t/1.jpg',
      source: TreePhotoSource.inspection,
      issueType: TreeIssueType.yellowLeaves,
      takenAt: DateTime.utc(2026, 10, 19, 9),
      takenBy: 'Ahmed',
      caption: 'Lower fronds',
    ),
    TreePhoto(
      id: 'p2',
      storagePath: 'u/f/t/2.jpg',
      source: TreePhotoSource.inspection,
      issueType: TreeIssueType.harmfulWeed,
      takenAt: DateTime.utc(2026, 10, 19, 8),
      takenBy: 'Ahmed',
    ),
    TreePhoto(
      id: 'p3',
      storagePath: 'u/f/t/3.jpg',
      source: TreePhotoSource.task,
      takenAt: DateTime.utc(2026, 10, 2, 8),
      takenBy: 'Mona',
    ),
  ];

  Widget app(Widget sheet, {Locale? locale}) => MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SizedBox.expand(child: sheet)),
      );

  test('reads the database rows', () {
    final photo = TreePhoto.fromJson(const <String, Object?>{
      'photo_id': 'p',
      'storage_path': 'a/b/c.jpg',
      'source': 'issue',
      'issue_type': 'yellow_leaves',
      'task_id': 't',
      'taken_at': '2026-10-19T08:00:00+00:00',
      'taken_by': 'Ahmed',
      'caption': '  ',
    });
    expect(photo.source, TreePhotoSource.issue);
    expect(photo.issueType, TreeIssueType.yellowLeaves);
    expect(photo.takenAt, DateTime.utc(2026, 10, 19, 8));
    expect(photo.caption, isNull);
    expect(TreePhotoSource.fromJson('something new'), TreePhotoSource.task);
  });

  testWidgets('the sheet counts the photos; the gallery swipes through them',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var loads = 0;
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      loadPhotos: () async {
        loads++;
        return photos;
      },
    )));
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('tree-photos'));
    await tester.ensureVisible(button);
    expect(find.text('Photos (3)'), findsOneWidget);

    await tester.tap(button);
    await tester.pumpAndSettle();
    // The sheet's load is reused.
    expect(loads, 1);
    expect(find.text('Photos of TREE-G-014'), findsOneWidget);
    expect(find.text('3 photos, newest first'), findsOneWidget);
    expect(find.text('Monday, October 19, 2026'), findsOneWidget);
    expect(find.text('Friday, October 2, 2026'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tree-photo-p1')));
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('tree-photo-description')))
          .data,
      'Inspection · Yellow leaves · Ahmed · Oct 19, 2026',
    );
    expect(find.text('Lower fronds'), findsOneWidget);

    await tester.fling(
      find.byKey(const Key('tree-photo-pages')),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('2 of 3'), findsOneWidget);
    expect(find.textContaining('Harmful weed'), findsOneWidget);
  });

  testWidgets('no photos: the button says so and does nothing', (tester) async {
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      loadPhotos: () async => const <TreePhoto>[],
    )));
    await tester.pumpAndSettle();
    final button =
        tester.widget<ButtonStyleButton>(find.byKey(const Key('tree-photos')));
    expect(button.onPressed, isNull);
    expect(find.text('No photos'), findsOneWidget);
  });

  testWidgets('offline: the gallery explains and tries again', (tester) async {
    var fail = true;
    await tester.pumpWidget(app(TreeDetailSheet(
      tree: tree,
      onReportIssue: () {},
      loadPhotos: () async {
        if (fail) throw Exception('offline');
        return photos;
      },
    )));
    await tester.pumpAndSettle();
    expect(find.text('Photos'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('tree-photos')));
    await tester.tap(find.byKey(const Key('tree-photos')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tree-photos-failed')), findsOneWidget);

    fail = false;
    await tester.tap(find.byKey(const Key('tree-photos-retry')));
    await tester.pumpAndSettle();
    expect(find.text('3 photos, newest first'), findsOneWidget);
  });

  testWidgets('golden: the gallery in Arabic', (tester) async {
    for (final (family, asset) in <(String, String)>[
      ('Inter', 'assets/fonts/Inter-Variable.ttf'),
      ('LibreBaskerville', 'assets/fonts/LibreBaskerville-Variable.ttf'),
      ('NotoSansArabic', 'assets/fonts/NotoSansArabic-Variable.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ('AwfIcons', 'assets/fonts/AwfIcons.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
    }
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(
      TreeDetailSheet(
        tree: tree,
        onReportIssue: () {},
        loadPhotos: () async => photos,
      ),
      locale: const Locale('ar'),
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tree-photos')));
    await tester.tap(find.byKey(const Key('tree-photos')));
    await tester.pumpAndSettle();
    expect(textsWithoutBundledFont(tester), isEmpty, reason: 'gallery');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../goldens/tree_photos_ar_390.png'),
    );
    await tester.tap(find.byKey(const Key('tree-photo-p1')));
    await tester.pumpAndSettle();
    expect(textsWithoutBundledFont(tester), isEmpty, reason: 'viewer');
  });
}
