import 'dart:async';

import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/app/theme/app_visuals.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/live/live_voice.dart';
import 'package:al_wahat_farm_flutter/core/speech/speech_service.dart';
import 'package:al_wahat_farm_flutter/core/widgets/option_visuals.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:al_wahat_farm_flutter/features/auth/presentation/authenticated_gate.dart';
import 'package:al_wahat_farm_flutter/features/tasks/domain/task_draft.dart';
import 'package:al_wahat_farm_flutter/features/voice/data/voice_api.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'live_assistant_screen.dart';

/// Sends one question to the assistant (VoiceApi.ask in the app, a fake in
/// tests).
typedef VoiceAsk = Future<VoiceAnswer> Function({
  required String farmId,
  required String text,
  List<String> alternatives,
  bool typed,
  List<VoiceTurn> history,
});

/// Presses the green (confirm true) or red button on an offered change.
typedef VoiceDecide = Future<VoiceAnswer> Function(String actionId,
    {required bool confirm});

/// Lines the phone says itself, in Egyptian Arabic whatever the app's
/// language, because the workers listen rather than read.
abstract final class AssistantLines {
  static const googleNotice = 'قبل ما نبدأ: كلامك بيتبعت لجوجل عشان يتفهم.';
  static const noSpeech = 'مسمعتش حاجة. اضغط وقول تاني.';
  static const micBlocked = 'الميكروفون مقفول. اسمح بيه من إعدادات كروم.';
  static const offline = 'مفيش نت دلوقتي. المساعد محتاج نت.';
  static const signIn = 'سجل دخول تاني.';
  static const error = 'حصلت مشكلة. جرب تاني.';
  static const expired = 'الوقت خلص. قول الطلب تاني.';
}

/// How long an offered change waits when the server gives no time.
const Duration offerFallback = Duration(minutes: 2);

const String googleNoticeKey = 'voice_assistant_google_notice_v1';

enum _Phase { idle, listening, thinking, speaking }

class _Bubble {
  const _Bubble({required this.fromUser, required this.text});

  final bool fromUser;
  final String text;
}

