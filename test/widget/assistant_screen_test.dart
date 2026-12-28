import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/speech/speech_service.dart';
import 'package:al_wahat_farm_flutter/features/auth/domain/operational_context.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/voice/data/voice_api.dart';
import 'package:al_wahat_farm_flutter/features/voice/presentation/assistant_screen.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/speech_fakes.dart';

final _worker = OperationalContext(
  profile:
      const UserProfile(id: 'worker-1', fullName: 'TEST Ahmed', isActive: true),
  memberships: const <FarmMembership>[
    FarmMembership(
      id: 'm1',
      profileId: 'worker-1',
      role: FarmRole.worker,
      isActive: true,
      farm: FarmSummary(
          id: 'farm-1',
          name: 'TEST Farm',
          code: 'TF',
          timezone: 'Africa/Cairo'),
    ),
  ],
);

class _Asked {
  _Asked(this.text, this.alternatives, this.typed, this.history);

  final String text;
  final List<String> alternatives;
  final bool typed;
  final List<VoiceTurn> history;
}

Widget _app(Widget child) => OperationalContextScope(
      contextData: _worker,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets(
      'a spoken question is sent with its guesses and the answer is said',
      (tester) async {
    _tall(tester);
    final speech = FakeSpeechService(heard: <SpeechHeard>[
      const SpeechHeard(guesses: <SpeechGuess>[
        SpeechGuess('كم كوع عندنا'),
        SpeechGuess('كام كوع عندنا'),
      ]),
      const SpeechHeard(guesses: <SpeechGuess>[SpeechGuess('والركاب؟')]),
    ]);
    final asked = <_Asked>[];
    Future<VoiceAnswer> ask({
      required String farmId,
      required String text,
      List<String> alternatives = const <String>[],
      bool typed = false,
      List<VoiceTurn> history = const <VoiceTurn>[],
    }) async {
      expect(farmId, 'farm-1');
      asked.add(_Asked(text, alternatives, typed, history));
      return VoiceAnswer(
          answer: asked.length == 1 ? 'عندك ١٢ كوع' : 'عندك ٣ ركاب',
          outcome: 'answered',
          used: asked.length,
          limit: 40);
    }

    await tester.pumpWidget(_app(AssistantScreen(speech: speech, ask: ask)));
    await tester.tap(find.byKey(const Key('assistant-mic')));
    await tester.pumpAndSettle();

    expect(asked.single.text, 'كم كوع عندنا');
    expect(asked.single.alternatives, <String>['كام كوع عندنا']);
    expect(asked.single.typed, isFalse);
    // The first time on this phone it says the words go to Google, then the
    // answer.
    expect(speech.spoken, <String>[AssistantLines.googleNotice, 'عندك ١٢ كوع']);
    expect(find.text('عندك ١٢ كوع'), findsOneWidget);
    expect(find.text('1 of 40 questions today'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(googleNoticeKey), isTrue);

    // A follow-up carries the conversation, without the notice.
    await tester.tap(find.byKey(const Key('assistant-mic')));
    await tester.pumpAndSettle();
    expect(asked.last.history.map((t) => '${t.fromUser}:${t.text}'),
        <String>['true:كم كوع عندنا', 'false:عندك ١٢ كوع']);
    expect(speech.spoken.last, 'عندك ٣ ركاب');
    expect(speech.spoken.where((s) => s == AssistantLines.googleNotice),
        hasLength(1));
  });

  testWidgets('the typed box works without speech recognition (iPhone)',
      (tester) async {
    _tall(tester);
    SharedPreferences.setMockInitialValues(
        <String, Object>{googleNoticeKey: true});
    final speech = FakeSpeechService(
        support: const SpeechSupport(recognition: false, synthesis: true));
    final asked = <_Asked>[];
    Future<VoiceAnswer> ask({
      required String farmId,
      required String text,
      List<String> alternatives = const <String>[],
      bool typed = false,
      List<VoiceTurn> history = const <VoiceTurn>[],
    }) async {
      asked.add(_Asked(text, alternatives, typed, history));
      return const VoiceAnswer(answer: 'عندك مهمتين', outcome: 'answered');
    }

    await tester.pumpWidget(_app(AssistantScreen(speech: speech, ask: ask)));
    expect(find.byKey(const Key('assistant-mic')), findsNothing);
    expect(find.byKey(const Key('assistant-no-mic')), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('assistant-typed')), ' أعمل إيه النهارده؟ ');
    await tester.tap(find.byKey(const Key('assistant-send')));
    await tester.pumpAndSettle();
    expect(asked.single.text, 'أعمل إيه النهارده؟');
    expect(asked.single.typed, isTrue);
    expect(speech.spoken, <String>['عندك مهمتين']);
  });

  testWidgets('no internet and a blocked microphone are said out loud',
      (tester) async {
    _tall(tester);
    SharedPreferences.setMockInitialValues(
        <String, Object>{googleNoticeKey: true});
    final speech = FakeSpeechService(heard: <SpeechHeard>[
      const SpeechHeard(error: 'not-allowed'),
      const SpeechHeard(guesses: <SpeechGuess>[SpeechGuess('سؤال')]),
    ]);
    Future<VoiceAnswer> ask({
      required String farmId,
      required String text,
      List<String> alternatives = const <String>[],
      bool typed = false,
      List<VoiceTurn> history = const <VoiceTurn>[],
    }) async =>
        throw const OperationFailure(OperationFailureKind.offline, 'offline');

    await tester.pumpWidget(_app(AssistantScreen(speech: speech, ask: ask)));
    await tester.tap(find.byKey(const Key('assistant-mic')));
    await tester.pumpAndSettle();
    expect(speech.spoken, <String>[AssistantLines.micBlocked]);

    await tester.tap(find.byKey(const Key('assistant-mic')));
    await tester.pumpAndSettle();
    expect(speech.spoken.last, AssistantLines.offline);
    expect(find.text(AssistantLines.offline), findsOneWidget);
  });

  group('changes wait for the green button', () {
    const elbow = VoiceAction(
      id: 'action-1',
      kind: 'stock_out',
      title: 'كوع UPVC لحام 110 مللي',
      summary: 'هسحب ٣ كوع UPVC لحام 110 مللي من المخزن. موافق؟',
      quantity: 3,
      unit: 'piece',
      inStock: 12,
      categoryCode: 'pipe_joint',
    );
    const elbow90 = VoiceAction(
      id: 'action-2',
      kind: 'stock_out',
      title: 'كوع UPVC لحام 90 مللي',
      summary: 'هسحب ٣ كوع ٩٠',
      quantity: 3,
      categoryCode: 'pipe_joint',
    );

    Future<VoiceAnswer> Function({
      required String farmId,
      required String text,
      List<String> alternatives,
      bool typed,
      List<VoiceTurn> history,
    }) offering(List<VoiceAction> actions, String answer) => ({
          required String farmId,
          required String text,
          List<String> alternatives = const <String>[],
          bool typed = false,
          List<VoiceTurn> history = const <VoiceTurn>[],
        }) async =>
            VoiceAnswer(answer: answer, outcome: 'confirm', actions: actions);

    Future<void> askTyped(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(const Key('assistant-typed')), text);
      await tester.tap(find.byKey(const Key('assistant-send')));
      await tester.pumpAndSettle();
    }

    testWidgets('one offer: summary spoken, number shown, green confirms once',
        (tester) async {
      _tall(tester);
      SharedPreferences.setMockInitialValues(
          <String, Object>{googleNoticeKey: true});
      final speech = FakeSpeechService(
          support: const SpeechSupport(recognition: false, synthesis: true));
      final decided = <String>[];
      final gate = Completer<void>();
      await tester.pumpWidget(_app(AssistantScreen(
        speech: speech,
        ask: offering(<VoiceAction>[elbow], elbow.summary),
        decide: (id, {required bool confirm}) async {
          decided.add('$id:$confirm');
          await gate.future;
          return const VoiceAnswer(answer: 'تمام، اتسجل.', outcome: 'done');
        },
      )));
      await askTyped(tester, 'شيل ٣ كوع ١١٠');

      expect(speech.spoken.last, elbow.summary);
      expect(find.byKey(const Key('assistant-confirm-panel')), findsOneWidget);
      expect(find.text('−٣'), findsOneWidget);
      // While the change waits, there is no way to ask something else.
      expect(find.byKey(const Key('assistant-typed')), findsNothing);

      await tester.tap(find.byKey(const Key('assistant-confirm-action-1')));
      await tester.pump();
      // A second tap while it runs does nothing.
      await tester.tap(find.byKey(const Key('assistant-confirm-action-1')),
          warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();

      expect(decided, <String>['action-1:true']);
      expect(speech.spoken.last, 'تمام، اتسجل.');
      expect(find.byKey(const Key('assistant-confirm-panel')), findsNothing);
      expect(find.byKey(const Key('assistant-typed')), findsOneWidget);
    });

    testWidgets('two matching items: a green button each, red cancels both',
        (tester) async {
      _tall(tester);
      SharedPreferences.setMockInitialValues(
          <String, Object>{googleNoticeKey: true});
      final speech = FakeSpeechService(
          support: const SpeechSupport(recognition: false, synthesis: true));
      final decided = <String>[];
      await tester.pumpWidget(_app(AssistantScreen(
        speech: speech,
        ask: offering(<VoiceAction>[elbow, elbow90],
            'لقيت أكتر من صنف. اختار الصورة الصح، أو دوس الأحمر.'),
        decide: (id, {required bool confirm}) async {
          decided.add('$id:$confirm');
          return const VoiceAnswer(
              answer: 'تمام، لغيته.', outcome: 'cancelled');
        },
      )));
      await askTyped(tester, 'شيل ٣ كعاب');

      expect(
          find.byKey(const Key('assistant-confirm-action-1')), findsOneWidget);
      expect(
          find.byKey(const Key('assistant-confirm-action-2')), findsOneWidget);
      await tester.tap(find.byKey(const Key('assistant-cancel')));
      await tester.pumpAndSettle();
      expect(decided, <String>['action-1:false']);
      expect(speech.spoken.last, 'تمام، لغيته.');
    });

    testWidgets('an offer nobody answers expires and says so', (tester) async {
      _tall(tester);
      SharedPreferences.setMockInitialValues(
          <String, Object>{googleNoticeKey: true});
      final speech = FakeSpeechService(
          support: const SpeechSupport(recognition: false, synthesis: true));
      await tester.pumpWidget(_app(AssistantScreen(
        speech: speech,
        ask: offering(<VoiceAction>[elbow], elbow.summary),
        decide: (id, {required bool confirm}) async =>
            fail('nothing should be decided'),
      )));
      await askTyped(tester, 'شيل ٣ كوع');
      expect(find.byKey(const Key('assistant-confirm-panel')), findsOneWidget);

      await tester.pump(offerFallback + const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('assistant-confirm-panel')), findsNothing);
      expect(speech.spoken.last, AssistantLines.expired);
    });
  });
}
