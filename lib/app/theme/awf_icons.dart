import 'package:flutter/widgets.dart';

/// The app's own pictures, from assets/fonts/AwfIcons.ttf: palms for the
/// tree grades and the tree issue types (PALM_ICONS_PLAN.md). The font is
/// drawn by tool/icons/build_icons.py; the code points here must match it.
abstract final class AwfIcons {
  static const _family = 'AwfIcons';

  static const gradeVeryWeak = IconData(0xE001, fontFamily: _family);
  static const gradeWeak = IconData(0xE002, fontFamily: _family);
  static const gradeAverage = IconData(0xE003, fontFamily: _family);
  static const gradeGood = IconData(0xE004, fontFamily: _family);
  static const gradeExcellent = IconData(0xE005, fontFamily: _family);

  static const issueDry = IconData(0xE010, fontFamily: _family);
  static const issueFlood = IconData(0xE011, fontFamily: _family);
  static const issueDripper = IconData(0xE012, fontFamily: _family);
  static const issueWeed = IconData(0xE013, fontFamily: _family);
  static const issuePest = IconData(0xE014, fontFamily: _family);
  static const issueWeevil = IconData(0xE015, fontFamily: _family);
  static const issueDwarf = IconData(0xE016, fontFamily: _family);
  static const issueYellow = IconData(0xE017, fontFamily: _family);
  static const issueOther = IconData(0xE018, fontFamily: _family);
}
