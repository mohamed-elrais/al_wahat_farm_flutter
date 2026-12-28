import 'dart:async';

import 'package:al_wahat_farm_flutter/app/theme/app_tokens.dart';
import 'package:al_wahat_farm_flutter/core/l10n/l10n.dart';
import 'package:al_wahat_farm_flutter/core/speech/speech_service.dart';
import 'package:al_wahat_farm_flutter/core/widgets/paper_background.dart';
import 'package:al_wahat_farm_flutter/core/widgets/wahat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// The farm words the word test asks for (VOICE_ASSISTANT.md, step 1),
/// then the numbers 1 to 20.
final List<String> speechTestWords = List<String>.unmodifiable(<String>[
  'ركاب',
  'بداية',
  'وصلة بداية',
  'نظارة',
  'كوع',
  'UPVC',
  'كيس',
  for (var n = 1; n <= 20; n++) '$n',
]);

/// One target word's tally in the word test.
class SpeechWordTally {
  SpeechWordTally();

  int tries = 0;
  int right = 0;
  final List<String> heard = <String>[];
}

/// Hidden page (/more/speech-test, no link in the app) for checking a phone
/// before the voice assistant goes live: what Chrome hears in Egyptian
/// Arabic, and whether the phone can say it back. Nothing is sent to the
/// farm's server and nothing is saved.
class SpeechTestScreen extends StatefulWidget {
  const SpeechTestScreen(
      {this.speech = const BrowserSpeechService(), super.key});

  final SpeechService speech;

  @override
  State<SpeechTestScreen> createState() => _SpeechTestScreenState();
}

class _SpeechTestScreenState extends State<SpeechTestScreen> {
  late final SpeechSupport _support = widget.speech.support;
  List<SpeechVoice>? _voices;
  String? _target;
  bool _listening = false;
  SpeechHeard? _heard;
  bool? _matched;
  bool _speakBack = true;
  final Map<String, SpeechWordTally> _tally = <String, SpeechWordTally>{};

  @override
  void initState() {
    super.initState();
    unawaited(widget.speech.voices().then((voices) {
      if (mounted) setState(() => _voices = voices);
    }));
  }

  @override
  void dispose() {
    widget.speech.stopListening();
    widget.speech.cancelSpeech();
    super.dispose();
  }

  Future<void> _listen() async {
    if (_listening) {
      widget.speech.stopListening();
      return;
    }
    widget.speech.cancelSpeech();
    setState(() {
      _listening = true;
      _heard = null;
      _matched = null;
    });
    final heard = await widget.speech.listen();
    if (!mounted) return;
    final target = _target;
    bool? matched;
    if (target != null &&
        heard.error != 'not-allowed' &&
        heard.error != 'unsupported') {
      matched =
          heard.guesses.any((g) => spokenTextMatches(g.transcript, target));
      final tally = _tally.putIfAbsent(target, SpeechWordTally.new);
      tally.tries++;
      if (matched) tally.right++;
      tally.heard.add(heard.ok ? heard.best : '(${heard.error})');
    }
    setState(() {
      _listening = false;
      _heard = heard;
      _matched = matched;
    });
    if (_speakBack && heard.ok) {
      await widget.speech.speak(heard.best);
    }
  }

  Future<void> _sayTarget(String word) async {
    setState(() => _target = word);
    await widget.speech.speak(word);
  }

