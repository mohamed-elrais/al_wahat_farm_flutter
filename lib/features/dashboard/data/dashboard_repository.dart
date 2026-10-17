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
}
