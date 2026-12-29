part of 'assistant_screen.dart';

/// Lines and labels of the live trial, in Egyptian Arabic whatever the app's
/// language, because the workers listen rather than read.
abstract final class LiveLines {
  static const title = 'المحادثة المباشرة (تجربة)';
  static const tapToStart = 'اضغط واتكلم عادي';
  static const connecting = 'بيوصل...';
  static const listening = 'سامعك، اتكلم';
  static const speaking = 'بيرد عليك';
  static const thinking = 'بيدور...';
  static const stop = 'إنهاء';
  static const connectFailed =
      'معرفتش أوصل للمحادثة المباشرة. جرب تاني أو استخدم الزرار العادي.';
  static const timeUp = 'خلص وقت المكالمة. اضغط تاني لو محتاج حاجة.';
  static const lost = 'النت فصل. اضغط تاني.';
  static const unsupported = 'الموبايل ده مش بيدعم المحادثة المباشرة.';
  static const micBlocked =
      'الميكروفون مقفول. اسمح بيه للموقع من إعدادات المتصفح.';
  static const audioFailed =
      'الصوت ما اشتغلش على الموبايل ده. جرب تاني أو استخدم الزرار العادي.';
  static const openLive = 'جرّب المحادثة المباشرة';
  static const detail = 'التفاصيل';
}

/// Asks the server for one live session (VoiceApi.startLive in the app, a
/// fake in tests).
typedef LiveStarter = Future<LiveStart> Function(String farmId);

enum _LivePhase { idle, connecting, listening, speaking, thinking }

/// The live trial (VOICE_ASSISTANT.md, "7. Live trial"): one tap opens a
/// spoken conversation with the AI (Gemini Live), which hears the person and
/// answers in its own voice. Farm tools run on the farm server as the person,
/// and a change still waits for the big green button, as on
/// [AssistantScreen].
class LiveAssistantScreen extends StatefulWidget {
  const LiveAssistantScreen({
    this.live = const BrowserLiveVoice(),
    this.speech = const BrowserSpeechService(),
    this.startLive,
    this.decide,
    this.preferences,
    super.key,
  });

  final LiveVoice live;

  /// For the lines said when no live session is open.
  final SpeechService speech;

  /// Defaults to [VoiceApi.startLive].
  final LiveStarter? startLive;

  /// Defaults to [VoiceApi.confirm] and [VoiceApi.cancel].
  final VoiceDecide? decide;

  /// Defaults to [SharedPreferences.getInstance].
  final Future<SharedPreferences> Function()? preferences;

  @override
  State<LiveAssistantScreen> createState() => _LiveAssistantScreenState();
}

class _LiveAssistantScreenState extends State<LiveAssistantScreen> {
  late final VoiceApi? _api = widget.startLive == null || widget.decide == null
      ? VoiceApi.forSupabase(Supabase.instance.client)
      : null;
  late final LiveStarter _startLive = widget.startLive ?? _api!.startLive;
  late final VoiceDecide _decide = widget.decide ??
      (String id, {required bool confirm}) =>
          confirm ? _api!.confirm(id) : _api!.cancel(id);

  final List<_Bubble> _bubbles = <_Bubble>[];
  _LivePhase _phase = _LivePhase.idle;
  bool _open = false;

  /// What is being said right now, before the turn ends.
  String _heardNow = '';
  String _saidNow = '';

  VoiceAnswer? _offer;
  bool _deciding = false;
  Timer? _offerTimer;

  @override
  void dispose() {
    _offerTimer?.cancel();
    if (_open) widget.live.stop();
    widget.speech.cancelSpeech();
    super.dispose();
  }

  Future<void> _say(String text) async {
    _bubbles.add(_Bubble(fromUser: false, text: text));
    if (mounted) setState(() {});
    if (widget.speech.support.synthesis) await widget.speech.speak(text);
  }

  /// Says the line and shows (without saying) what failed, so the owner can
  /// tell what went wrong.
  Future<void> _fail(String line, String? detail) async {
    if (detail != null && detail.trim().isNotEmpty) {
      _bubbles.add(_Bubble(
          fromUser: false, text: '${LiveLines.detail}: ${detail.trim()}'));
    }
    await _say(line);
  }

