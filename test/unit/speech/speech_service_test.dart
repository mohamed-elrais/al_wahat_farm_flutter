import 'package:al_wahat_farm_flutter/core/speech/speech_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SpeechHeard.fromJson', () {
    test('keeps up to three guesses, best first', () {
      final heard = SpeechHeard.fromJson(
        '{"results":[{"transcript":" ركاب ","confidence":0.9},'
        '{"transcript":"ركاب ٣","confidence":null}]}',
      );
      expect(heard.ok, isTrue);
      expect(heard.best, 'ركاب');
      expect(heard.guesses, hasLength(2));
      expect(heard.guesses.first.confidence, 0.9);
      expect(heard.guesses.last.confidence, isNull);
    });

    test('an error code or an empty answer is not ok', () {
      expect(
          SpeechHeard.fromJson('{"error":"not-allowed"}').error, 'not-allowed');
      expect(SpeechHeard.fromJson('{"results":[]}').error, 'no-speech');
      expect(SpeechHeard.fromJson('not json').error, 'unknown');
    });
  });

  test('SpeechSupport and SpeechSpoken read the browser answers', () {
    final support =
        SpeechSupport.fromJson('{"recognition":true,"synthesis":false}');
    expect(support.recognition, isTrue);
    expect(support.synthesis, isFalse);
    expect(SpeechSupport.fromJson('{').recognition, isFalse);
    expect(SpeechSpoken.fromJson('{"ok":true,"voice":"x"}').ok, isTrue);
    expect(SpeechSpoken.fromJson('{"error":"synthesis-failed"}').ok, isFalse);
  });

  test('the native stub reports speech as unsupported', () async {
    const speech = BrowserSpeechService();
    expect(speech.support.recognition, isFalse);
    expect(await speech.voices(), isEmpty);
    expect((await speech.listen()).error, 'unsupported');
    expect((await speech.speak('اهلا')).ok, isFalse);
  });

  group('normalizeSpokenText', () {
    test('drops diacritics and unifies letters and digits', () {
      expect(normalizeSpokenText('إِبْرَة'), 'ابره');
      expect(normalizeSpokenText('نظارة'), 'نظاره');
      expect(normalizeSpokenText('١٢ كيس'), '12 كيس');
      expect(normalizeSpokenText('UPVC، كوع!'), 'upvc كوع');
    });
  });

  group('spokenTextMatches', () {
    test('farm words match with or without ة and the article', () {
      expect(spokenTextMatches('عايز بدايه', 'بداية'), isTrue);
      expect(spokenTextMatches('وصلة البداية', 'وصلة بداية'), isFalse);
      expect(spokenTextMatches('الكوع', 'كوع'), isTrue);
      expect(spokenTextMatches('upvc', 'UPVC'), isTrue);
      expect(spokenTextMatches('ركاب', 'نظارة'), isFalse);
    });

    test('numbers match as digits or as spoken words', () {
      expect(spokenTextMatches('٣', '3'), isTrue);
      expect(spokenTextMatches('تلاتة', '3'), isTrue);
      expect(spokenTextMatches('اتناشر', '12'), isTrue);
      expect(spokenTextMatches('عشرين', '20'), isTrue);
      expect(spokenTextMatches('13', '3'), isFalse);
      expect(spokenTextMatches('خمسة', '3'), isFalse);
    });
  });
}
