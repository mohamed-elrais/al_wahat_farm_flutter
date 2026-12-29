import 'dart:async';

import 'package:al_wahat_farm_flutter/app/route_unavailable_screen.dart';
import 'package:al_wahat_farm_flutter/core/config/app_config.dart';
import 'package:al_wahat_farm_flutter/core/logging/safe_log.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/login_screen.dart';
import 'package:al_wahat_farm_flutter/features/home/presentation/home_screen.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_item_form_screen.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_item_screen.dart';
import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_screen.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_create_screen.dart';
import 'package:al_wahat_farm_flutter/features/inspections/presentation/inspection_runner_screen.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_detail_screen.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_report_screen.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issue_workspace_controller.dart';
import 'package:al_wahat_farm_flutter/features/issues/presentation/issues_screen.dart';
import 'package:al_wahat_farm_flutter/features/map/domain/map_filter.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_painter.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/farm_map_screen.dart';
import 'package:al_wahat_farm_flutter/features/map/presentation/scanner_screen.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/notifications_screen.dart';
import 'package:al_wahat_farm_flutter/features/profile/presentation/icons_guide_screen.dart';
import 'package:al_wahat_farm_flutter/features/profile/presentation/profile_screen.dart';
import 'package:al_wahat_farm_flutter/features/reviews/presentation/review_detail_screen.dart';
import 'package:al_wahat_farm_flutter/features/reviews/presentation/review_queue_screen.dart';
import 'package:al_wahat_farm_flutter/features/schedules/presentation/schedule_detail_screen.dart';
import 'package:al_wahat_farm_flutter/features/schedules/presentation/schedule_form_screen.dart';
import 'package:al_wahat_farm_flutter/features/schedules/presentation/schedules_screen.dart';
import 'package:al_wahat_farm_flutter/features/sync/presentation/failed_ops_screen.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_filter.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/tasks_screen.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_create_screen.dart';
import 'package:al_wahat_farm_flutter/features/tasks/presentation/task_detail_screen.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_detail_screen.dart';
import 'package:al_wahat_farm_flutter/features/trees/presentation/tree_link_screen.dart';
import 'package:al_wahat_farm_flutter/features/voice/presentation/assistant_screen.dart';
import 'package:al_wahat_farm_flutter/features/voice/presentation/speech_test_screen.dart';
import 'package:al_wahat_farm_flutter/core/widgets/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

