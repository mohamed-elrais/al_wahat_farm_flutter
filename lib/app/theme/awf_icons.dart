import 'package:flutter/widgets.dart';

/// The app's own pictures, from assets/fonts/AwfIcons.ttf: palms for the
/// tree grades and some issue types (PALM_ICONS_PLAN.md), and the owner's
/// drawn icons (ICONS_UPDATE_PLAN.md, tool/icons/svg). The font is drawn by
/// tool/icons/build_icons.py; the code points here must match it.
abstract final class AwfIcons {
  static const _family = 'AwfIcons';

  static const gradeVeryWeak = IconData(0xE001, fontFamily: _family);
  static const gradeWeak = IconData(0xE002, fontFamily: _family);
  static const gradeAverage = IconData(0xE003, fontFamily: _family);
  static const gradeGood = IconData(0xE004, fontFamily: _family);
  static const gradeExcellent = IconData(0xE005, fontFamily: _family);

  /// A water drop with a slash: too little water.
  static const issueDry = IconData(0xE010, fontFamily: _family);

  /// A tilted palm in high water.
  static const issueFlood = IconData(0xE011, fontFamily: _family);

  /// A dripper with a slash: a dripper that doesn't work.
  static const issueDripper = IconData(0xE012, fontFamily: _family);
  static const issueWeevil = IconData(0xE015, fontFamily: _family);
  static const issueDwarf = IconData(0xE016, fontFamily: _family);
  static const issueYellow = IconData(0xE017, fontFamily: _family);
  static const issueOther = IconData(0xE018, fontFamily: _family);

  /// A palm with a magnifying glass.
  static const treeInspection = IconData(0xE020, fontFamily: _family);

  /// A dripper on its pipe, with a drop.
  static const dripper = IconData(0xE021, fontFamily: _family);
}
