import 'package:al_wahat_farm_flutter/app/theme/awf_icons.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/dashboard_attention.dart';
import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';
import 'package:al_wahat_farm_flutter/features/inventory/domain/inventory_models.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/issue_workspace.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue.dart';
import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';
import 'package:al_wahat_farm_flutter/features/reviews/domain/engineer_review.dart';
import 'package:al_wahat_farm_flutter/features/schedules/domain/schedule_models.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/farm_task.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:flutter/material.dart';

/// The one fixed icon and colour of every option a user picks or reads, so a
/// worker who can't read the word still recognises it ("blue drop" is always
/// irrigation). Screens never choose their own; see ICONS_AND_COLORS_PLAN.md.
///
/// Rules (tested in test/unit/theme/app_visuals_test.dart):
/// - icon and colour are unique within each set;
/// - the same idea looks the same in every set (pest task = insecticide,
///   and the pest issue too); a slash means missing or broken (no water,
///   a broken dripper), never "against" (ICONS_UPDATE_PLAN.md);
/// - every colour is at least 3:1 against white and the card, so the white
///   glyph inside a badge stays visible. Labels stay ink, never these colours.
@immutable
class OptionVisual {
  const OptionVisual(IconData this.icon, this.color, {this.corner})
      : bars = null;

  /// Severity and priority: 1–4 bars drawn by the app instead of an icon.
  const OptionVisual.bars(int this.bars, this.color)
      : icon = null,
        corner = null;

  final IconData? icon;
  final Color color;
  final int? bars;

  /// A small mark on the badge's corner that sets one option apart from
  /// another with the same picture (a damaged tree vs. a tree).
  final IconData? corner;

  @override
  bool operator ==(Object other) =>
      other is OptionVisual &&
      other.icon == icon &&
      other.color == color &&
      other.bars == bars &&
      other.corner == corner;

  @override
  int get hashCode => Object.hash(icon, color, bars, corner);
}

/// Colours by meaning. A family colour is shared across sets on purpose.
abstract final class OptionColors {
  static const water = Color(0xFF2F6E99);
  static const waterLight = Color(0xFF4F7FA0);
  static const excessWater = Color(0xFF1A7FA6);
  static const dripper = Color(0xFF1F7A74);
  static const fertilizer = Color(0xFF8A5A32);
  static const weed = Color(0xFF5E7A1F);
  static const pest = Color(0xFFB03A2E);
  static const disease = Color(0xFF7B4B94);
  static const tree = Color(0xFF285C36);
  static const treeDamage = Color(0xFFA23B72);
  static const weevil = Color(0xFF5A2318);
  static const yellowLeaves = Color(0xFF94760A);
  static const stunted = Color(0xFF7D5230);
  static const engineer = Color(0xFF3F51A3);
  static const general = Color(0xFF6E7168);
  static const tool = Color(0xFF4A5560);

  // Statuses.
  static const good = Color(0xFF285C36);
  static const approved = Color(0xFF1E6B4A);
  static const working = Color(0xFFC25E2E);
  static const problem = Color(0xFFB03A2E);
  static const waiting = Color(0xFF3F51A3);
  static const draft = Color(0xFF7A7F87);
  static const stopped = Color(0xFF8C8880);
  static const paused = Color(0xFFB07D12);
  static const followUp = Color(0xFFD0612A);

  // Severity and priority, low to urgent.
  static const severity = <Color>[
    Color(0xFF5E7A1F),
    Color(0xFFB07D12),
    Color(0xFFD0612A),
    Color(0xFFA3262A),
  ];
}

/// Colour-by palettes for the farm map (COLOR_BY_AND_REVIEW_PLAN.md C1).
/// Fixed, so the same valve or section always has the same colour.
abstract final class MapPalettes {
  /// Mainline isolation valves ML-01 to ML-10, by number.
  static const isolationValves = <Color>[
    Color(0xFF1F77B4),
    Color(0xFFD62728),
    Color(0xFF2CA02C),
    Color(0xFF9467BD),
    Color(0xFFC96A00),
    Color(0xFF8C564B),
    Color(0xFFC2378F),
    Color(0xFF127F8F),
    Color(0xFF7A8B00),
    Color(0xFF1B3F8B),
  ];

