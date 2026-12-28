import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/speech/speech_service.dart';
import 'package:al_wahat_farm_flutter/features/voice/presentation/speech_test_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/speech_fakes.dart';

Widget _app(SpeechService speech, {String language = 'en'}) => MaterialApp(
      theme: AppTheme.light,
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SpeechTestScreen(speech: speech),
    );

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('a picked word is spoken, heard, scored and said back',
      (tester) async {
    _tall(tester);
    final speech = FakeSpeechService(heard: <SpeechHeard>[
      const SpeechHeard(guesses: <SpeechGuess>[
        SpeechGuess('ركاب', 0.82),
        SpeechGuess('رقاب', 0.4),
      ]),
      const SpeechHeard(guesses: <SpeechGuess>[SpeechGuess('رقاب', 0.6)]),
    ]);
    await tester.pumpWidget(_app(speech));
    await tester.pumpAndSettle();

    expect(
        find.text('This browser can turn speech into text.'), findsOneWidget);
    expect(find.text('Arabic voices: Arabic (Egypt)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('speech-test-word-ركاب')));
    await tester.pumpAndSettle();
    expect(speech.spoken, <String>['ركاب']);

    await tester.tap(find.byKey(const Key('speech-test-mic')));
    await tester.pumpAndSettle();
    expect(find.text('Heard right: ركاب'), findsOneWidget);
    expect(find.text('ركاب · 82%'), findsOneWidget);
    expect(speech.spoken.last, 'ركاب');

    await tester.tap(find.byKey(const Key('speech-test-mic')));
    await tester.pumpAndSettle();
    expect(find.text('Not heard as ركاب'), findsOneWidget);
    await tester.scrollUntilVisible(
        find.byKey(const Key('speech-test-tally')), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Right 1 of 2'), findsOneWidget);
    expect(find.text('ركاب: 1/2'), findsOneWidget);
  });

  testWidgets('a blocked microphone says how to allow it, in Arabic too',
      (tester) async {
    _tall(tester);
    final speech = FakeSpeechService(
        heard: <SpeechHeard>[const SpeechHeard(error: 'not-allowed')]);
    await tester.pumpWidget(_app(speech, language: 'ar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('speech-test-mic')));
    await tester.pumpAndSettle();
    expect(
        find.text(
            'الميكروفون محظور. اسمح به لهذا التطبيق من إعدادات الموقع في Chrome.'),
        findsOneWidget);
    expect(find.byKey(const Key('speech-test-tally')), findsNothing);
  });

  testWidgets('without speech recognition the microphone is off',
      (tester) async {
    _tall(tester);
    final speech = FakeSpeechService(
      support: const SpeechSupport(recognition: false, synthesis: true),
      voiceList: const <SpeechVoice>[],
    );
    await tester.pumpWidget(_app(speech));
    await tester.pumpAndSettle();
    expect(
        find.text(
            "This browser can't turn speech into text. Use Chrome on Android."),
        findsOneWidget);
    expect(find.textContaining('No Arabic voice'), findsOneWidget);
    final mic =
        tester.widget<FilledButton>(find.byKey(const Key('speech-test-mic')));
    expect(mic.onPressed, isNull);
    await tester.tap(find.byKey(const Key('speech-test-mic')));
    expect(speech.listens, 0);
  });
}
