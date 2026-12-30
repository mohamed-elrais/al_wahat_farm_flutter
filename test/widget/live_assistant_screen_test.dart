import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/live/live_voice.dart';
import 'package:al_wahat_farm_flutter/features/auth/domain/operational_context.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/voice/data/voice_api.dart';
import 'package:al_wahat_farm_flutter/features/voice/presentation/assistant_screen.dart';
import 'package:al_wahat_farm_flutter/shared/models/farm_role.dart';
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

class _FakeLive implements LiveVoice {
  _FakeLive({this.supported = true, this.startError});

  @override
  final bool supported;
  final String? startError;
  int prepares = 0;
  Map<String, Object?>? config;
  void Function(LiveEvent event)? onEvent;
  final List<String> notified = <String>[];
  int stops = 0;

  void emit(Map<String, Object?> event) => onEvent!(LiveEvent(
        type: event['type']! as String,
        state: event['state'] as String?,
        text: event['text'] as String?,
        isFinal: event['final'] == true,
        reason: event['reason'] as String?,
        data: event,
      ));

  @override
  void prepare() => prepares += 1;

  @override
  Future<LiveFailure?> start(Map<String, Object?> config,
      void Function(LiveEvent event) onEvent) async {
    this.config = config;
    this.onEvent = onEvent;
    return startError == null
        ? null
        : LiveFailure(startError!, 'NotAllowedError: Permission denied');
  }

  @override
  void stop() {
    stops += 1;
    emit(<String, Object?>{'type': 'ended', 'reason': 'user'});
  }

  @override
  void notify(String text) => notified.add(text);
}

class _FakeAudioFailure extends _FakeLive {
  @override
  Future<LiveFailure?> start(Map<String, Object?> config,
      void Function(LiveEvent event) onEvent) async {
    this.config = config;
    this.onEvent = onEvent;
    return const LiveFailure('audio', 'SecurityError: Not allowed by CSP');
  }
}

