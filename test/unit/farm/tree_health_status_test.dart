import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:flutter_test/flutter_test.dart';

/// COLOR_BY_AND_REVIEW_PLAN.md H0: health set by approved inspections.
void main() {
  test('every status round-trips through the database value', () {
    for (final status in TreeHealthStatus.values) {
      expect(TreeHealthStatus.fromJson(status.wireValue), status);
    }
    expect(
      TreeHealthStatus.values.map((status) => status.wireValue),
      containsAll(<String>['diseased', 'damaged', 'stunted', 'yellowing']),
    );
  });

  test('a status this version does not know needs the engineer', () {
    expect(
      TreeHealthStatus.fromJson('some_future_status'),
      TreeHealthStatus.needsEngineerReview,
    );
  });
}
