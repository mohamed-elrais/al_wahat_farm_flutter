// A login-free page showing the icons guide and the tree Edit form, to check
// in a browser that the app's own icon font (AwfIcons) draws and never
// sends the web engine looking for a fallback font:
//
//   flutter build web --profile --web-renderer canvaskit \
//     -t tool/web_harness/icons_guide.dart --no-web-resources-cdn \
//     -o /tmp/icons_harness
//
// ?edit=1 shows the Edit form instead. Nothing is sent anywhere.
import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/profile/presentation/icons_guide_screen.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_sheet.dart';
import 'package:al_wahat_farm_flutter/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';

void main() {
  final params = Uri.base.queryParameters;
  runApp(MaterialApp(
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    locale: Locale(params['lang'] ?? 'ar'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: params.containsKey('edit')
        ? TreeEditScreen(
            treeCode: 'TREE-A-001',
            health: TreeHealthStatus.healthy,
            grade: TreeGrade.good,
            onSave: (_) async {},
          )
        : const IconsGuideScreen(),
  ));
}
