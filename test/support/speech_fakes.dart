import 'dart:async';

import 'package:al_wahat_farm_flutter/core/speech/speech_service.dart';

/// A scripted [SpeechService]: [heard] answers each listen in turn, and every
/// spoken text is kept in [spoken].
class FakeSpeechService implements SpeechService {
  FakeSpeechService({
    this.support = const SpeechSupport(recognition: true, synthesis: true),
    List<SpeechHeard>? heard,
    this.voiceList = const <SpeechVoice>[
      SpeechVoice(name: 'Arabic (Egypt)', lang: 'ar-EG'),
      SpeechVoice(name: 'English', lang: 'en-US'),
    ],
  }) : heard = heard ?? <SpeechHeard>[];

  @override
  final SpeechSupport support;
  final List<SpeechHeard> heard;
  final List<SpeechVoice> voiceList;
  final List<String> spoken = <String>[];
  int listens = 0;
  int cancels = 0;

  @override
  Future<List<SpeechVoice>> voices() async => voiceList;

  @override
  Future<SpeechHeard> listen(
      {String lang = 'ar-EG', int maxAlternatives = 3}) async {
    listens++;
    return heard.isEmpty
        ? const SpeechHeard(error: 'no-speech')
        : heard.removeAt(0);
  }

  @override
  void stopListening() {}

  @override
  Future<SpeechSpoken> speak(String text,
      {String lang = 'ar-EG', double rate = 1}) async {
    spoken.add(text);
    return const SpeechSpoken(voice: 'Arabic (Egypt)');
  }

  @override
  void cancelSpeech() => cancels++;
}