LiveStart _session() => LiveStart(
      json: const <String, Object?>{
        'outcome': 'live',
        'provider': 'gemini',
        'voiceLogId': 'log-1',
        'maxSeconds': 300,
        'session': <String, Object?>{'url': 'wss://x', 'token': 'TEST-token'},
      },
      accessToken: 'TEST-login',
      toolUrl: Uri.parse('https://al-wahat-farm.pages.dev/api/voice/live/tool'),
      endUrl: Uri.parse('https://al-wahat-farm.pages.dev/api/voice/live/end'),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(
      <String, Object>{googleNoticeKey: true}));

  testWidgets(
      'one tap opens a live session; an offered change waits for the green button',
      (tester) async {
    _tall(tester);
    final live = _FakeLive();
    final speech = FakeSpeechService();
    final decided = <String>[];
    await tester.pumpWidget(_app(LiveAssistantScreen(
      live: live,
      speech: speech,
      startLive: (farmId) async {
        expect(farmId, 'farm-1');
        return _session();
      },
      decide: (id, {required bool confirm}) async {
        decided.add('$id:$confirm');
        return const VoiceAnswer(
            answer: 'تمام، اتسحب ٣ كوع.', outcome: 'confirmed');
      },
    )));
    expect(find.text(LiveLines.tapToStart), findsOneWidget);

    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    expect(live.config!['farmId'], 'farm-1');
    expect(live.config!['voiceLogId'], 'log-1');
    expect(live.config!['accessToken'], 'TEST-login');
    expect(live.config!['toolUrl'],
        'https://al-wahat-farm.pages.dev/api/voice/live/tool');
    expect(live.config!['bargeIn'], isFalse);
    expect(live.prepares, 1);
    expect(find.text(LiveLines.listening), findsOneWidget);

    live.emit(
        <String, Object?>{'type': 'heard', 'text': 'شيل ٣', 'final': false});
    await tester.pump();
    expect(find.text('شيل ٣'), findsOneWidget);
    live.emit(<String, Object?>{
      'type': 'heard',
      'text': 'شيل ٣ كوع ١١٠',
      'final': true
    });
    live.emit(<String, Object?>{'type': 'state', 'state': 'speaking'});
    live.emit(<String, Object?>{
      'type': 'said',
      'text': 'هسحب ٣ كوع. اضغط الأخضر.',
      'final': true
    });
    live.emit(<String, Object?>{
      'type': 'offer',
      'answer': 'هسحب ٣ كوع. موافق؟',
      'expiresAt': DateTime.now()
          .add(const Duration(minutes: 2))
          .toUtc()
          .toIso8601String(),
      'actions': <Object?>[
        <String, Object?>{
          'id': 'action-1',
          'kind': 'stock_out',
          'title': 'كوع UPVC 110',
          'summary': 'هسحب ٣ كوع. موافق؟',
          'quantity': 3,
        },
      ],
    });
    await tester.pump();
    expect(find.text('شيل ٣ كوع ١١٠'), findsOneWidget);
    expect(find.text('هسحب ٣ كوع. اضغط الأخضر.'), findsOneWidget);
    expect(find.text(LiveLines.speaking), findsNothing);
    expect(find.byKey(const Key('assistant-confirm-panel')), findsOneWidget);

    await tester.tap(find.byKey(const Key('assistant-confirm-action-1')));
    await tester.pumpAndSettle();
    expect(decided, <String>['action-1:true']);
    // The live model is told, so it says the result in its own voice.
    expect(live.notified, <String>['تمام، اتسحب ٣ كوع.']);
    expect(speech.spoken, isEmpty);
    expect(find.byKey(const Key('assistant-confirm-panel')), findsNothing);

    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    expect(live.stops, 1);
    expect(find.text(LiveLines.tapToStart), findsOneWidget);
  });

  testWidgets('a watering schedule is offered with its lines and no number',
      (tester) async {
    _tall(tester);
    final live = _FakeLive();
    final decided = <String>[];
    await tester.pumpWidget(_app(LiveAssistantScreen(
      live: live,
      speech: FakeSpeechService(),
      startLive: (_) async => _session(),
      decide: (id, {required bool confirm}) async {
        decided.add('$id:$confirm');
        return const VoiceAnswer(
            answer: 'تمام، جدول الري اتعمل.', outcome: 'confirmed');
      },
    )));
    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    const title = 'كل المزرعة\nالتلات ٢٩ ديسمبر ← الخميس ٣١ ديسمبر\n'
        '٠٨:٠٠ · نص ساعة · كل يوم';
    live.emit(<String, Object?>{
      'type': 'offer',
      'answer': 'هعمل جدول ري كل المزرعة. موافق؟',
      'expiresAt': DateTime.now()
          .add(const Duration(minutes: 2))
          .toUtc()
          .toIso8601String(),
      'actions': <Object?>[
        <String, Object?>{
          'id': 'action-9',
          'kind': 'watering_schedule',
          'title': title,
          'summary': 'هعمل جدول ري كل المزرعة. موافق؟',
          'quantity': null,
          'taskType': 'irrigation',
          'photoUrl': null,
        },
      ],
    });
    await tester.pump();
    expect(find.byKey(const Key('assistant-confirm-panel')), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    expect(find.byKey(const Key('assistant-quantity-action-9')), findsNothing);

    await tester.tap(find.byKey(const Key('assistant-confirm-action-9')));
    await tester.pumpAndSettle();
    expect(decided, <String>['action-9:true']);
    expect(live.notified, <String>['تمام، جدول الري اتعمل.']);

    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    expect(live.stops, 1);
  });

  testWidgets('no session (daily limit) is said with the phone voice',
      (tester) async {
    _tall(tester);
    final live = _FakeLive();
    final speech = FakeSpeechService();
    await tester.pumpWidget(_app(LiveAssistantScreen(
      live: live,
      speech: speech,
      startLive: (_) async => LiveStart(
        json: const <String, Object?>{
          'answer': 'خلصت أسئلة النهارده. جرب بكرة.',
          'outcome': 'limited',
        },
        accessToken: 'TEST-login',
        toolUrl: Uri.parse('https://x/tool'),
        endUrl: Uri.parse('https://x/end'),
      ),
      decide: (id, {required bool confirm}) async =>
          const VoiceAnswer(answer: '', outcome: 'error'),
    )));
    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    expect(live.config, isNull);
    expect(speech.spoken, <String>['خلصت أسئلة النهارده. جرب بكرة.']);
  });

  testWidgets('a refused session shows what the AI said was wrong',
      (tester) async {
    _tall(tester);
    final live = _FakeLive();
    final speech = FakeSpeechService();
    await tester.pumpWidget(_app(LiveAssistantScreen(
      live: live,
      speech: speech,
      startLive: (_) async => LiveStart(
        json: const <String, Object?>{
          'answer': 'حصلت مشكلة. جرب تاني.',
          'outcome': 'unavailable',
          'reason': 'provider_refused',
          'detail': 'Gemini auth_tokens answered 400 INVALID_ARGUMENT',
        },
        accessToken: 'TEST-login',
        toolUrl: Uri.parse('https://x/tool'),
        endUrl: Uri.parse('https://x/end'),
      ),
      decide: (id, {required bool confirm}) async =>
          const VoiceAnswer(answer: '', outcome: 'error'),
    )));
    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    expect(live.config, isNull);
    expect(speech.spoken, <String>['حصلت مشكلة. جرب تاني.']);
    expect(
        find.text(
            '${LiveLines.detail}: Gemini auth_tokens answered 400 INVALID_ARGUMENT'),
        findsOneWidget);
  });

  testWidgets('a blocked microphone and a lost connection are said',
      (tester) async {
    _tall(tester);
    final speech = FakeSpeechService();
    final blocked = _FakeLive(startError: 'not-allowed');
    await tester.pumpWidget(_app(LiveAssistantScreen(
      live: blocked,
      speech: speech,
      startLive: (_) async => _session(),
      decide: (id, {required bool confirm}) async =>
          const VoiceAnswer(answer: '', outcome: 'error'),
    )));
    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    expect(speech.spoken, <String>[LiveLines.micBlocked]);
    // What failed is shown, not said.
    expect(find.text('${LiveLines.detail}: NotAllowedError: Permission denied'),
        findsOneWidget);

    final live = _FakeLive();
    await tester.pumpWidget(_app(LiveAssistantScreen(
      key: const Key('second'),
      live: live,
      speech: speech,
      startLive: (_) async => _session(),
      decide: (id, {required bool confirm}) async =>
          const VoiceAnswer(answer: '', outcome: 'error'),
    )));
    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    live.emit(<String, Object?>{
      'type': 'ended',
      'reason': 'connection_lost',
      'detail': 'closed 1007: Request contains an invalid argument.'
    });
    await tester.pumpAndSettle();
    expect(speech.spoken.last, LiveLines.lost);
    expect(
        find.text(
            '${LiveLines.detail}: closed 1007: Request contains an invalid argument.'),
        findsOneWidget);
    expect(find.text(LiveLines.tapToStart), findsOneWidget);
  });

  testWidgets(
      'sound that fails to start is not called a blocked microphone (iPhone)',
      (tester) async {
    _tall(tester);
    final speech = FakeSpeechService();
    final live = _FakeAudioFailure();
    await tester.pumpWidget(_app(LiveAssistantScreen(
      live: live,
      speech: speech,
      startLive: (_) async => _session(),
      decide: (id, {required bool confirm}) async =>
          const VoiceAnswer(answer: '', outcome: 'error'),
    )));
    await tester.tap(find.byKey(const Key('live-toggle')));
    await tester.pumpAndSettle();
    expect(speech.spoken, <String>[LiveLines.audioFailed]);
    expect(speech.spoken, isNot(contains(LiveLines.micBlocked)));
    expect(find.text('${LiveLines.detail}: SecurityError: Not allowed by CSP'),
        findsOneWidget);
  });

  testWidgets('a phone without live voice says so and has no button',
      (tester) async {
    _tall(tester);
    await tester.pumpWidget(_app(LiveAssistantScreen(
      live: _FakeLive(supported: false),
      speech: FakeSpeechService(),
      startLive: (_) async => _session(),
      decide: (id, {required bool confirm}) async =>
          const VoiceAnswer(answer: '', outcome: 'error'),
    )));
    expect(find.byKey(const Key('live-unsupported')), findsOneWidget);
    expect(find.byKey(const Key('live-toggle')), findsNothing);
  });

  testWidgets('the assistant shows the live trial button only where it works',
      (tester) async {
    _tall(tester);
    Future<VoiceAnswer> ask({
      required String farmId,
      required String text,
      List<String> alternatives = const <String>[],
      bool typed = false,
      List<VoiceTurn> history = const <VoiceTurn>[],
    }) async =>
        const VoiceAnswer(answer: '', outcome: 'answered');
    Future<VoiceAnswer> decide(String id, {required bool confirm}) async =>
        const VoiceAnswer(answer: '', outcome: 'answered');
    await tester.pumpWidget(_app(AssistantScreen(
        speech: FakeSpeechService(),
        live: _FakeLive(),
        ask: ask,
        decide: decide)));
    expect(find.byKey(const Key('assistant-open-live')), findsOneWidget);
    await tester.pumpWidget(_app(AssistantScreen(
        key: const Key('no-live'),
        speech: FakeSpeechService(),
        live: _FakeLive(supported: false),
        ask: ask,
        decide: decide)));
    expect(find.byKey(const Key('assistant-open-live')), findsNothing);
  });
}