  static const sections = <String, Color>{
    'A': Color(0xFF2E7D32),
    'B': Color(0xFF1565C0),
    'C': Color(0xFFC62828),
    'D': Color(0xFF6A1B9A),
    'E': Color(0xFF8D6E63),
    'F': Color(0xFFD35400),
    'G': Color(0xFF00838F),
    'L': Color(0xFFAD1457),
    'M': Color(0xFF558B2F),
    'N': Color(0xFF4E342E),
    'O': Color(0xFF283593),
    'Q': Color(0xFF9E7700),
  };

  /// A healthy tree with no inspection in the last 14 days: "not known",
  /// lighter than every status colour.
  static const notChecked = Color(0xFFC4BFB5);

  /// Trees on no known valve, zone or section.
  static const unknown = Color(0xFF9D9A93);

  /// Offshoots on a tree (owner only): none, 1, 2–3, 4 or more. Light brown
  /// for none, then teals, apart from the grades' greens; a tree never
  /// counted takes [notChecked].
  static const offshootSteps = <Color>[
    Color(0xFFC9A27A),
    Color(0xFF8FC9BE),
    Color(0xFF3B9A8E),
    Color(0xFF1C5C57),
  ];

  static Color offshoots(int? count) => count == null
      ? notChecked
      : offshootSteps[count <= 0
          ? 0
          : count == 1
              ? 1
              : count <= 3
                  ? 2
                  : 3];

  /// ML-01 -> the first colour; null for any other valve.
  static Color? isolationValve(String assetId) {
    final match = RegExp(r'-ML-(\d+)$').firstMatch(assetId);
    final number = match == null ? null : int.tryParse(match.group(1)!);
    if (number == null || number < 1) return null;
    return isolationValves[(number - 1) % isolationValves.length];
  }

  static Color section(String code) => sections[code] ?? unknown;
}

abstract final class _Family {
  static const irrigation = OptionVisual(Icons.water_drop, OptionColors.water);
  static const fertilizer =
      OptionVisual(Icons.compost, OptionColors.fertilizer);
  static const weed = OptionVisual(Icons.grass, OptionColors.weed);
  static const pest = OptionVisual(Icons.pest_control, OptionColors.pest);
  static const disease = OptionVisual(Icons.coronavirus, OptionColors.disease);
  static const dripper = OptionVisual(AwfIcons.dripper, OptionColors.dripper);
  static const general = OptionVisual(Icons.assignment, OptionColors.general);

  static const draft = OptionVisual(Icons.edit_note, OptionColors.draft);
  static const done = OptionVisual(Icons.check_circle, OptionColors.good);
  static const approved = OptionVisual(Icons.verified, OptionColors.approved);
  static const waiting = OptionVisual(Icons.rate_review, OptionColors.waiting);
  static const returned = OptionVisual(Icons.undo, OptionColors.problem);
  static const cancelled = OptionVisual(Icons.cancel, OptionColors.stopped);
}

OptionVisual _severity(int index) =>
    OptionVisual.bars(index + 1, OptionColors.severity[index]);

extension TaskTypeVisual on TaskType {
  OptionVisual get visual => switch (this) {
        TaskType.irrigation => _Family.irrigation,
        TaskType.fertilization => _Family.fertilizer,
        TaskType.harmfulWeedControl => _Family.weed,
        TaskType.pestControl => _Family.pest,
        TaskType.diseaseControl => _Family.disease,
        TaskType.dripperMaintenance => _Family.dripper,
        TaskType.treeInspection =>
          const OptionVisual(AwfIcons.treeInspection, OptionColors.tree),
        TaskType.engineerReview =>
          const OptionVisual(Icons.engineering, OptionColors.engineer),
        TaskType.general => _Family.general,
      };
}

extension OperationPlanTypeVisual on OperationPlanType {
  OptionVisual get visual => switch (this) {
        OperationPlanType.irrigation => _Family.irrigation,
        OperationPlanType.fertilization => _Family.fertilizer,
        OperationPlanType.harmfulWeedControl => _Family.weed,
        OperationPlanType.pestControl => _Family.pest,
        OperationPlanType.diseaseControl => _Family.disease,
      };
}

