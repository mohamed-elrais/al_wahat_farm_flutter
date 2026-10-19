import 'package:al_wahat_farm_flutter/features/reviews/data/engineer_review_repository.dart';
import 'package:al_wahat_farm_flutter/features/reviews/domain/inspection_review.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What `approve_inspection_review` did.
class InspectionApprovalResult {
  const InspectionApprovalResult({
    required this.reviewId,
    this.dismissed = 0,
    this.severityChanged = 0,
    this.waterTaskId,
    this.waterIssueCount = 0,
    this.weedTaskId,
    this.weedIssueCount = 0,
  });

  factory InspectionApprovalResult.fromJson(Map<String, Object?> json) {
    int count(String key) => (json[key] as num?)?.toInt() ?? 0;
    return InspectionApprovalResult(
      reviewId: json['review_id']! as String,
      dismissed: count('dismissed'),
      severityChanged: count('severity_changed'),
      waterTaskId: json['water_task_id'] as String?,
      waterIssueCount: count('water_issue_count'),
      weedTaskId: json['weed_task_id'] as String?,
      weedIssueCount: count('weed_issue_count'),
    );
  }

  final String reviewId;
  final int dismissed;
  final int severityChanged;
  final String? waterTaskId;
  final int waterIssueCount;
  final String? weedTaskId;
  final int weedIssueCount;
}

/// Approves an inspection with the engineer's corrections and creates the
/// work (COLOR_BY_AND_REVIEW_PLAN.md R1). Online only.
abstract interface class InspectionApprovalRepository {
  Future<InspectionApprovalResult> approve({
    required String taskId,
    required List<InspectionIssueDecision> decisions,
    required DateTime scheduledFor,
    required String waterTitle,
    required String weedTitle,
    String? notes,
    String? opId,
  });
}

class SupabaseInspectionApprovalRepository
    implements InspectionApprovalRepository {
  const SupabaseInspectionApprovalRepository(this._client);

  static const rpc = 'approve_inspection_review';

  final SupabaseClient _client;

  @override
  Future<InspectionApprovalResult> approve({
    required String taskId,
    required List<InspectionIssueDecision> decisions,
    required DateTime scheduledFor,
    required String waterTitle,
    required String weedTitle,
    String? notes,
    String? opId,
  }) async {
    try {
      final Object? result = await _client.rpc(
        rpc,
        params: approvalParameters(
          taskId: taskId,
          decisions: decisions,
          scheduledFor: scheduledFor,
          waterTitle: waterTitle,
          weedTitle: weedTitle,
          notes: notes,
          opId: opId,
        ),
      );
      return InspectionApprovalResult.fromJson(
        Map<String, Object?>.from(result! as Map),
      );
    } on PostgrestException catch (error) {
      throw translateReviewError(error);
    }
  }
}

/// The RPC parameters, kept separate for the contract test.
Map<String, Object?> approvalParameters({
  required String taskId,
  required List<InspectionIssueDecision> decisions,
  required DateTime scheduledFor,
  required String waterTitle,
  required String weedTitle,
  String? notes,
  String? opId,
}) {
  final date = scheduledFor.toIso8601String().substring(0, 10);
  final trimmed = notes?.trim();
  return <String, Object?>{
    'p_task_id': taskId,
    'p_decisions': [for (final decision in decisions) decision.toJson()],
    'p_scheduled_for': date,
    'p_water_title': waterTitle,
    'p_weed_title': weedTitle,
    'p_notes': trimmed == null || trimmed.isEmpty ? null : trimmed,
    if (opId != null) 'p_op_id': opId,
  };
}