  String _report(AppLocalizations l10n) {
    final lines = <String>[
      l10n.speechTestReportTitle,
      for (final word in speechTestWords)
        if (_tally[word] case final tally?)
          '$word: ${tally.right}/${tally.tries} (${tally.heard.join(' | ')})',
    ];
    final tries = _tally.values.fold<int>(0, (sum, t) => sum + t.tries);
    final right = _tally.values.fold<int>(0, (sum, t) => sum + t.right);
    lines.add(l10n.speechTestTotal(right, tries));
    final arabic = (_voices ?? const <SpeechVoice>[]).where((v) => v.isArabic);
    lines.add('${l10n.speechTestVoices}: '
        '${arabic.map((v) => '${v.name} (${v.lang})').join(', ')}');
    return lines.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final arabicVoices =
        (_voices ?? const <SpeechVoice>[]).where((v) => v.isArabic).toList();
    final tries = _tally.values.fold<int>(0, (sum, t) => sum + t.tries);
    final right = _tally.values.fold<int>(0, (sum, t) => sum + t.right);
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gutter = constraints.maxWidth > 752
                  ? (constraints.maxWidth - 720) / 2
                  : 16.0;
              return ListView(
                key: const Key('speech-test-list'),
                padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 110),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      WahatBackButton(
                        tooltip: l10n.commonBack,
                        onPressed: () => context.canPop()
                            ? context.pop()
                            : context.go('/more'),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          l10n.speechTestTitle,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.speechTestIntro),
                  const SizedBox(height: 12),
                  WahatCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _CheckRow(
                          key: const Key('speech-test-recognition'),
                          ok: _support.recognition,
                          label: _support.recognition
                              ? l10n.speechTestRecognitionYes
                              : l10n.speechTestRecognitionNo,
                        ),
                        const SizedBox(height: 8),
                        _CheckRow(
                          key: const Key('speech-test-voice'),
                          ok: _support.synthesis && arabicVoices.isNotEmpty,
                          label: !_support.synthesis
                              ? l10n.speechTestSynthesisNo
                              : _voices == null
                                  ? l10n.speechTestVoicesLoading
                                  : arabicVoices.isEmpty
                                      ? l10n.speechTestNoArabicVoice
                                      : l10n.speechTestArabicVoices(arabicVoices
                                          .map((v) => v.name)
                                          .join('، ')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(l10n.speechTestPickWord,
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ChoiceChip(
                        key: const Key('speech-test-free'),
                        label: Text(l10n.speechTestFree),
                        selected: _target == null,
                        onSelected: (_) => setState(() => _target = null),
                      ),
                      for (final word in speechTestWords)
                        ChoiceChip(
                          key: Key('speech-test-word-$word'),
                          label: Text(_chipLabel(word)),
                          selected: _target == word,
                          onSelected: (_) => _sayTarget(word),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: SizedBox.square(
                      dimension: 112,
                      child: FilledButton(
                        key: const Key('speech-test-mic'),
                        style: FilledButton.styleFrom(
                          shape: const CircleBorder(),
                          backgroundColor:
                              _listening ? AppColors.orange : AppColors.green,
                        ),
                        onPressed: _support.recognition ? _listen : null,
                        child: Icon(
                          _listening ? Icons.stop : Icons.mic,
                          size: 56,
                          semanticLabel: _listening
                              ? l10n.speechTestStop
                              : l10n.speechTestListen,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      _listening
                          ? l10n.speechTestListening
                          : l10n.speechTestTap,
                    ),
                  ),
                  SwitchListTile(
                    key: const Key('speech-test-speak-back'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.speechTestSpeakBack),
                    value: _speakBack,
                    onChanged: (value) => setState(() => _speakBack = value),
                  ),
                  if (_heard case final heard?) ...<Widget>[
                    const SizedBox(height: 8),
                    WahatCard(
                      key: const Key('speech-test-heard'),
                      child: _HeardView(
                        heard: heard,
                        matched: _matched,
                        target: _target,
                        onSpeak: heard.ok
                            ? () => widget.speech.speak(heard.best)
                            : null,
                      ),
                    ),
                  ],
                  if (tries > 0) ...<Widget>[
                    const SizedBox(height: 16),
                    WahatCard(
                      key: const Key('speech-test-tally'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(l10n.speechTestTotal(right, tries),
                              style: theme.textTheme.titleMedium),
                          const SizedBox(height: 8),
                          for (final word in speechTestWords)
                            if (_tally[word] case final tally?)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 2),
                                child: Text(
                                  '${_chipLabel(word)}: '
                                  '${tally.right}/${tally.tries}',
                                  textDirection: TextDirection.rtl,
                                ),
                              ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: const Key('speech-test-copy'),
                            icon: const Icon(Icons.copy),
                            label: Text(l10n.speechTestCopy),
                            onPressed: () async {
                              await Clipboard.setData(
                                  ClipboardData(text: _report(l10n)));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.speechTestCopied)),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Numbers show in Arabic-Indic digits too, so a worker can read them.
  static String _chipLabel(String word) {
    final number = int.tryParse(word);
    if (number == null) return word;
    const digits = '٠١٢٣٤٥٦٧٨٩';
    final arabic = word.split('').map((d) => digits[int.parse(d)]).join();
    return '$arabic · $word';
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.ok, required this.label, super.key});

  final bool ok;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        children: <Widget>[
          Icon(
            ok ? Icons.check_circle : Icons.error_outline,
            color: ok ? AppColors.green : AppColors.orange,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
        ],
      );
}

class _HeardView extends StatelessWidget {
  const _HeardView({
    required this.heard,
    required this.matched,
    required this.target,
    required this.onSpeak,
  });

  final SpeechHeard heard;
  final bool? matched;
  final String? target;
  final VoidCallback? onSpeak;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    if (!heard.ok) {
      return _CheckRow(ok: false, label: _errorText(l10n, heard.error));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (matched != null)
          _CheckRow(
            key: const Key('speech-test-match'),
            ok: matched!,
            label: matched!
                ? l10n.speechTestRight(target!)
                : l10n.speechTestWrong(target!),
          ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                heard.best,
                key: const Key('speech-test-best'),
                style: theme.textTheme.headlineSmall,
                textDirection: TextDirection.rtl,
              ),
            ),
            IconButton(
              tooltip: l10n.speechTestSayAgain,
              onPressed: onSpeak,
              icon: const Icon(Icons.volume_up),
            ),
          ],
        ),
        for (final guess in heard.guesses)
          Text(
            guess.confidence == null
                ? guess.transcript
                : '${guess.transcript} · ${(guess.confidence! * 100).round()}%',
            style: theme.textTheme.bodySmall,
            textDirection: TextDirection.rtl,
          ),
      ],
    );
  }

  static String _errorText(AppLocalizations l10n, String? code) =>
      switch (code) {
        'not-allowed' || 'service-not-allowed' => l10n.speechTestErrorMic,
        'no-speech' => l10n.speechTestErrorNoSpeech,
        'network' => l10n.speechTestErrorNetwork,
        'audio-capture' => l10n.speechTestErrorAudio,
        'language-not-supported' => l10n.speechTestErrorLanguage,
        _ => l10n.speechTestErrorOther(code ?? '?'),
      };
}