/// Tree issues in the colour of their family (water, dripper, weed, pest...):
/// the owner's icons (ICONS_UPDATE_PLAN.md) for water, drippers and the
/// weevil, the weed and pest tasks' own pictures, and palms in the grades'
/// style for the rest (PALM_ICONS_PLAN.md).
extension TreeIssueTypeVisual on TreeIssueType {
  OptionVisual get visual => switch (this) {
        TreeIssueType.insufficientIrrigation =>
          const OptionVisual(AwfIcons.issueDry, OptionColors.water),
        TreeIssueType.excessIrrigation =>
          const OptionVisual(AwfIcons.issueFlood, OptionColors.excessWater),
        TreeIssueType.dripperProblem =>
          const OptionVisual(AwfIcons.issueDripper, OptionColors.dripper),
        TreeIssueType.harmfulWeed => _Family.weed,
        TreeIssueType.pestOrDisease => _Family.pest,
        // Retired; only closed history shows it.
        TreeIssueType.treeDamage => const OptionVisual(
            Icons.park,
            OptionColors.treeDamage,
            corner: Icons.close,
          ),
        TreeIssueType.palmWeevil =>
          const OptionVisual(AwfIcons.issueWeevil, OptionColors.weevil),
        TreeIssueType.dwarfism =>
          const OptionVisual(AwfIcons.issueDwarf, OptionColors.stunted),
        TreeIssueType.yellowLeaves =>
          const OptionVisual(AwfIcons.issueYellow, OptionColors.yellowLeaves),
        TreeIssueType.other =>
          const OptionVisual(AwfIcons.issueOther, OptionColors.general),
      };
}

/// Tree health mirrors the issue that set it (diseased = pest or disease,
/// and so on), so a tree's health and its issue look the same.
extension TreeHealthStatusVisual on TreeHealthStatus {
  OptionVisual get visual => switch (this) {
        TreeHealthStatus.healthy =>
          const OptionVisual(AwfIcons.gradeGood, OptionColors.good),
        TreeHealthStatus.needsMonitoring =>
          const OptionVisual(Icons.visibility, OptionColors.dripper),
        TreeHealthStatus.needsEngineerReview =>
          const OptionVisual(Icons.engineering, OptionColors.engineer),
        TreeHealthStatus.inactive =>
          const OptionVisual(Icons.block, OptionColors.stopped),
        TreeHealthStatus.diseased => TreeIssueType.pestOrDisease.visual,
        TreeHealthStatus.damaged => TreeIssueType.treeDamage.visual,
        TreeHealthStatus.stunted => TreeIssueType.dwarfism.visual,
        TreeHealthStatus.yellowing => TreeIssueType.yellowLeaves.visual,
        TreeHealthStatus.weevilInfested => TreeIssueType.palmWeevil.visual,
      };
}

/// Grades are palms from bent and bare (very weak, red-brown) to full and
/// lush (excellent, deep green), so the picture says the order without
/// colour (PALM_ICONS_PLAN.md).
extension TreeGradeVisual on TreeGrade {
  OptionVisual get visual => switch (this) {
        TreeGrade.veryWeak =>
          const OptionVisual(AwfIcons.gradeVeryWeak, Color(0xFF8E3B2E)),
        TreeGrade.weak =>
          const OptionVisual(AwfIcons.gradeWeak, Color(0xFFD9822B)),
        TreeGrade.average =>
          const OptionVisual(AwfIcons.gradeAverage, Color(0xFFB8963A)),
        TreeGrade.good =>
          const OptionVisual(AwfIcons.gradeGood, Color(0xFF6FA83A)),
        TreeGrade.excellent =>
          const OptionVisual(AwfIcons.gradeExcellent, Color(0xFF1B5E20)),
      };
}

extension IssueSeverityVisual on IssueSeverity {
  OptionVisual get visual => _severity(index);
}

extension TaskPriorityVisual on TaskPriority {
  OptionVisual get visual => _severity(index);
}