GoRouter createRouter(AppConfig config) {
  final refresh = _AuthListenable(config);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) => authRedirect(
      configured: config.isConfigured,
      signedIn: config.isConfigured &&
          Supabase.instance.client.auth.currentSession != null,
      matchedLocation: state.matchedLocation,
      uri: state.uri,
    ),
    routes: <RouteBase>[
      GoRoute(path: '/splash', builder: (_, __) => const _SplashScreen()),
      // The bare site address (al-wahat-farm.pages.dev/#/), which the browser
      // asks for when the address changes in an open tab or a tab is
      // restored: it showed "Route unavailable: /" to anyone signed in
      // (2026-10-22). authRedirect sends it on like the splash screen.
      GoRoute(path: '/', redirect: (_, __) => '/splash'),
      GoRoute(
        path: '/login',
        builder: (_, __) => LoginScreen(config: config),
      ),
      // A printed tree label read with the phone's camera; the host
      // redirects /t/<token> here (tool/hosting/_redirects).
      GoRoute(
        path: '/t/:token',
        builder: (_, state) =>
            TreeLinkScreen(token: state.pathParameters['token']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, navigationShell) => AuthenticatedGate(
          child: AppShell(navigationShell: navigationShell),
        ),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
              GoRoute(
                path: '/issues',
                builder: (_, state) => IssuesScreen(
                  link: IssueLink.fromQuery(state.uri.queryParameters),
                ),
                routes: <RouteBase>[
                  GoRoute(
                    path: ':issueId',
                    builder: (_, state) => IssueDetailScreen(
                      issueId: state.pathParameters['issueId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/map',
                builder: (_, state) => FarmMapScreen(
                  focus: state.uri.queryParameters['focus'],
                  linkColorBy: state.uri.queryParameters['issues'] == '1'
                      ? MapColorBy.issues
                      : MapColorBy.values
                          .where((mode) =>
                              mode.name == state.uri.queryParameters['color'])
                          .firstOrNull,
                  linkIssueTime:
                      IssueTime.fromLink(state.uri.queryParameters['past']),
                ),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'tree/:treeId',
                    builder: (_, state) => TreeDetailScreen(
                      treeId: state.pathParameters['treeId']!,
                    ),
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'report-issue',
                        builder: (_, state) => IssueReportScreen(
                          treeId: state.pathParameters['treeId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(path: '/scan', builder: (_, __) => const ScannerScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/tasks',
                builder: (_, state) {
                  // Only the list's own address carries its filters; a
                  // task's address (/tasks/<id>) keeps the list as it is.
                  final query = state.uri.path == '/tasks'
                      ? state.uri.queryParameters
                      : const <String, String>{};
                  return TasksScreen(
                    initialFilter:
                        query.isEmpty ? null : TaskFilter.fromQuery(query),
                    legacyLink: TaskFilter.isLegacyQuery(query),
                  );
                },
                routes: <RouteBase>[
                  GoRoute(
                    path: 'create',
                    builder: (_, state) => TaskCreateScreen(
                      initialTreeId: state.uri.queryParameters['treeId'],
                      initialZoneId: state.uri.queryParameters['zoneId'],
                      initialSectionId: state.uri.queryParameters['sectionId'],
                    ),
                  ),
                  GoRoute(
                    path: 'create-inspection',
                    builder: (_, state) => InspectionCreateScreen(
                      initialSectionId: state.uri.queryParameters['sectionId'],
                    ),
                  ),
                  GoRoute(
                    path: 'reviews',
                    builder: (_, __) => const ReviewQueueScreen(),
                    routes: <RouteBase>[
                      GoRoute(
                        path: ':taskId',
                        builder: (_, state) => ReviewDetailScreen(
                          taskId: state.pathParameters['taskId']!,
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: ':taskId',
                    builder: (_, state) => TaskDetailScreen(
                      taskId: state.pathParameters['taskId']!,
                    ),
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'inspection',
                        builder: (_, state) => InspectionRunnerScreen(
                          taskId: state.pathParameters['taskId']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/more',
                builder: (_, __) => const ProfileScreen(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'failed-ops',
                    builder: (_, __) => const FailedOpsScreen(),
                  ),
                  GoRoute(
                    path: 'icons',
                    builder: (_, __) => const IconsGuideScreen(),
                  ),
                  // Hidden (no link in the app): checks a phone's speech
                  // before the voice assistant goes live (VOICE_ASSISTANT.md).
                  GoRoute(
                    path: 'speech-test',
                    builder: (_, __) => const SpeechTestScreen(),
                  ),
                  GoRoute(
                    path: 'assistant',
                    builder: (_, __) => const AssistantScreen(),
                    routes: <RouteBase>[
                      // The live trial (VOICE_ASSISTANT.md, "7. Live trial").
                      GoRoute(
                        path: 'live',
                        builder: (_, __) => const LiveAssistantScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'notifications',
                    builder: (_, __) => const NotificationsScreen(),
                  ),
                  GoRoute(
                    path: 'schedules',
                    builder: (_, __) => const SchedulesScreen(),
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'new',
                        // ?copy=<planId> starts from an existing schedule.
                        builder: (_, state) => ScheduleFormScreen(
                          copyFromId: state.uri.queryParameters['copy'],
                        ),
                      ),
                      GoRoute(
                        path: ':planId',
                        builder: (_, state) => ScheduleDetailScreen(
                          planId: state.pathParameters['planId']!,
                        ),
                        routes: <RouteBase>[
                          GoRoute(
                            path: 'edit',
                            builder: (_, state) => ScheduleFormScreen(
                              planId: state.pathParameters['planId'],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'inventory',
                    builder: (_, __) => const InventoryScreen(),
                    routes: <RouteBase>[
                      GoRoute(
                        path: 'new',
                        builder: (_, __) => const InventoryItemFormScreen(),
                      ),
                      GoRoute(
                        path: 'item/:itemId',
                        builder: (_, state) => InventoryItemScreen(
                          itemId: state.pathParameters['itemId']!,
                        ),
                        routes: <RouteBase>[
                          GoRoute(
                            path: 'edit',
                            builder: (_, state) => InventoryItemFormScreen(
                              itemId: state.pathParameters['itemId'],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (_, state) => RouteUnavailableScreen(path: state.uri.path),
  );
}

/// Signed-out visitors go to the login screen, which keeps the address they
/// opened (a tree label or a notification link) in `?from=` so signing in
/// lands there instead of on Home.
@visibleForTesting
String? authRedirect({
  required bool configured,
  required bool signedIn,
  required String matchedLocation,
  required Uri uri,
}) {
  if (matchedLocation == '/splash' || matchedLocation == '/') {
    return signedIn ? '/home' : '/login';
  }
  if (matchedLocation == '/login') {
    if (!signedIn) return null;
    return _safeReturnPath(uri.queryParameters['from']) ?? '/home';
  }
  if (signedIn) return null;
  if (!configured) return '/login';
  final from = _safeReturnPath(uri.toString());
  return from == null
      ? '/login'
      : Uri(path: '/login', queryParameters: <String, String>{'from': from})
          .toString();
}

/// An in-app path to return to after login, or null for anything else (an
/// outside address, the login or splash screen itself).
String? _safeReturnPath(String? path) {
  if (path == null || !path.startsWith('/') || path.startsWith('//')) {
    return null;
  }
  final location = Uri.tryParse(path)?.path;
  if (location == null || location == '/' || location == '/login') return null;
  if (location == '/splash') return null;
  return path;
}

class _AuthListenable extends ChangeNotifier {
  _AuthListenable(AppConfig config) {
    if (config.isConfigured) {
      _subscription = Supabase.instance.client.auth.onAuthStateChange.listen(
        (_) => notifyListeners(),
        // gotrue reports a failed token refresh (for example while offline)
        // as an error on this stream and retries by itself; the session is
        // kept. Without this handler each failure is an uncaught error.
        onError: (Object error) => SafeLog.event(
          'auth_state_error',
          data: <String, Object?>{'error': error.runtimeType},
        ),
      );
    }
  }

  StreamSubscription<AuthState>? _subscription;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
