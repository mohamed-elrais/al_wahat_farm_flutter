import 'package:al_wahat_farm_flutter/features/trees/domain/tree_photo.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Every photo of a tree, newest first. Online only: the photos themselves
/// need the internet.
abstract interface class TreePhotoRepository {
  Future<List<TreePhoto>> list(String treeId);
}

class SupabaseTreePhotoRepository implements TreePhotoRepository {
  const SupabaseTreePhotoRepository(this._client);

  static const rpc = 'get_tree_photos';

  final SupabaseClient _client;

  /// The app's repository, or null where Supabase isn't set up (tests).
  static TreePhotoRepository? shared() {
    try {
      return SupabaseTreePhotoRepository(Supabase.instance.client);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<TreePhoto>> list(String treeId) async {
    final rows = await _client.rpc<List<dynamic>>(
      rpc,
      params: <String, Object?>{'p_tree_id': treeId},
    ).timeout(const Duration(seconds: 20));
    return rows
        .cast<Map<String, dynamic>>()
        .map((row) => TreePhoto.fromJson(row))
        .toList(growable: false);
  }
}
