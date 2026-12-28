import 'dart:async';
import 'dart:convert';

import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// One earlier turn of the conversation, sent back so follow-up questions
/// make sense ("and the ركاب?").
class VoiceTurn {
  const VoiceTurn({required this.fromUser, required this.text});

  final bool fromUser;
  final String text;

  Map<String, Object?> toJson() => <String, Object?>{
        'role': fromUser ? 'user' : 'assistant',
        'text': text,
      };
}

/// The assistant's answer: always something to say.
class VoiceAnswer {
  const VoiceAnswer({
    required this.answer,
    required this.outcome,
    this.used,
    this.limit,
  });

  final String answer;

  /// answered, off_topic, limited, unavailable, not_set_up or error.
  final String outcome;

  /// Requests used today and the daily limit, when the server says.
  final int? used;
  final int? limit;

  factory VoiceAnswer.fromJson(Map<String, Object?> json) {
    final usage = json['usage'];
    return VoiceAnswer(
      answer: json['answer'] as String? ?? '',
      outcome: json['outcome'] as String? ?? 'error',
      used: usage is Map ? (usage['used'] as num?)?.toInt() : null,
      limit: usage is Map ? (usage['limit'] as num?)?.toInt() : null,
    );
  }
}

/// Client for the voice assistant on the app's own site (`/api/voice`, a
/// Cloudflare Pages Function; VOICE_ASSISTANT.md). It sends what was heard
/// or typed with the user's Supabase login token. The AI key stays on the
/// server.
class VoiceApi {
  VoiceApi({
    required Uri base,
    required Future<String?> Function() accessToken,
    http.Client? client,
  })  : _base = base,
        _accessToken = accessToken,
        _client = client ?? http.Client();

  factory VoiceApi.forSupabase(SupabaseClient supabase,
          {http.Client? client}) =>
      VoiceApi(
        base: defaultBase(),
        client: client,
        accessToken: () async {
          var session = supabase.auth.currentSession;
          if (session != null && session.isExpired) {
            session = (await supabase.auth.refreshSession()).session;
          }
          return session?.accessToken;
        },
      );

  /// The web app calls its own site (staging calls staging). Native builds
  /// call production unless PHOTO_API_URL names another site.
  static Uri defaultBase() {
    const configured = String.fromEnvironment('PHOTO_API_URL');
    if (configured.isNotEmpty) return Uri.parse('$configured/api/voice/');
    if (kIsWeb) return Uri.base.resolve('/api/voice/');
    return Uri.parse('https://al-wahat-farm.pages.dev/api/voice/');
  }

  final Uri _base;
  final Future<String?> Function() _accessToken;
  final http.Client _client;

  Future<VoiceAnswer> ask({
    required String farmId,
    required String text,
    List<String> alternatives = const <String>[],
    bool typed = false,
    List<VoiceTurn> history = const <VoiceTurn>[],
  }) async {
    final token = await _accessToken();
    if (token == null) {
      throw const OperationFailure(
        OperationFailureKind.authorization,
        'Sign in again to use the assistant.',
      );
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            _base.resolve('ask'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(<String, Object?>{
              'farmId': farmId,
              'text': text,
              'alternatives': alternatives,
              'source': typed ? 'typed' : 'voice',
              'history': history.map((t) => t.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 45));
    } on TimeoutException catch (error) {
      throw OperationFailure(
        OperationFailureKind.offline,
        'The assistant did not answer.',
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw OperationFailure(
        OperationFailureKind.offline,
        'The assistant could not be reached.',
        cause: error,
      );
    }
    final status = response.statusCode;
    if (status == 200) {
      try {
        return VoiceAnswer.fromJson(jsonDecode(utf8.decode(response.bodyBytes))
            as Map<String, Object?>);
      } catch (error) {
        throw OperationFailure(OperationFailureKind.unexpected,
            'The assistant answered something unexpected.',
            cause: error);
      }
    }
    final kind = switch (status) {
      401 || 403 => OperationFailureKind.authorization,
      400 || 413 => OperationFailureKind.invalidInput,
      404 => OperationFailureKind.notFound,
      _ => OperationFailureKind.unexpected,
    };
    throw OperationFailure(kind, 'The assistant refused the request.',
        cause: 'HTTP $status');
  }
}
