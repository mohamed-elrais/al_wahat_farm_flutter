import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Families bundled with the app (pubspec.yaml).
const bundledFontFamilies = <String>{
  'Inter',
  'LibreBaskerville',
  'NotoSansArabic',
  'Roboto',
  'MaterialIcons',
  'AwfIcons',
};

/// Texts on screen with a character from U+00A0 up that name no bundled
/// font. On the web such text makes the engine fetch a fallback font from
/// Google; the site blocks that, and the failed fetch re-lays out every
/// text without end (the inspection page redrew ten times a second until
/// the iPhone ran out of memory, 2026-10-21).
List<String> textsWithoutBundledFont(WidgetTester tester) {
  final problems = <String>[];
  void visitSpan(InlineSpan span, TextStyle? inherited) {
    final style = inherited?.merge(span.style) ?? span.style;
    if (span is TextSpan) {
      final text = span.text ?? '';
      if (text.runes.any((rune) => rune >= 160)) {
        final families = <String?>[
          style?.fontFamily,
          ...?style?.fontFamilyFallback,
        ];
        if (!families.any(bundledFontFamilies.contains)) {
          problems.add('"$text" family=${style?.fontFamily} '
              'fallback=${style?.fontFamilyFallback}');
        }
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        visitSpan(child, style);
      }
    }
  }

  void visit(RenderObject object) {
    if (object is RenderParagraph) visitSpan(object.text, null);
    object.visitChildren(visit);
  }

  visit(tester.binding.renderView);
  return problems;
}
