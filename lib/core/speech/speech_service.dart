import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/speech/speech_platform.dart'
    as platform;

/// What this browser offers for the voice assistant (VOICE_ASSISTANT.md).
class SpeechSupport {
  const SpeechSupport({required this.recognition, required this.synthesis});

  const SpeechSupport.none()
      : recognition = false,
        synthesis = false;

  /// The browser can turn speech into text (Chrome on Android can).
  final bool recognition;

  /// The browser can speak text with the phone's voices.
  final bool synthesis;

  factory SpeechSupport.fromJson(String json) {
    try {
      final map = jsonDecode(json) as Map<String, Object?>;
      return SpeechSupport(
        recognition: map['recognition'] == true,
        synthesis: map['synthesis'] == true,
      );
    } catch (_) {
      return const SpeechSupport.none();
    }
  }
}

class SpeechVoice {
  const SpeechVoice({
    required this.name,
    required this.lang,
    this.local = false,
    this.isDefault = false,
  });

  final String name;
  final String lang;

  /// Runs on the phone itself (works without internet).
  final bool local;
  final bool isDefault;

  bool get isArabic => lang.toLowerCase().startsWith('ar');
}

class SpeechGuess {
  const SpeechGuess(this.transcript, [this.confidence]);

  final String transcript;

  /// 0 to 1 where the browser gives it.
  final double? confidence;
}

/// One listen: up to three guesses, best first, or an error code from the
/// browser (`no-speech`, `not-allowed`, `network`, `unsupported`, ...).
class SpeechHeard {
  const SpeechHeard({this.guesses = const <SpeechGuess>[], this.error});

  final List<SpeechGuess> guesses;
  final String? error;

  bool get ok => error == null && guesses.isNotEmpty;
  String get best => guesses.isEmpty ? '' : guesses.first.transcript;

  factory SpeechHeard.fromJson(String json) {
    try {
      final map = jsonDecode(json) as Map<String, Object?>;
      final error = map['error'];
      if (error is String) return SpeechHeard(error: error);
      final results = (map['results'] as List<Object?>? ?? const <Object?>[])
          .whereType<Map<String, Object?>>()
          .map((r) => SpeechGuess(
                (r['transcript'] as String? ?? '').trim(),
                (r['confidence'] as num?)?.toDouble(),
              ))
          .where((g) => g.transcript.isNotEmpty)
          .toList();
      return results.isEmpty
          ? const SpeechHeard(error: 'no-speech')
          : SpeechHeard(guesses: results);
    } catch (_) {
      return const SpeechHeard(error: 'unknown');
    }
  }
}

class SpeechSpoken {
  const SpeechSpoken({this.voice, this.error, this.cancelled = false});

  /// The voice the browser used, or null for its default.
  final String? voice;
  final String? error;
  final bool cancelled;

  bool get ok => error == null;

  factory SpeechSpoken.fromJson(String json) {
    try {
      final map = jsonDecode(json) as Map<String, Object?>;
      return SpeechSpoken(
        voice: map['voice'] as String?,
        error: map['error'] as String?,
        cancelled: map['cancelled'] == true,
      );
    } catch (_) {
      return const SpeechSpoken(error: 'unknown');
    }
  }
}

/// Listening and talking, kept apart from the AI side so the phone's speech
/// can later be swapped for a paid speech service. Tests use a fake.
abstract class SpeechService {
  SpeechSupport get support;

  Future<List<SpeechVoice>> voices();

  /// Listens once; call it straight from a tap.
  Future<SpeechHeard> listen({String lang = 'ar-EG', int maxAlternatives = 3});

  void stopListening();

  Future<SpeechSpoken> speak(String text,
      {String lang = 'ar-EG', double rate = 1});

  void cancelSpeech();
}

/// The browser's own speech (web/speech_client.js). On native builds and in
/// tests every call reports speech as unsupported.
class BrowserSpeechService implements SpeechService {
  const BrowserSpeechService();

  @override
  SpeechSupport get support =>
      SpeechSupport.fromJson(platform.speechSupportJson());

