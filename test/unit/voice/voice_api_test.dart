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
}