extension TaskStatusVisual on TaskStatus {
  OptionVisual get visual => switch (this) {
        TaskStatus.draft => _Family.draft,
        TaskStatus.assigned =>
          const OptionVisual(Icons.assignment_ind, OptionColors.water),
        TaskStatus.inProgress =>
          const OptionVisual(Icons.timelapse, OptionColors.working),
        TaskStatus.completed => _Family.done,
        TaskStatus.needsEngineerReview => _Family.waiting,
        TaskStatus.approved => _Family.approved,
        TaskStatus.returned => _Family.returned,
        TaskStatus.cancelled => _Family.cancelled,
      };
}

extension TreeIssueStatusVisual on TreeIssueStatus {
  OptionVisual get visual => switch (this) {
        TreeIssueStatus.open =>
          const OptionVisual(Icons.report, OptionColors.problem),
        TreeIssueStatus.inReview => _Family.waiting,
        TreeIssueStatus.resolved => _Family.done,
        TreeIssueStatus.dismissed => _Family.cancelled,
      };
}

extension OperationPlanStatusVisual on OperationPlanStatus {
  OptionVisual get visual => switch (this) {
        OperationPlanStatus.draft => _Family.draft,
        OperationPlanStatus.active =>
          const OptionVisual(Icons.play_circle, OptionColors.good),
        OperationPlanStatus.paused =>
          const OptionVisual(Icons.pause_circle, OptionColors.paused),
        OperationPlanStatus.completed =>
          const OptionVisual(Icons.check_circle, OptionColors.water),
        OperationPlanStatus.archived =>
          const OptionVisual(Icons.archive, OptionColors.stopped),
      };
}

extension EngineerReviewDecisionVisual on EngineerReviewDecision {
  OptionVisual get visual => switch (this) {
        EngineerReviewDecision.approved => _Family.approved,
        EngineerReviewDecision.returnedForCorrection => _Family.returned,
        EngineerReviewDecision.followUpRequired =>
          const OptionVisual(Icons.flag, OptionColors.followUp),
      };
}

/// Task history rows, by the same meanings as the statuses.
extension TaskActivityActionVisual on TaskActivityAction {
  OptionVisual get visual => switch (this) {
        TaskActivityAction.created =>
          const OptionVisual(Icons.add_circle, OptionColors.draft),
        TaskActivityAction.assigned =>
          const OptionVisual(Icons.assignment_ind, OptionColors.water),
        TaskActivityAction.unassigned =>
          const OptionVisual(Icons.person_off, OptionColors.stopped),
        TaskActivityAction.started =>
          const OptionVisual(Icons.timelapse, OptionColors.working),
        TaskActivityAction.completed => _Family.done,
        TaskActivityAction.flaggedForReview => _Family.waiting,
        TaskActivityAction.reviewedApproved => _Family.approved,
        TaskActivityAction.reviewedReturned => _Family.returned,
        TaskActivityAction.commented =>
          const OptionVisual(Icons.chat_bubble, OptionColors.general),
        TaskActivityAction.cancelled => _Family.cancelled,
        TaskActivityAction.photoAdded =>
          const OptionVisual(Icons.photo_camera, OptionColors.tool),
      };
}

/// Issue history rows, by the same meanings as the issue statuses.
extension TreeIssueEventTypeVisual on TreeIssueEventType {
  OptionVisual get visual => switch (this) {
        TreeIssueEventType.detected =>
          const OptionVisual(Icons.report, OptionColors.problem),
        TreeIssueEventType.confirmed =>
          const OptionVisual(Icons.fact_check, OptionColors.followUp),
        TreeIssueEventType.notObserved =>
          const OptionVisual(Icons.visibility_off, OptionColors.draft),
        TreeIssueEventType.severityChanged =>
          const OptionVisual(Icons.tune, OptionColors.paused),
        TreeIssueEventType.typeChanged =>
          const OptionVisual(Icons.swap_horiz, OptionColors.paused),
        TreeIssueEventType.resolutionSubmitted => _Family.waiting,
        TreeIssueEventType.resolved => _Family.done,
        TreeIssueEventType.unableToFix =>
          const OptionVisual(Icons.build_circle, OptionColors.water),
        TreeIssueEventType.dismissed => _Family.cancelled,
        TreeIssueEventType.reviewReturned => _Family.returned,
      };
}

