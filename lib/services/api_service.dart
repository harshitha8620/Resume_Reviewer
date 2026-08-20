import 'dart:convert';

import 'package:http/http.dart' as http;

import '../app_config.dart';
import '../models/review.dart';
import 'auth_service.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class ApiService {
  static Uri _uri(String path) {
    final base = AppConfig.apiUrl.endsWith('/')
        ? AppConfig.apiUrl.substring(0, AppConfig.apiUrl.length - 1)
        : AppConfig.apiUrl;
    return Uri.parse('$base$path');
  }

  static Future<Map<String, dynamic>> _post(
      String path, Map<String, dynamic> body) async {
    final token = await AuthService.idToken();
    final resp = await http
        .post(
          _uri(path),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 150));

    final Map<String, dynamic> data;
    try {
      data = jsonDecode(resp.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Unexpected server response (${resp.statusCode})');
    }
    if (resp.statusCode != 200) {
      throw ApiException(data['error']?.toString() ??
          'Request failed (${resp.statusCode})');
    }
    return data;
  }

  /// Uploads the resume (PDF or DOCX) plus the user's goals; returns the review.
  static Future<ResumeReview> reviewResume({
    required String filename,
    required List<int> fileBytes,
    required Map<String, String> profile,
  }) async {
    final data = await _post('/review', {
      'filename': filename,
      'file_base64': base64Encode(fileBytes),
      'profile': profile,
    });
    return ResumeReview.fromJson(
      data['review'] as Map<String, dynamic>,
      data['resume_text']?.toString() ?? '',
      profile,
    );
  }


  /// Pre-review interview: sends the intake conversation, returns Remi's
  /// next (adaptive) question.
  static Future<String> intake({
    required List<Map<String, String>> messages,
  }) async {
    final data = await _post('/intake', {'messages': messages});
    return data['reply']?.toString() ?? '';
  }

  /// Sends the conversation so far; returns the coach's reply.
  static Future<String> chat({
    required ResumeReview review,
    required List<Map<String, String>> messages,
  }) async {
    final data = await _post('/chat', {
      'resume_text': review.resumeText,
      'review_summary': review.summary,
      'profile': review.profile,
      'messages': messages,
    });
    return data['reply']?.toString() ?? '';
  }
}
