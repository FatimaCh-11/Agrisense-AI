import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../domain/chat_models.dart';

final chatRepositoryProvider =
    Provider((ref) => ChatRepository(Supabase.instance.client));

class ChatServiceException implements Exception {
  const ChatServiceException(this.message);
  final String message;
}

class ChatRepository {
  ChatRepository(this.client);
  final SupabaseClient client;

  Future<List<ChatSession>> sessions() async {
    final rows = await client
        .from('chat_sessions')
        .select('id,title,updated_at')
        .order('updated_at', ascending: false)
        .limit(30);
    return rows.map((e) => ChatSession.fromJson(e)).toList();
  }

  Future<ChatSession> createSession() async {
    final row = await client
        .from('chat_sessions')
        .insert({'user_id': client.auth.currentUser!.id})
        .select('id,title,updated_at')
        .single();
    return ChatSession.fromJson(row);
  }

  Future<List<ChatMessage>> messages(String sessionId) async {
    final rows = await client
        .from('chat_messages')
        .select('id,role,content,source_used,created_at')
        .eq('session_id', sessionId)
        .order('created_at')
        .limit(200);
    return rows
        .where((e) => e['role'] != 'system')
        .map((e) => ChatMessage.fromJson(e))
        .toList();
  }

  Future<void> streamReply(
      {required String sessionId,
      required String message,
      required String language,
      required void Function(String) onDelta,
      required void Function(bool) onSource,
      required void Function(String) onError}) async {
    var session = client.auth.currentSession;
    if (session == null) {
      throw const ChatServiceException('Your session expired. Sign in again.');
    }
    final expiresAt = session.expiresAt;
    if (expiresAt != null &&
        expiresAt <= DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60) {
      try {
        session = (await client.auth.refreshSession()).session;
      } on AuthException {
        throw const ChatServiceException(
            'Your session expired. Sign in again.');
      }
    }
    final token = session?.accessToken;
    if (token == null) throw Exception('Your session expired. Sign in again.');
    final base = AppConfig.supabaseUrl.replaceFirst(RegExp(r'/+$'), '');
    final request = http.Request(
        'POST', Uri.parse('$base/functions/v1/kisan-chat'))
      ..headers.addAll({
        'Authorization': 'Bearer $token',
        'apikey': AppConfig.supabaseAnonKey,
        'Content-Type': 'application/json',
        'Accept': 'text/event-stream'
      })
      ..body = jsonEncode(
          {'session_id': sessionId, 'message': message, 'language': language});
    final transport = http.Client();
    try {
      final response = await transport.send(request);
      if (response.statusCode != 200) {
        final raw = await response.stream.transform(utf8.decoder).join();
        String messageText = 'The assistant is unavailable right now.';
        try {
          messageText =
              (jsonDecode(raw) as Map)['error']?.toString() ?? messageText;
        } catch (_) {/* Keep friendly fallback. */}
        throw ChatServiceException(messageText);
      }
      await for (final line in response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (!line.startsWith('data:')) continue;
        try {
          final event =
              jsonDecode(line.substring(5).trim()) as Map<String, dynamic>;
          switch (event['type']) {
            case 'meta':
              onSource(event['used_knowledge_base'] as bool? ??
                  event['source_used'] as bool? ??
                  false);
              break;
            case 'delta':
              onDelta(event['text'] as String? ?? '');
              break;
            case 'error':
              onError(
                  event['message'] as String? ?? 'The reply was interrupted.');
              break;
          }
        } catch (error) {
          if (error is FormatException) continue;
          rethrow;
        }
      }
    } finally {
      transport.close();
    }
  }
}