/// Stock movements: added is green +, used is orange −, a correction is
/// blue ±, an undone movement grey ↺.
extension InventoryTransactionTypeVisual on InventoryTransactionType {
  OptionVisual get visual => switch (this) {
        InventoryTransactionType.addition =>
          const OptionVisual(Icons.add_circle, OptionColors.good),
        InventoryTransactionType.consumption =>
          const OptionVisual(Icons.remove_circle, OptionColors.working),
        InventoryTransactionType.adjustment =>
          const OptionVisual(Icons.exposure, OptionColors.water),
        InventoryTransactionType.reversal =>
          const OptionVisual(Icons.replay, OptionColors.stopped),
      };
}

/// How a product is applied (managers' schedule form).
extension ApplicationMethodVisual on ApplicationMethod {
  OptionVisual get visual => switch (this) {
        ApplicationMethod.fertigation =>
          const OptionVisual(Icons.opacity, OptionColors.fertilizer),
        ApplicationMethod.soilApplication =>
          const OptionVisual(Icons.landscape, OptionColors.tool),
        ApplicationMethod.foliarSpray =>
          const OptionVisual(Icons.shower, OptionColors.weed),
        ApplicationMethod.manualApplication =>
          const OptionVisual(Icons.pan_tool, OptionColors.general),
      };
}

/// The seeded inventory category codes, in display order.
const inventoryCategoryCodes = <String>[
  'pipe',
  'pipe_joint',
  'dripper',
  'fertilizer',
  'insecticide',
  'herbicide',
  'fungicide',
  'tool',
  'other',
];

/// Seeded categories by code; categories managers add share the "other" look.
OptionVisual inventoryCategoryVisual(String? code) => switch (code) {
      'pipe' => const OptionVisual(Icons.horizontal_rule, OptionColors.water),
      'pipe_joint' =>
        const OptionVisual(Icons.call_split, OptionColors.waterLight),
      'dripper' => _Family.dripper,
      'fertilizer' => _Family.fertilizer,
      'insecticide' => _Family.pest,
      'herbicide' => _Family.weed,
      'fungicide' => _Family.disease,
      'tool' => const OptionVisual(Icons.handyman, OptionColors.tool),
      _ => const OptionVisual(Icons.inventory_2, OptionColors.general),
    };

/// The lines of the owner dashboard's attention list. Issues by severity
/// keep their bars; the rest reuse the picture of what they point at.
extension AttentionKindVisual on AttentionKind {
  OptionVisual get visual => switch (this) {
        AttentionKind.urgentIssues => IssueSeverity.urgent.visual,
        AttentionKind.highIssues => IssueSeverity.high.visual,
        AttentionKind.tasksToReview => TaskStatus.needsEngineerReview.visual,
        AttentionKind.overdueTasks =>
          const OptionVisual(Icons.event_busy, OptionColors.problem),
        AttentionKind.notStarted =>
          const OptionVisual(Icons.hourglass_empty, OptionColors.paused),
        AttentionKind.unfinishedInspection => TaskType.treeInspection.visual,
        AttentionKind.issuesToConfirm =>
          const OptionVisual(Icons.fact_check, OptionColors.disease),
        AttentionKind.unassignedTasks =>
          const OptionVisual(Icons.person_add, OptionColors.water),
        AttentionKind.stuckTasks => TaskStatus.inProgress.visual,
        AttentionKind.issuesWithoutTask =>
          const OptionVisual(Icons.assignment_late, OptionColors.treeDamage),
        AttentionKind.lowStock =>
          const OptionVisual(Icons.inventory_2, OptionColors.fertilizer),
        AttentionKind.blockedRun =>
          const OptionVisual(Icons.block, OptionColors.stopped),
        AttentionKind.noMinimums =>
          const OptionVisual(Icons.tune, OptionColors.general),
      };
}
