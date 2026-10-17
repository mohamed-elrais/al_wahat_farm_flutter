import 'package:al_wahat_farm_flutter/features/dashboard/data/dashboard_repository.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';

/// A dashboard shaped like `get_owner_dashboard`'s answer: two sections
/// (A checked, B never), one line problem zone, two people.
Map<String, Object?> dashboardJson({
  bool afterCutoff = true,
  int urgent = 2,
  String? sectionId,
}) =>
    <String, Object?>{
      'generated_at': '2026-10-17T07:42:00Z',
      'section_id': sectionId,
      'attention': <String, Object?>{
        'urgent_issues': urgent,
        'high_issues': 0,
        'urgent_high_unassigned': urgent,
        'issues_to_confirm': 3,
        'issues_without_task': 4,
        'tasks_to_review': 1,
        'overdue_tasks': 5,
        'unassigned_tasks': 0,
        'stuck_tasks': 0,
        'items_without_minimum': 6,
        'unfinished_inspections': <Object?>[
          <String, Object?>{
            'session_id': 'session-c',
            'task_id': 'task-c',
            'section_id': 'section-c',
            'section_code': 'C',
            'status': 'in_progress',
            'inspected_trees': 1,
            'total_trees': 185,
            'inspector_name': 'Owner',
            'last_activity_at': '2026-09-05T20:40:45Z',
          },
        ],
        'low_stock': <Object?>[
          <String, Object?>{
            'item_id': 'item-1',
            'name': 'Potassium',
            'unit': 'kilogram',
            'quantity': 8.0,
            'minimum_stock': 12.0,
          },
        ],
        'blocked_runs': <Object?>[],
      },
      'today': <String, Object?>{
        'date': '2026-10-17',
        'local_time': '10:42',
        'after_no_activity_cutoff': afterCutoff,
        'total': 4,
        'done': 1,
        'in_progress': 1,
        'not_started': 2,
        'people': <Object?>[
          <String, Object?>{
            'profile_id': 'worker-1',
            'full_name': 'Hassan Worker',
            'phone_number': '0110 560',
            'role': 'worker',
            'today_total': 2,
            'today_done': 1,
            'in_progress': 1,
            'open_total': 3,
            'overdue': 1,
            'last_activity_today': '2026-10-17T07:32:00Z',
            'last_inspection_today': null,
          },
          <String, Object?>{
            'profile_id': 'worker-2',
            'full_name': 'Saghir Worker',
            'phone_number': null,
            'role': 'worker',
            'today_total': 2,
            'today_done': 0,
            'in_progress': 0,
            'open_total': 2,
            'overdue': 0,
            'last_activity_today': null,
            'last_inspection_today': null,
          },
        ],
      },
      'coverage': <String, Object?>{
        'check_days': 14,
        'total_trees': 400,
        'checked_recently': 100,
        'ever_checked': 300,
        'next_section_id': 'section-b',
        'sections': <Object?>[
          <String, Object?>{
            'section_id': 'section-a',
            'code': 'A',
            'trees': 300,
            'checked_recently': 100,
            'ever_checked': 300,
            'last_checked_at': '2026-10-15T09:00:00Z',
            'last_full_inspection_at': '2026-10-15T09:00:00Z',
            'trees_with_issues': 30,
            'open_issues': 33,
          },
          <String, Object?>{
            'section_id': 'section-b',
            'code': 'B',
            'trees': 100,
            'checked_recently': 0,
            'ever_checked': 0,
            'last_checked_at': null,
            'last_full_inspection_at': null,
            'trees_with_issues': 0,
            'open_issues': 0,
          },
        ],
      },
      'issues': <String, Object?>{
        'open_total': 33,
        'trees_with_issues': 30,
        'in_review': 3,
        'by_severity': <String, Object?>{
          'urgent': urgent,
          'high': 0,
          'medium': 10,
          'low': 21 - urgent,
        },
        'by_type': <String, Object?>{
          'harmful_weed': 12,
          'clogged_dripper': 6,
          'leak_or_dripper_damage': 2,
          'insufficient_irrigation': 9,
          'pest_or_disease': 4,
        },
      },
      'focus': <Object?>[
        <String, Object?>{
          'zone_id': 'zone-1',
          'zone_code': 'IRR-ZCV-A-SM01-05',
          'section_id': 'section-a',
          'section_code': 'A',
          'trees': 20,
          'open_issues': 6,
          'trees_with_issues': 6,
          'water_trees': 6,
          'urgent': 1,
          'high': 0,
          'medium': 1,
          'low': 4,
          'old_issues': 6,
          'score': 23,
          'line_problem': true,
          'main_type': 'insufficient_irrigation',
          'last_checked_at': '2026-09-03T08:29:18Z',
          'assignable_issue_ids': <Object?>['issue-1', 'issue-2'],
        },
      ],
      'period': <String, Object?>{
        'days': 7,
        'found': 11,
        'fixed': 2,
        'dismissed': 1,
        'found_before': 4,
        'fixed_before': 0,
        'avg_days_to_fix': 3.5,
        'tasks_done': 4,
        'tasks_done_on_time': 3,
        'tasks_done_with_date': 4,
        'tasks_returned': 1,
        'tasks_reviewed': 2,
        'weeks': <Object?>[
          <String, Object?>{'ends_on': '2026-09-26', 'open': 20, 'found': 0, 'fixed': 0},
          <String, Object?>{'ends_on': '2026-10-03', 'open': 24, 'found': 4, 'fixed': 0},
          <String, Object?>{'ends_on': '2026-10-10', 'open': 24, 'found': 0, 'fixed': 0},
          <String, Object?>{'ends_on': '2026-10-17', 'open': 33, 'found': 11, 'fixed': 2},
        ],
      },
      'coming': <Object?>[
        <String, Object?>{
          'operation_plan_id': 'plan-1',
          'title': 'Morning irrigation',
          'operation_type': 'irrigation',
          'operation_date': '2026-10-18',
          'targets': 1,
          'farm_wide': true,
          'generated': 0,
          'assignee_count': 0,
          'inventory_item_id': null,
          'stock_short': false,
        },
        <String, Object?>{
          'operation_plan_id': 'plan-2',
          'title': 'Urea round',
          'operation_type': 'fertilization',
          'operation_date': '2026-10-20',
          'targets': 2,
          'farm_wide': false,
          'generated': 0,
          'assignee_count': 2,
          'inventory_item_id': 'item-2',
          'stock_short': true,
        },
      ],
    };

