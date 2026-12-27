import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_filter.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'package:flutter_test/flutter_test.dart';

TaskFilter parse(String link) =>
    TaskFilter.fromQuery(Uri.parse(link).queryParameters);

void main() {
  test('every status belongs to exactly one choice', () {
    for (final status in TaskStatus.values) {
      expect(
        TaskStatusGroup.values
            .where((group) => group.statuses.contains(status)),
        hasLength(1),
        reason: status.name,
      );
    }
    expect(TaskStatusGroup.of(TaskStatus.assigned), TaskStatusGroup.newTask);
    expect(TaskStatusGroup.of(TaskStatus.draft), TaskStatusGroup.newTask);
    expect(TaskStatusGroup.of(TaskStatus.returned), TaskStatusGroup.inProgress);
    expect(TaskStatusGroup.of(TaskStatus.approved), TaskStatusGroup.done);
  });

  test('a bare address is the default: open work at any date', () {
    final filter = parse('/tasks');
    expect(filter.isDefault, isTrue);
    expect(filter.statuses, TaskFilter.defaultStatuses);
    expect(filter.statuses, isNot(contains(TaskStatusGroup.done)));
    expect(filter.statuses, isNot(contains(TaskStatusGroup.cancelled)));
    expect(filter.location, '/tasks');
  });

  test('reads every parameter and writes the same address back', () {
    const link = '/tasks?status=new,review&date=overdue&person=me'
        '&section=sec-1&type=irrigation,harmful_weed_control'
        '&priority=urgent,high&view=calendar';
    final filter = parse(link);
    expect(filter.statuses,
        <TaskStatusGroup>{TaskStatusGroup.newTask, TaskStatusGroup.review});
    expect(filter.date, TaskDateFilter.overdue);
    expect(filter.person, TaskFilter.me);
    expect(filter.sectionId, 'sec-1');
    expect(filter.types,
        <TaskType>{TaskType.irrigation, TaskType.harmfulWeedControl});
    expect(filter.priorities,
        <TaskPriority>{TaskPriority.urgent, TaskPriority.high});
    expect(filter.calendar, isTrue);
    expect(filter.extraFilterCount, 5);
    expect(filter.location, link);
    expect(parse(filter.location), filter);
  });

  test('unknown or misspelled values are ignored', () {
    final filter = parse(
        '/tasks?status=nonsense&date=yesterday&type=rockets&priority=max');
    expect(filter.isDefault, isTrue);
    expect(parse('/tasks?status=new,bogus').statuses,
        <TaskStatusGroup>{TaskStatusGroup.newTask});
  });

  test('status=all selects every choice', () {
    final filter = parse('/tasks?status=all');
    expect(filter.statuses, TaskStatusGroup.values.toSet());
    expect(filter.location, '/tasks?status=all');
  });

  test('the older focus links become the new filters', () {
    expect(parse('/tasks?focus=overdue').date, TaskDateFilter.overdue);
    expect(parse('/tasks?focus=review').statuses,
        <TaskStatusGroup>{TaskStatusGroup.review});
    final unassigned = parse('/tasks?focus=unassigned');
    expect(unassigned.person, TaskFilter.nobody);
    expect(unassigned.statuses, <TaskStatusGroup>{
      TaskStatusGroup.newTask,
      TaskStatusGroup.inProgress,
    });
    expect(parse('/tasks?focus=in_progress').statuses,
        <TaskStatusGroup>{TaskStatusGroup.inProgress});
    expect(
        TaskFilter.isLegacyQuery(const <String, String>{'focus': 'x'}), isTrue);
    expect(parse('/tasks?focus=overdue').location, '/tasks?date=overdue');
  });

  test('cancelled tasks are for the owner only', () {
    final link = parse('/tasks?status=cancelled');
    expect(link.forRole(FarmRole.owner).statuses,
        <TaskStatusGroup>{TaskStatusGroup.cancelled});
    for (final role in <FarmRole>[
      FarmRole.agriculturalEngineer,
      FarmRole.worker,
      FarmRole.accountant,
      FarmRole.observerOwner,
    ]) {
      expect(link.forRole(role).statuses, TaskFilter.defaultStatuses,
          reason: role.name);
      expect(TaskStatusGroup.cancelled.visibleTo(role), isFalse);
    }
    expect(
      parse('/tasks?status=done,cancelled')
          .forRole(FarmRole.agriculturalEngineer)
          .statuses,
      <TaskStatusGroup>{TaskStatusGroup.done},
    );
  });

  test('clearing keeps the status choice and the view', () {
    final filter =
        parse('/tasks?status=done&date=today&person=p1&view=calendar');
    final cleared = filter.cleared();
    expect(cleared.statuses, <TaskStatusGroup>{TaskStatusGroup.done});
    expect(cleared.calendar, isTrue);
    expect(cleared.extraFilterCount, 0);
  });
}
