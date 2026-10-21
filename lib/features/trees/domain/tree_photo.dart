import 'package:al_wahat_farm_flutter/features/issues/domain/tree_issue_draft.dart';

/// Where a tree's photo was taken.
enum TreePhotoSource {
  /// While inspecting the tree.
  inspection,

  /// On an issue's own report or review.
  issue,

  /// On a task aimed at this tree alone.
  task;

  static TreePhotoSource fromJson(String? value) => switch (value) {
        'inspection' => inspection,
        'issue' => issue,
        _ => task,
      };
}

/// One photo of a tree, as `get_tree_photos` returns it
/// (TREES_AND_WALK_PLAN.md).
class TreePhoto {
  const TreePhoto({
    required this.id,
    required this.storagePath,
    required this.source,
    this.issueType,
    this.taskId,
    this.takenAt,
    this.takenBy,
    this.caption,
  });

  factory TreePhoto.fromJson(Map<String, Object?> json) {
    final issueType = json['issue_type'] as String?;
    final takenAt = json['taken_at'] as String?;
    final caption = (json['caption'] as String?)?.trim();
    return TreePhoto(
      id: json['photo_id']! as String,
      storagePath: json['storage_path']! as String,
      source: TreePhotoSource.fromJson(json['source'] as String?),
      issueType: issueType == null ? null : TreeIssueType.fromJson(issueType),
      taskId: json['task_id'] as String?,
      takenAt: takenAt == null ? null : DateTime.parse(takenAt),
      takenBy: json['taken_by'] as String?,
      caption: caption == null || caption.isEmpty ? null : caption,
    );
  }

  final String id;
  final String storagePath;
  final TreePhotoSource source;
  final TreeIssueType? issueType;
  final String? taskId;
  final DateTime? takenAt;
  final String? takenBy;
  final String? caption;
}
