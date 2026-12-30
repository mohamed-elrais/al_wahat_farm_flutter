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

/// A change the assistant offers (stock in or out, start or finish a task,
/// a schedule).
/// Nothing happens until the person presses the green button.
class VoiceAction {
  const VoiceAction({
    required this.id,
    required this.kind,
    required this.title,
    required this.summary,
    this.quantity,
    this.unit,
    this.inStock,
    this.photoUrl,
    this.categoryCode,
    this.taskType,
  });

  final String id;

  /// stock_out, stock_in, start_task, complete_task or schedule (title: the
  /// kind and where, the product and dose, the dates, then the time and how
  /// often, one per line; taskType is the schedule's kind).
  final String kind;
  final String title;

  /// What the phone says, ending with "موافق؟".
  final String summary;
  final num? quantity;
  final String? unit;
  final num? inStock;
  final String? photoUrl;
  final String? categoryCode;
  final String? taskType;

  bool get isStock => kind == 'stock_out' || kind == 'stock_in';

  static VoiceAction? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final kind = value['kind'];
    if (id is! String || kind is! String) return null;
    return VoiceAction(
      id: id,
      kind: kind,
      title: value['title'] as String? ?? '',
      summary: value['summary'] as String? ?? '',
      quantity: value['quantity'] as num?,
      unit: value['unit'] as String?,
      inStock: value['inStock'] as num?,
      photoUrl: value['photoUrl'] as String?,
      categoryCode: value['categoryCode'] as String?,
      taskType: value['taskType'] as String?,
    );
  }
}

/// The assistant's answer: always something to say.
class VoiceAnswer {
  const VoiceAnswer({
    required this.answer,
    required this.outcome,
    this.used,
    this.limit,
    this.actions = const <VoiceAction>[],
    this.expiresAt,
  });

  final String answer;

  /// answered, off_topic, limited, unavailable, not_set_up or error.
  final String outcome;

  /// Requests used today and the daily limit, when the server says.
  final int? used;
  final int? limit;

  /// With outcome `confirm`: the change offered, or 2 to 3 choices when more
  /// than one item could match.
  final List<VoiceAction> actions;

  /// When the offer runs out (about 2 minutes).
  final DateTime? expiresAt;

  bool get needsConfirm => outcome == 'confirm' && actions.isNotEmpty;

  factory VoiceAnswer.fromJson(Map<String, Object?> json) {
    final usage = json['usage'];
    final actions = json['actions'];
    return VoiceAnswer(
      answer: json['answer'] as String? ?? '',
      outcome: json['outcome'] as String? ?? 'error',
      used: usage is Map ? (usage['used'] as num?)?.toInt() : null,
      limit: usage is Map ? (usage['limit'] as num?)?.toInt() : null,
      actions: actions is List
          ? actions.map(VoiceAction.fromJson).whereType<VoiceAction>().toList()
          : const <VoiceAction>[],
      expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? ''),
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
    return _post('ask', <String, Object?>{
      'farmId': farmId,
      'text': text,
      'alternatives': alternatives,
      'source': typed ? 'typed' : 'voice',
      'history': history.map((t) => t.toJson()).toList(),
    });
  }

  /// The green button: makes the offered change. Pressing twice is safe.
  Future<VoiceAnswer> confirm(String actionId) =>
      _post('confirm', <String, Object?>{'actionId': actionId});

  /// The red button: drops the offer (and the other choices with it).
  Future<VoiceAnswer> cancel(String actionId) =>
      _post('cancel', <String, Object?>{'actionId': actionId});

  /// Live trial: asks the server for one live session (a short-lived token
  /// for the AI provider, VOICE_ASSISTANT.md "7. Live trial"). The answer is
  /// either `outcome: live` with the session, or a spoken line (limit, not
  /// set up, unavailable) like [ask]'s.
  Future<LiveStart> startLive(String farmId) async {
    final sent = await _send('live/start', <String, Object?>{'farmId': farmId});
    return LiveStart(
      json: sent.json,
      accessToken: sent.accessToken,
      toolUrl: _base.resolve('live/tool'),
      endUrl: _base.resolve('live/end'),
    );
  }

  Future<VoiceAnswer> _post(String route, Map<String, Object?> body) async {
    final sent = await _send(route, body);
    try {
      return VoiceAnswer.fromJson(sent.json);
    } catch (error) {
      throw OperationFailure(OperationFailureKind.unexpected,
          'The assistant answered something unexpected.',
          cause: error);
    }
  }

  Future<_Sent> _send(String route, Map<String, Object?> body) async {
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
            _base.resolve(route),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 75));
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
      final Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (error) {
        throw OperationFailure(OperationFailureKind.unexpected,
            'The assistant answered something unexpected.',
            cause: error);
      }
      if (decoded is! Map<String, Object?>) {
        throw const OperationFailure(OperationFailureKind.unexpected,
            'The assistant answered something unexpected.');
      }
      return _Sent(decoded, token);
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

class _Sent {
  const _Sent(this.json, this.accessToken);

  final Map<String, Object?> json;
  final String accessToken;
}

/// The server's answer to a live session request, with what the browser
/// needs to call the farm tools during the session.
class LiveStart {
  const LiveStart({
    required this.json,
    required this.accessToken,
    required this.toolUrl,
    required this.endUrl,
  });

  final Map<String, Object?> json;

  /// The person's own app login, for live/tool and live/end.
  final String accessToken;
  final Uri toolUrl;
  final Uri endUrl;

  bool get isLive => json['outcome'] == 'live' && json['session'] is Map;

  /// The spoken line when no session was started (limit, not set up...).
  String get answer => json['answer'] as String? ?? '';

  /// What failed, in the AI provider's words, when the server says.
  String? get detail => json['detail'] as String?;

  /// What web/live_client.js gets to start the session.
  Map<String, Object?> clientConfig(String farmId) => <String, Object?>{
        'provider': json['provider'],
        'session': json['session'],
        'maxSeconds': json['maxSeconds'],
        'voiceLogId': json['voiceLogId'],
        'farmId': farmId,
        'toolUrl': toolUrl.toString(),
        'endUrl': endUrl.toString(),
        'accessToken': accessToken,
        'bargeIn': false,
      };
}