  Future<void> _googleNoticeOnce() async {
    final prefs = await (widget.preferences ?? SharedPreferences.getInstance)();
    if (prefs.getBool(googleNoticeKey) ?? false) return;
    await prefs.setBool(googleNoticeKey, true);
    await _say(AssistantLines.googleNotice);
  }

  Future<void> _toggle(String farmId) async {
    if (_open) {
      widget.live.stop();
      return;
    }
    if (_phase != _LivePhase.idle) return;
    // Before any await: iPhone Safari only lets sound start straight from the
    // tap.
    widget.live.prepare();
    setState(() => _phase = _LivePhase.connecting);
    await _googleNoticeOnce();
    LiveStart start;
    try {
      start = await _startLive(farmId);
    } on OperationFailure catch (failure) {
      if (!mounted) return;
      setState(() => _phase = _LivePhase.idle);
      await _say(switch (failure.kind) {
        OperationFailureKind.offline => AssistantLines.offline,
        OperationFailureKind.authorization => AssistantLines.signIn,
        _ => AssistantLines.error,
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _phase = _LivePhase.idle);
      await _say(AssistantLines.error);
      return;
    }
    if (!mounted) return;
    if (!start.isLive) {
      setState(() => _phase = _LivePhase.idle);
      await _fail(start.answer.isEmpty ? AssistantLines.error : start.answer,
          start.detail);
      return;
    }
    final failure =
        await widget.live.start(start.clientConfig(farmId), _onEvent);
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _open = false;
        _phase = _LivePhase.idle;
      });
      await _fail(
          switch (failure.code) {
            // Only the person or the phone refusing the microphone.
            'not-allowed' => LiveLines.micBlocked,
            'unsupported' => LiveLines.unsupported,
            // The microphone worked but the phone's sound code didn't start.
            'audio' => LiveLines.audioFailed,
            _ => LiveLines.connectFailed,
          },
          failure.detail);
      return;
    }
    setState(() {
      _open = true;
      _phase = _LivePhase.listening;
    });
  }

  void _onEvent(LiveEvent event) {
    if (!mounted) return;
    switch (event.type) {
      case 'state':
        setState(() => _phase = switch (event.state) {
              'speaking' => _LivePhase.speaking,
              'thinking' => _LivePhase.thinking,
              _ => _LivePhase.listening,
            });
      case 'heard':
        setState(() {
          if (event.isFinal) {
            _heardNow = '';
            if ((event.text ?? '').isNotEmpty) {
              _bubbles.add(_Bubble(fromUser: true, text: event.text!));
            }
          } else {
            _heardNow = event.text ?? '';
          }
        });
      case 'said':
        setState(() {
          if (event.isFinal) {
            _saidNow = '';
            if ((event.text ?? '').isNotEmpty) {
              _bubbles.add(_Bubble(fromUser: false, text: event.text!));
            }
          } else {
            _saidNow = event.text ?? '';
          }
        });
      case 'offer':
        final actions = event.data['actions'];
        final offer = VoiceAnswer(
          answer: event.data['answer'] as String? ?? '',
          outcome: 'confirm',
          actions: actions is List
              ? actions
                  .map(VoiceAction.fromJson)
                  .whereType<VoiceAction>()
                  .toList()
              : const <VoiceAction>[],
          expiresAt:
              DateTime.tryParse(event.data['expiresAt'] as String? ?? ''),
        );
        if (offer.needsConfirm) setState(() => _openOffer(offer));
      case 'ended':
        final reason = event.reason;
        setState(() {
          _open = false;
          _phase = _LivePhase.idle;
          _heardNow = '';
          _saidNow = '';
        });
        if (reason == 'time') {
          unawaited(_say(LiveLines.timeUp));
        } else if (reason == 'connection_lost' || reason == 'connect') {
          unawaited(_fail(LiveLines.lost, event.data['detail'] as String?));
        }
    }
  }

  void _openOffer(VoiceAnswer offer) {
    _offerTimer?.cancel();
    _offer = offer;
    final left = offer.expiresAt == null
        ? offerFallback
        : offer.expiresAt!.difference(DateTime.now());
    _offerTimer = Timer(left.isNegative ? Duration.zero : left, () {
      if (!mounted || _offer == null || _deciding) return;
      setState(() => _offer = null);
      _tell(AssistantLines.expired);
    });
  }

  /// Says what the app did: through the live model while the session is
  /// open, else with the phone's voice.
  void _tell(String text) {
    if (_open) {
      setState(() => _bubbles.add(_Bubble(fromUser: false, text: text)));
      widget.live.notify(text);
    } else {
      unawaited(_say(text));
    }
  }

  Future<void> _decideOn(String actionId, {required bool confirm}) async {
    if (_deciding || _offer == null) return;
    setState(() => _deciding = true);
    String answer;
    try {
      answer = (await _decide(actionId, confirm: confirm)).answer;
      if (answer.isEmpty) answer = AssistantLines.error;
    } on OperationFailure catch (failure) {
      answer = failure.kind == OperationFailureKind.offline
          ? AssistantLines.offline
          : AssistantLines.error;
    } catch (_) {
      answer = AssistantLines.error;
    }
    if (!mounted) return;
    _offerTimer?.cancel();
    setState(() {
      _deciding = false;
      _offer = null;
    });
    _tell(answer);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final membership = OperationalContextScope.maybeOf(context)?.memberships;
    final farmId = membership == null || membership.isEmpty
        ? null
        : membership.first.farm.id;
    final live = <_Bubble>[
      if (_heardNow.isNotEmpty) _Bubble(fromUser: true, text: _heardNow),
      if (_saidNow.isNotEmpty) _Bubble(fromUser: false, text: _saidNow),
    ];
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gutter = constraints.maxWidth > 752
                  ? (constraints.maxWidth - 720) / 2
                  : 16.0;
              return Column(
                children: <Widget>[
                  Padding(
                    padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 0),
                    child: Row(
                      children: <Widget>[
                        WahatBackButton(
                          tooltip: l10n.commonBack,
                          onPressed: () => context.canPop()
                              ? context.pop()
                              : context.go('/more/assistant'),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(LiveLines.title,
                              textDirection: TextDirection.rtl,
                              style: theme.textTheme.headlineSmall),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: farmId == null
                        ? Center(child: Text(l10n.assistantNoFarm))
                        : !widget.live.supported
                            ? const Center(
                                child: Text(LiveLines.unsupported,
                                    key: Key('live-unsupported'),
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.center),
                              )
                            : ListView(
                                key: const Key('live-conversation'),
                                reverse: true,
                                padding:
                                    EdgeInsets.fromLTRB(gutter, 12, gutter, 12),
                                children: <Widget>[
                                  for (final bubble in live.reversed)
                                    _BubbleView(bubble: bubble),
                                  for (final bubble in _bubbles.reversed)
                                    _BubbleView(bubble: bubble),
                                ],
                              ),
                  ),
                  if (farmId != null && _offer != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 110),
                      child: _ConfirmPanel(
                        offer: _offer!,
                        deciding: _deciding,
                        onConfirm: (id) => _decideOn(id, confirm: true),
                        onCancel: (id) => _decideOn(id, confirm: false),
                      ),
                    )
                  else if (farmId != null && widget.live.supported)
                    Padding(
                      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 110),
                      child: Column(
                        children: <Widget>[
                          SizedBox.square(
                            dimension: 120,
                            child: FilledButton(
                              key: const Key('live-toggle'),
                              style: FilledButton.styleFrom(
                                shape: const CircleBorder(),
                                backgroundColor:
                                    _open ? AppColors.issue : AppColors.green,
                              ),
                              onPressed: _phase == _LivePhase.connecting
                                  ? null
                                  : () => _toggle(farmId),
                              child: _phase == _LivePhase.connecting
                                  ? const SizedBox.square(
                                      dimension: 48,
                                      child: CircularProgressIndicator(
                                          color: Colors.white),
                                    )
                                  : Icon(
                                      _open ? Icons.call_end : Icons.mic,
                                      size: 60,
                                      semanticLabel: _open
                                          ? LiveLines.stop
                                          : LiveLines.tapToStart,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            switch (_phase) {
                              _LivePhase.connecting => LiveLines.connecting,
                              _LivePhase.listening => LiveLines.listening,
                              _LivePhase.speaking => LiveLines.speaking,
                              _LivePhase.thinking => LiveLines.thinking,
                              _LivePhase.idle => LiveLines.tapToStart,
                            },
                            key: const Key('live-phase'),
                            textDirection: TextDirection.rtl,
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
