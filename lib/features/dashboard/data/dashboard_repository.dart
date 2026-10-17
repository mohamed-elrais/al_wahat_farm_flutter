import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/features/dashboard/domain/owner_dashboard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class DashboardRepository {
  /// The owner dashboard for [farmId], narrowed to [sectionId] when given;
  /// trends cover the last [periodDays] days.
  Future<OwnerDashboard> load(
    String farmId, {
    String? sectionId,
    int periodDays = 7,
  });

  /// One assigned task for [issueIds] (confirmed, open, not on another
  /// task); returns the new task's id. Online only.
  Future<String> createFixTask({
    required List<String> issueIds,
    required String assigneeProfileId,
    required String title,
    DateTime? scheduledFor,
    String? opId,
  });
}

class SupabaseDashboardRepository implements DashboardRepository {
  const SupabaseDashboardRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<OwnerDashboard> load(
    String farmId, {
    String? sectionId,
    int periodDays = 7,
  }) async {
    try {
      final result = await _client.rpc<Object?>(
        'get_owner_dashboard',
        params: <String, Object?>{
          'p_farm_id': farmId,
          'p_section_id': sectionId,
          'p_period_days': periodDays,
        },
      );
      return OwnerDashboard.fromJson(
        Map<String, Object?>.from(result! as Map),
      );
    } on PostgrestException catch (error) {
      throw OperationFailure(
        error.code == '42501'
            ? OperationFailureKind.authorization
            : OperationFailureKind.unexpected,
        'The dashboard could not be loaded.',
        cause: error,
      );
    }
  }

  @override
  Future<String> createFixTask({
    required List<String> issueIds,
    required String assigneeProfileId,
    required String title,
    DateTime? scheduledFor,
    String? opId,
  }) async {
    try {
      final result = await _client.rpc<Object?>(
        'create_issue_fix_task',
        params: <String, Object?>{
          'p_tree_issue_ids': issueIds,
          'p_assignee_profile_id': assigneeProfileId,
          'p_title': title,
          'p_scheduled_for': scheduledFor == null
              ? null
              : '${scheduledFor.year.toString().padLeft(4, '0')}-'
                  '${scheduledFor.month.toString().padLeft(2, '0')}-'
                  '${scheduledFor.day.toString().padLeft(2, '0')}',
          'p_op_id': opId,
        },
      );
      return result! as String;
    } on PostgrestException catch (error) {
      throw OperationFailure(
        switch (error.code) {
          '42501' => OperationFailureKind.authorization,
          '23505' => OperationFailureKind.conflict,
          '23514' => OperationFailureKind.invalidInput,
          _ => OperationFailureKind.unexpected,
        },
        error.message,
        cause: error,
      );
    }
  }
}
