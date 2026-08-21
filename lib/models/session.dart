import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One message in a conversation. kind: 'text' or 'review'
/// ('review' renders as a score card with a button to the full review).
class ChatMessage {
  final String role; // 'user' | 'assistant'
  final String content;
  final String kind;

  /// For kind == 'review': the full frozen review this card shows.
  /// Each card keeps its own copy, so uploading a second resume
  /// never changes an earlier card.
  final Map<String, dynamic>? data;

  ChatMessage(this.role, this.content, {this.kind = 'text', this.data});

  Map<String, dynamic> toJson() =>
      {'role': role, 'content': content, 'kind': kind, 'data': data};

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        j['role']?.toString() ?? 'assistant',
        j['content']?.toString() ?? '',
        kind: j['kind']?.toString() ?? 'text',
        data: j['data'] as Map<String, dynamic>?,
      );
}

/// A saved conversation (like one chat in the sidebar).
class Session {
  final String id;
  String title;
  final DateTime createdAt;
  String stage; // askRole | askEmployment | askUpload | coaching
  String targetRole;
  String employment;
  String jobDescription;
  String jobsPrompt; // '' | 'pending' | 'done' 
  List<ChatMessage> messages;

  /// Full stored review (score, summary, lists, resume_text, profile).
  Map<String, dynamic>? review;

  Session({
    required this.id,
    required this.title,
    required this.createdAt,
    this.stage = 'askRole',
    this.targetRole = '',
    this.employment = '',
    this.jobDescription = '',
    this.jobsPrompt = '',
    List<ChatMessage>? messages,
    this.review,
  }) : messages = messages ?? [];

  factory Session.fresh() => Session(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: 'New chat',
        createdAt: DateTime.now(),
        messages: [
          ChatMessage(
              'assistant',
              "Hi! 👋 I'm Remi, your resume buddy.\n\nLet's get you set up "
              "in under a minute.\n\nFirst: what role are you aiming for?\n"
              "(e.g. Android Developer, Data Analyst, Product Manager…)"),
        ],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'stage': stage,
        'targetRole': targetRole,
        'employment': employment,
        'jobDescription': jobDescription,
        'jobsPrompt': jobsPrompt,
        'messages': messages.map((m) => m.toJson()).toList(),
        'review': review,
      };

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id']?.toString() ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        title: j['title']?.toString() ?? 'Chat',
        createdAt:
            DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
                DateTime.now(),
        stage: j['stage']?.toString() ?? 'askRole',
        targetRole: j['targetRole']?.toString() ?? '',
        employment: j['employment']?.toString() ?? '',
        jobDescription: j['jobDescription']?.toString() ?? '',
        jobsPrompt: j['jobsPrompt']?.toString() ?? '',
        messages: (j['messages'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(ChatMessage.fromJson)
            .toList(),
        review: j['review'] as Map<String, dynamic>?,
      );
}

/// Saves/loads all sessions on the device.
class SessionStore {
  static const _key = 'sessions_v1';

  static Future<List<Session>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map(Session.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<Session> sessions) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(sessions.map((s) => s.toJson()).toList()));
  }
}
