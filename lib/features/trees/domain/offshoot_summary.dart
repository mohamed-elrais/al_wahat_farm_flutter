import 'package:al_wahat_farm_flutter/features/farm/domain/farm_hierarchy.dart';

/// The owner's last offshoot count for a tree.
class TreeOffshootCount {
  const TreeOffshootCount({required this.count, required this.countedAt});

  factory TreeOffshootCount.fromJson(Map<String, Object?> json) =>
      TreeOffshootCount(
        count: (json['offshoot_count']! as num).toInt(),
        countedAt: DateTime.parse(json['counted_at']! as String),
      );

  final int count;
  final DateTime countedAt;
}

/// Offshoots counted in one section (OFFSHOOTS_DASHBOARD_PLAN.md).
class SectionOffshoots {
  const SectionOffshoots({
    required this.sectionId,
    required this.code,
    required this.offshoots,
    required this.treesCounted,
    required this.trees,
  });

  final String sectionId;
  final String code;
  final int offshoots;
  final int treesCounted;

  /// Active trees in the section.
  final int trees;

  double get share => trees == 0 ? 0 : treesCounted / trees;
}

/// The owner's offshoot counts added up for the farm, or for one section,
/// from each tree's latest count.
class OffshootSummary {
  const OffshootSummary({
    required this.offshoots,
    required this.treesCounted,
    required this.trees,
    required this.lastCountedAt,
    required this.sections,
  });

  /// [counts] by tree id: each tree's latest count. With [sectionId], only
  /// that section; sections without trees are left out.
  factory OffshootSummary.of(
    Map<String, TreeOffshootCount> counts,
    FarmHierarchy hierarchy, {
    String? sectionId,
  }) {
    final sections = <SectionOffshoots>[];
    var offshoots = 0;
    var counted = 0;
    var trees = 0;
    DateTime? last;
    final ordered = hierarchy.sections.toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    for (final section in ordered) {
      if (!section.isActive) continue;
      if (sectionId != null && section.id != sectionId) continue;
      var sectionOffshoots = 0;
      var sectionCounted = 0;
      var sectionTrees = 0;
      for (final tree in hierarchy.trees) {
        if (!tree.isActive || tree.sectionId != section.id) continue;
        sectionTrees++;
        final count = counts[tree.id];
        if (count == null) continue;
        sectionCounted++;
        sectionOffshoots += count.count;
        if (last == null || count.countedAt.isAfter(last)) {
          last = count.countedAt;
        }
      }
      if (sectionTrees == 0) continue;
      sections.add(SectionOffshoots(
        sectionId: section.id,
        code: section.code,
        offshoots: sectionOffshoots,
        treesCounted: sectionCounted,
        trees: sectionTrees,
      ));
      offshoots += sectionOffshoots;
      counted += sectionCounted;
      trees += sectionTrees;
    }
    return OffshootSummary(
      offshoots: offshoots,
      treesCounted: counted,
      trees: trees,
      lastCountedAt: last,
      sections: List.unmodifiable(sections),
    );
  }

  final int offshoots;
  final int treesCounted;
  final int trees;
  final DateTime? lastCountedAt;
  final List<SectionOffshoots> sections;

  double get share => trees == 0 ? 0 : treesCounted / trees;

  /// Offshoots per counted tree; null before any count.
  double? get average => treesCounted == 0 ? null : offshoots / treesCounted;
}