  @override
  Future<List<SpeechVoice>> voices() async {
    try {
      final map =
          jsonDecode(await platform.speechVoicesJson()) as Map<String, Object?>;
      return (map['voices'] as List<Object?>? ?? const <Object?>[])
          .whereType<Map<String, Object?>>()
          .map((v) => SpeechVoice(
                name: v['name'] as String? ?? '',
                lang: v['lang'] as String? ?? '',
                local: v['local'] == true,
                isDefault: v['isDefault'] == true,
              ))
          .toList();
    } catch (_) {
      return const <SpeechVoice>[];
    }
  }

  @override
  Future<SpeechHeard> listen(
          {String lang = 'ar-EG', int maxAlternatives = 3}) async =>
      SpeechHeard.fromJson(
          await platform.speechListenJson(lang, maxAlternatives));

  @override
  void stopListening() => platform.speechStopListening();

  @override
  Future<SpeechSpoken> speak(String text,
          {String lang = 'ar-EG', double rate = 1}) async =>
      SpeechSpoken.fromJson(await platform.speechSpeakJson(text, lang, rate));

  @override
  void cancelSpeech() => platform.speechCancel();
}

/// Arabic text made comparable: no diacritics or tatweel, one form of alef,
/// ة as ه, ى as ي, Arabic-Indic digits as 0-9, Latin in lower case, single
/// spaces.
String normalizeSpokenText(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    // Arabic-Indic and Eastern Arabic-Indic digits.
    if (rune >= 0x0660 && rune <= 0x0669) {
      buffer.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      buffer.writeCharCode(0x30 + rune - 0x06F0);
    } else if ((rune >= 0x064B && rune <= 0x065F) ||
        rune == 0x0670 ||
        rune == 0x0640) {
      // Harakat, superscript alef, tatweel.
      continue;
    } else if (rune == 0x0623 ||
        rune == 0x0625 ||
        rune == 0x0622 ||
        rune == 0x0671) {
      buffer.writeCharCode(0x0627);
    } else if (rune == 0x0629) {
      buffer.writeCharCode(0x0647);
    } else if (rune == 0x0649) {
      buffer.writeCharCode(0x064A);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer
      .toString()
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();
}

/// Spoken forms of 1 to 20 that count as the number: digits, formal Arabic
/// and Egyptian Arabic.
const Map<int, List<String>> spokenNumberWords = <int, List<String>>{
  1: <String>['واحد', 'واحده'],
  2: <String>['اثنين', 'اتنين', 'اثنان'],
  3: <String>['ثلاثه', 'تلاته', 'ثلاث', 'تلات'],
  4: <String>['اربعه', 'اربع'],
  5: <String>['خمسه', 'خمس'],
  6: <String>['سته', 'ست'],
  7: <String>['سبعه', 'سبع'],
  8: <String>['ثمانيه', 'تمانيه', 'ثماني', 'تمن'],
  9: <String>['تسعه', 'تسع'],
  10: <String>['عشره', 'عشر'],
  11: <String>['احد عشر', 'حداشر'],
  12: <String>['اثنا عشر', 'اثني عشر', 'اتناشر'],
  13: <String>['ثلاثه عشر', 'تلتاشر', 'ثلاث عشر'],
  14: <String>['اربعه عشر', 'اربعتاشر', 'اربع عشر'],
  15: <String>['خمسه عشر', 'خمستاشر', 'خمس عشر'],
  16: <String>['سته عشر', 'ستاشر', 'ست عشر'],
  17: <String>['سبعه عشر', 'سبعتاشر', 'سبع عشر'],
  18: <String>['ثمانيه عشر', 'تمنتاشر', 'ثماني عشر'],
  19: <String>['تسعه عشر', 'تسعتاشر', 'تسع عشر'],
  20: <String>['عشرين', 'عشرون'],
};

/// True when [heard] contains [target] after [normalizeSpokenText]. A number
/// target (digits) also matches its spoken words.
bool spokenTextMatches(String heard, String target) {
  final h = ' ${normalizeSpokenText(heard)} ';
  final t = normalizeSpokenText(target);
  if (t.isEmpty) return false;
  if (h.contains(' $t ')) return true;
  final number = int.tryParse(t);
  if (number == null) return h.contains(t);
  return (spokenNumberWords[number] ?? const <String>[])
      .any((word) => h.contains(' ${normalizeSpokenText(word)} '));
}