class FakeDashboardRepository implements DashboardRepository {
  FakeDashboardRepository([Map<String, Object?>? json])
      : json = json ?? dashboardJson();

  Map<String, Object?> json;
  Object? failure;
  int calls = 0;
  String? lastSectionId;
  int? lastPeriod;

  @override
  Future<OwnerDashboard> load(
    String farmId, {
    String? sectionId,
    int periodDays = 7,
  }) async {
    calls++;
    lastSectionId = sectionId;
    lastPeriod = periodDays;
    if (failure != null) throw failure!;
    return OwnerDashboard.fromJson(<String, Object?>{
      ...json,
      'section_id': sectionId,
    });
  }

  final List<Map<String, Object?>> fixTasks = <Map<String, Object?>>[];

  @override
  Future<String> createFixTask({
    required List<String> issueIds,
    required String assigneeProfileId,
    required String title,
    DateTime? scheduledFor,
    String? opId,
  }) async {
    if (failure != null) throw failure!;
    fixTasks.add(<String, Object?>{
      'issueIds': issueIds,
      'assignee': assigneeProfileId,
      'title': title,
      'scheduledFor': scheduledFor,
      'opId': opId,
    });
    return 'fix-task-${fixTasks.length}';
  }
}

/// Sections A and B with one tree each, and an empty section E.
FarmHierarchy dashboardHierarchy() {
  const stamp = '2026-08-29T00:00:00.000Z';
  Map<String, Object?> section(String id, String code, int order) =>
      <String, Object?>{
        'id': id,
        'farm_id': 'farm',
        'code': code,
        'name': 'Section $code',
        'sort_order': order,
        'is_active': true,
        'created_at': stamp,
        'updated_at': stamp,
      };
  Map<String, Object?> tree(String id, String sectionId) => <String, Object?>{
        'id': id,
        'farm_id': 'farm',
        'section_id': sectionId,
        'tree_code': id,
        'health_status': 'healthy',
        'type': 'medjool',
        'is_active': true,
        'created_at': stamp,
        'updated_at': stamp,
      };
  return FarmHierarchy(
    farmId: 'farm',
    sections: <FarmSection>[
      FarmSection.fromJson(section('section-a', 'A', 1)),
      FarmSection.fromJson(section('section-b', 'B', 2)),
      FarmSection.fromJson(section('section-e', 'E', 5)),
    ],
    zones: const <IrrigationZone>[],
    trees: <FarmTreeRecord>[
      FarmTreeRecord.fromJson(tree('tree-a', 'section-a')),
      FarmTreeRecord.fromJson(tree('tree-b', 'section-b')),
    ],
  );
}
