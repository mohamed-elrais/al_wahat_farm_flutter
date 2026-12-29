import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:al_wahat_farm_flutter/features/voice/data/voice_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('asks the site with the login token and reads the answer', () async {
    late http.Request sent;
    final api = VoiceApi(
      base: Uri.parse('https://staging.example.test/api/voice/'),
      accessToken: () async => 'token-1',
      client: MockClient((request) async {
        sent = request;
        return http.Response.bytes(
          utf8.encode(jsonEncode(<String, Object?>{
            'answer': 'عندك ١٢ كوع',
            'outcome': 'answered',
            'usage': <String, Object?>{'used': 3, 'limit': 40},
          })),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }),
    );

    final answer = await api.ask(
      farmId: 'farm-1',
      text: 'كم كوع',
      alternatives: const <String>['كام كوع'],
      history: const <VoiceTurn>[VoiceTurn(fromUser: true, text: 'أهلا')],
    );

    expect(sent.method, 'POST');
    expect(sent.url.toString(), 'https://staging.example.test/api/voice/ask');
    expect(sent.headers['Authorization'], 'Bearer token-1');
    expect(jsonDecode(sent.body), <String, Object?>{
      'farmId': 'farm-1',
      'text': 'كم كوع',
      'alternatives': <Object?>['كام كوع'],
      'source': 'voice',
      'history': <Object?>[
        <String, Object?>{'role': 'user', 'text': 'أهلا'},
      ],
    });
    expect(answer.answer, 'عندك ١٢ كوع');
    expect(answer.outcome, 'answered');
    expect(answer.used, 3);
    expect(answer.limit, 40);
  });

  test('no login, refusals and network failures become OperationFailures',
      () async {
    VoiceApi api(Future<http.Response> Function() respond,
            {String? token = 't'}) =>
        VoiceApi(
          base: Uri.parse('https://x.test/api/voice/'),
          accessToken: () async => token,
          client: MockClient((_) => respond()),
        );
    Future<OperationFailureKind> kindOf(VoiceApi api) async {
      try {
        await api.ask(farmId: 'f', text: 'x', typed: true);
      } on OperationFailure catch (failure) {
        return failure.kind;
      }
      fail('expected a failure');
    }

    expect(await kindOf(api(() async => http.Response('', 200), token: null)),
        OperationFailureKind.authorization);
    expect(await kindOf(api(() async => http.Response('{}', 403))),
        OperationFailureKind.authorization);
    expect(await kindOf(api(() async => http.Response('{}', 400))),
        OperationFailureKind.invalidInput);
    expect(await kindOf(api(() async => throw http.ClientException('offline'))),
        OperationFailureKind.offline);
    expect(await kindOf(api(() async => http.Response('not json', 200))),
        OperationFailureKind.unexpected);
  });

  test('an offered change is read, and the buttons post its id', () async {
    final sent = <http.Request>[];
    final api = VoiceApi(
      base: Uri.parse('https://x.test/api/voice/'),
      accessToken: () async => 't',
      client: MockClient((request) async {
        sent.add(request);
        final body = request.url.path.endsWith('/ask')
            ? <String, Object?>{
                'answer': 'هسحب ٣ كوع',
                'outcome': 'confirm',
                'expiresAt': '2026-12-28T08:02:00Z',
                'actions': <Object?>[
                  <String, Object?>{
                    'id': 'a1',
                    'kind': 'stock_out',
                    'title': 'كوع',
                    'summary': 'هسحب ٣ كوع',
                    'quantity': 3,
                    'photoUrl': 'https://x.test/p.jpg',
                  },
                  'not an action',
                ],
              }
            : <String, Object?>{'answer': 'تمام، اتسجل.', 'outcome': 'done'};
        return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
      }),
    );
    final offer = await api.ask(farmId: 'f', text: 'شيل ٣ كوع');
    expect(offer.needsConfirm, isTrue);
    expect(offer.actions.single.isStock, isTrue);
    expect(offer.actions.single.quantity, 3);
    expect(offer.expiresAt, DateTime.utc(2026, 12, 28, 8, 2));

    expect((await api.confirm('a1')).outcome, 'done');
    await api.cancel('a1');
    expect(sent.map((r) => r.url.path), <String>[
      '/api/voice/ask',
      '/api/voice/confirm',
      '/api/voice/cancel',
    ]);
    expect(jsonDecode(sent[1].body), <String, Object?>{'actionId': 'a1'});
  });

  test('a live session request gives the browser what it needs', () async {
    late http.Request sent;
    final api = VoiceApi(
      base: Uri.parse('https://staging.example.test/api/voice/'),
      accessToken: () async => 'token-1',
      client: MockClient((request) async {
        sent = request;
        return http.Response.bytes(
          utf8.encode(jsonEncode(<String, Object?>{
            'answer': '',
            'outcome': 'live',
            'voiceLogId': 'log-1',
            'provider': 'gemini',
            'maxSeconds': 300,
            'session': <String, Object?>{'url': 'wss://x', 'token': 'TEST'},
          })),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }),
    );

    final start = await api.startLive('farm-1');
    expect(sent.url.toString(),
        'https://staging.example.test/api/voice/live/start');
    expect(jsonDecode(sent.body), <String, Object?>{'farmId': 'farm-1'});
    expect(start.isLive, isTrue);
    final config = start.clientConfig('farm-1');
    expect(config['toolUrl'],
        'https://staging.example.test/api/voice/live/tool');
    expect(config['endUrl'], 'https://staging.example.test/api/voice/live/end');
    expect(config['accessToken'], 'token-1');
    expect(config['voiceLogId'], 'log-1');
    expect(config['provider'], 'gemini');
  });
}