/// The voice assistant (VOICE_ASSISTANT.md, step 4: questions only). One big
/// microphone button for the workers, who listen rather than read, and a
/// typed box for the owner's iPhone and anyone without speech. Answers are
/// spoken with the phone's Arabic voice.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    this.speech = const BrowserSpeechService(),
    this.live = const BrowserLiveVoice(),
    this.ask,
    this.decide,
    this.preferences,
    super.key,
  });

  final SpeechService speech;

  /// Only asked whether the phone can do the live trial, to show its button.
  final LiveVoice live;

  /// Defaults to [VoiceApi.forSupabase].
  final VoiceAsk? ask;

  /// Defaults to [VoiceApi.confirm] and [VoiceApi.cancel].
  final VoiceDecide? decide;

  /// Defaults to [SharedPreferences.getInstance].
  final Future<SharedPreferences> Function()? preferences;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  late final SpeechSupport _support = widget.speech.support;
  late final VoiceApi? _api = widget.ask == null || widget.decide == null
      ? VoiceApi.forSupabase(Supabase.instance.client)
      : null;
  late final VoiceAsk _ask = widget.ask ?? _api!.ask;
  late final VoiceDecide _decide = widget.decide ??
      (String id, {required bool confirm}) =>
          confirm ? _api!.confirm(id) : _api!.cancel(id);
  final TextEditingController _typed = TextEditingController();
  final List<_Bubble> _bubbles = <_Bubble>[];
  _Phase _phase = _Phase.idle;
  int? _used;
  int? _limit;

  /// The change waiting for the green or red button, if any.
  VoiceAnswer? _offer;
  bool _deciding = false;
  Timer? _offerTimer;

  @override
  void dispose() {
    _offerTimer?.cancel();
    widget.speech.stopListening();
    widget.speech.cancelSpeech();
    _typed.dispose();
    super.dispose();
  }

  bool get _busy =>
      _phase == _Phase.listening || _phase == _Phase.thinking || _deciding;

  Future<void> _say(String text) async {
    if (!_support.synthesis || text.isEmpty) return;
    if (mounted) setState(() => _phase = _Phase.speaking);
    await widget.speech.speak(text);
    if (mounted && _phase == _Phase.speaking) {
      setState(() => _phase = _Phase.idle);
    }
  }

  /// Said once on this phone, before the first question goes out.
  Future<void> _googleNoticeOnce() async {
    final prefs = await (widget.preferences ?? SharedPreferences.getInstance)();
    if (prefs.getBool(googleNoticeKey) ?? false) return;
    await prefs.setBool(googleNoticeKey, true);
    _bubbles
        .add(const _Bubble(fromUser: false, text: AssistantLines.googleNotice));
    await _say(AssistantLines.googleNotice);
  }

  Future<void> _listen(String farmId) async {
    if (_phase == _Phase.listening) {
      widget.speech.stopListening();
      return;
    }
    if (_busy) return;
    widget.speech.cancelSpeech();
    setState(() => _phase = _Phase.listening);
    final heard = await widget.speech.listen();
    if (!mounted) return;
    if (!heard.ok) {
      setState(() => _phase = _Phase.idle);
      await _say(
          heard.error == 'not-allowed' || heard.error == 'service-not-allowed'
              ? AssistantLines.micBlocked
              : heard.error == 'network'
                  ? AssistantLines.offline
                  : AssistantLines.noSpeech);
      return;
    }
    await _send(
      farmId,
      heard.best,
      alternatives: heard.guesses.skip(1).map((g) => g.transcript).toList(),
      typed: false,
    );
  }

  Future<void> _sendTyped(String farmId) async {
    final text = _typed.text.trim();
    if (text.isEmpty || _busy) return;
    _typed.clear();
    widget.speech.cancelSpeech();
    await _send(farmId, text, typed: true);
  }

  Future<void> _send(String farmId, String text,
      {List<String> alternatives = const <String>[],
      required bool typed}) async {
    final history = _bubbles
        .where((b) => b.text != AssistantLines.googleNotice)
        .map((b) => VoiceTurn(fromUser: b.fromUser, text: b.text))
        .toList();
    setState(() {
      _phase = _Phase.thinking;
      _bubbles.add(_Bubble(fromUser: true, text: text));
    });
    await _googleNoticeOnce();
    if (mounted) setState(() => _phase = _Phase.thinking);
    String answer;
    VoiceAnswer? offer;
    try {
      final result = await _ask(
        farmId: farmId,
        text: text,
        alternatives: alternatives,
        typed: typed,
        history:
            history.length > 6 ? history.sublist(history.length - 6) : history,
      );
      answer = result.answer.isEmpty ? AssistantLines.error : result.answer;
      if (result.needsConfirm) offer = result;
      _used = result.used ?? _used;
      _limit = result.limit ?? _limit;
    } on OperationFailure catch (failure) {
      answer = switch (failure.kind) {
        OperationFailureKind.offline => AssistantLines.offline,
        OperationFailureKind.authorization => AssistantLines.signIn,
        _ => AssistantLines.error,
      };
    } catch (_) {
      answer = AssistantLines.error;
    }
    if (!mounted) return;
    setState(() {
      _bubbles.add(_Bubble(fromUser: false, text: answer));
      _phase = _Phase.idle;
      if (offer != null) _openOffer(offer);
    });
    await _say(answer);
  }

  void _openOffer(VoiceAnswer offer) {
    _offerTimer?.cancel();
    _offer = offer;
    final left = offer.expiresAt == null
        ? offerFallback
        : offer.expiresAt!.difference(DateTime.now());
    _offerTimer = Timer(
        left.isNegative ? Duration.zero : left, () => unawaited(_expire()));
  }

  Future<void> _expire() async {
    if (!mounted || _offer == null || _deciding) return;
    setState(() {
      _offer = null;
      _bubbles
          .add(const _Bubble(fromUser: false, text: AssistantLines.expired));
    });
    await _say(AssistantLines.expired);
  }

  /// The green button (confirm) or the red one. Only these make or drop a
  /// change; nothing that is said does.
  Future<void> _decideOn(String actionId, {required bool confirm}) async {
    if (_deciding || _offer == null) return;
    widget.speech.cancelSpeech();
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
      _bubbles.add(_Bubble(fromUser: false, text: answer));
    });
    await _say(answer);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final membership = OperationalContextScope.maybeOf(context)?.memberships;
    final farmId = membership == null || membership.isEmpty
        ? null
        : membership.first.farm.id;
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
                              : context.go('/more'),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(l10n.assistantTitle,
                              style: theme.textTheme.headlineSmall),
                        ),
                        if (widget.live.supported)
                          IconButton(
                            key: const Key('assistant-open-live'),
                            tooltip: LiveLines.openLive,
                            onPressed: _busy
                                ? null
                                : () {
                                    widget.speech.cancelSpeech();
                                    context.push('/more/assistant/live');
                                  },
                            icon: const Icon(Icons.graphic_eq),
                          ),
                        if (_phase == _Phase.speaking)
                          IconButton(
                            key: const Key('assistant-stop-speaking'),
                            tooltip: l10n.assistantStopSpeaking,
                            onPressed: () {
                              widget.speech.cancelSpeech();
                              setState(() => _phase = _Phase.idle);
                            },
                            icon: const Icon(Icons.volume_off),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: farmId == null
                        ? Center(child: Text(l10n.assistantNoFarm))
                        : ListView(
                            key: const Key('assistant-conversation'),
                            reverse: true,
                            padding:
                                EdgeInsets.fromLTRB(gutter, 12, gutter, 12),
                            children: <Widget>[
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
                  else if (farmId != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 110),
                      child: Column(
                        children: <Widget>[
                          if (_support.recognition) ...<Widget>[
                            SizedBox.square(
                              dimension: 120,
                              child: FilledButton(
                                key: const Key('assistant-mic'),
                                style: FilledButton.styleFrom(
                                  shape: const CircleBorder(),
                                  backgroundColor: _phase == _Phase.listening
                                      ? AppColors.orange
                                      : AppColors.green,
                                ),
                                onPressed: _phase == _Phase.thinking
                                    ? null
                                    : () => _listen(farmId),
                                child: _phase == _Phase.thinking
                                    ? const SizedBox.square(
                                        dimension: 48,
                                        child: CircularProgressIndicator(
                                            color: Colors.white),
                                      )
                                    : Icon(
                                        _phase == _Phase.listening
                                            ? Icons.stop
                                            : Icons.mic,
                                        size: 60,
                                        semanticLabel: l10n.assistantTapToTalk,
                                      ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(switch (_phase) {
                              _Phase.listening => l10n.assistantListening,
                              _Phase.thinking => l10n.assistantThinking,
                              _Phase.speaking => l10n.assistantSpeaking,
                              _Phase.idle => l10n.assistantTapToTalk,
                            }),
                          ] else
                            Text(l10n.assistantNoMic,
                                key: const Key('assistant-no-mic'),
                                textAlign: TextAlign.center),
                          if (_used != null && _limit != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                l10n.assistantUsage(_used!, _limit!),
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          const SizedBox(height: 12),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: TextField(
                                  key: const Key('assistant-typed'),
                                  controller: _typed,
                                  enabled: !_busy,
                                  textInputAction: TextInputAction.send,
                                  maxLength: 500,
                                  decoration: InputDecoration(
                                    hintText: l10n.assistantTypeHint,
                                    counterText: '',
                                  ),
                                  onSubmitted: (_) => _sendTyped(farmId),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filled(
                                key: const Key('assistant-send'),
                                tooltip: l10n.assistantSend,
                                onPressed:
                                    _busy ? null : () => _sendTyped(farmId),
                                icon: const Icon(Icons.send),
                              ),
                            ],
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

class _BubbleView extends StatelessWidget {
  const _BubbleView({required this.bubble});

  final _Bubble bubble;

  @override
  Widget build(BuildContext context) => Align(
        alignment: bubble.fromUser
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: bubble.fromUser
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.softGreen,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child:
                          Text(bubble.text, textDirection: TextDirection.rtl),
                    ),
                  )
                : WahatCard(
                    padding: const EdgeInsets.all(12),
                    child: Text(bubble.text, textDirection: TextDirection.rtl),
                  ),
          ),
        ),
      );
}

/// The offered change: the item's photo (or its category or task picture),
/// the number large, one big green button and one big red one. With two or
/// three choices, each has its photo and its own green button.
class _ConfirmPanel extends StatelessWidget {
  const _ConfirmPanel({
    required this.offer,
    required this.deciding,
    required this.onConfirm,
    required this.onCancel,
  });

  final VoiceAnswer offer;
  final bool deciding;
  final ValueChanged<String> onConfirm;
  final ValueChanged<String> onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final actions = offer.actions;
    final single = actions.length == 1;
    return Column(
      key: const Key('assistant-confirm-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (single)
          _ActionCard(action: actions.single, large: true)
        else
          for (final action in actions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: <Widget>[
                  Expanded(child: _ActionCard(action: action, large: false)),
                  const SizedBox(width: 8),
                  _BigButton(
                    key: Key('assistant-confirm-${action.id}'),
                    color: AppColors.green,
                    icon: Icons.check,
                    label: l10n.assistantConfirm,
                    size: 72,
                    onPressed: deciding ? null : () => onConfirm(action.id),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            if (single)
              _BigButton(
                key: Key('assistant-confirm-${actions.single.id}'),
                color: AppColors.green,
                icon: Icons.check,
                label: l10n.assistantConfirm,
                size: 104,
                onPressed: deciding ? null : () => onConfirm(actions.single.id),
              ),
            _BigButton(
              key: const Key('assistant-cancel'),
              color: AppColors.issue,
              icon: Icons.close,
              label: l10n.assistantCancel,
              size: single ? 104 : 72,
              onPressed: deciding ? null : () => onCancel(actions.first.id),
            ),
          ],
        ),
        if (deciding)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.action, required this.large});

  final VoiceAction action;
  final bool large;

  OptionVisual get _visual {
    if (action.isStock) return inventoryCategoryVisual(action.categoryCode);
    try {
      return TaskType.fromJson(action.taskType ?? 'general').visual;
    } on FormatException {
      return TaskType.general.visual;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final height = large ? 200.0 : 96.0;
    final picture = action.photoUrl != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              action.photoUrl!,
              key: Key('assistant-photo-${action.id}'),
              height: height,
              width: large ? double.infinity : height,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  OptionBadge(_visual, size: large ? 96 : 56),
            ),
          )
        : SizedBox(
            height: height,
            width: large ? double.infinity : height,
            child: Center(child: OptionBadge(_visual, size: large ? 96 : 56)),
          );
    final number = action.quantity == null
        ? null
        : Text(
            '${action.kind == 'stock_in' ? '+' : '−'}${arabicDigits(action.quantity!)}',
            key: Key('assistant-quantity-${action.id}'),
            style: (large
                    ? theme.textTheme.displayMedium
                    : theme.textTheme.headlineMedium)
                ?.copyWith(
              fontWeight: FontWeight.w700,
              color: action.kind == 'stock_in'
                  ? AppColors.green
                  : AppColors.orange,
            ),
          );
    return WahatCard(
      padding: const EdgeInsets.all(8),
      child: large
          ? Column(
              children: <Widget>[
                picture,
                if (number != null) number,
                Text(action.title,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: theme.textTheme.titleMedium),
              ],
            )
          : Row(
              children: <Widget>[
                picture,
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (number != null) number,
                      Text(action.title,
                          textDirection: TextDirection.rtl,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    required this.color,
    required this.icon,
    required this.label,
    required this.size,
    required this.onPressed,
    super.key,
  });

  final Color color;
  final IconData icon;
  final String label;
  final double size;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: FilledButton(
          style: FilledButton.styleFrom(
            shape: const CircleBorder(),
            backgroundColor: color,
            padding: EdgeInsets.zero,
          ),
          onPressed: onPressed,
          child: Icon(icon, size: size * 0.55, semanticLabel: label),
        ),
      );
}

/// Arabic-Indic digits, so a worker who reads numbers but not words sees
/// the same number they hear.
String arabicDigits(num value) {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  final text = value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
  return text
      .replaceAll('-', '')
      .split('')
      .map((c) =>
          c == '.' ? '٫' : (int.tryParse(c) == null ? c : digits[int.parse(c)]))
      .join();
}
