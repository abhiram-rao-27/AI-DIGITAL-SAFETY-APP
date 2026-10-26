import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// Service that interfaces with the Groq Cloud API for AI-based scam and app security analysis.
class GroqService {
  static const String _endpoint = 'https://api.groq.com/openai/v1/chat/completions';
  
  /// High-speed, token-efficient model available on the Groq free tier.
  static const String defaultModel = 'openai/gpt-oss-20b';

  // In-memory cache to conserve Groq free-tier tokens (TPM/RPM)
  static final Map<String, Map<String, dynamic>> _appAnalysisCache = {};
  static final Map<String, Map<String, dynamic>> _messageAnalysisCache = {};

  final http.Client _client;
  final String? _explicitApiKey;
  final String model;

  GroqService({
    http.Client? client,
    String? apiKey,
    String? model,
  })  : _client = client ?? http.Client(),
        _explicitApiKey = apiKey,
        model = model ??
            (dotenv.isInitialized ? dotenv.env['GROQ_MODEL'] : null) ??
            defaultModel;

  /// Retrieves the Groq API key from explicit config or dotenv, stripping quotes if present.
  /// Safely handles uninitialized dotenv scenarios.
  String get apiKey {
    final explicit = _explicitApiKey;
    if (explicit != null && explicit.isNotEmpty) {
      return explicit;
    }
    if (!dotenv.isInitialized) {
      return '';
    }
    var key = dotenv.env['GROQ_API_KEY'] ?? '';
    key = key.trim();
    if (key.length >= 2 &&
        ((key.startsWith('"') && key.endsWith('"')) ||
            (key.startsWith("'") && key.endsWith("'")))) {
      key = key.substring(1, key.length - 1).trim();
    }
    return key;
  }

  /// Evaluates the verdict strictly based on the risk score (0-100):
  /// - > 75: "SCAM" (High Risk)
  /// - <= 75 and > 40: "SUSPICIOUS" (Mild Risk)
  /// - <= 40: "SAFE"
  static String getVerdictFromScore(int riskScore) {
    if (riskScore > 75) {
      return 'SCAM';
    } else if (riskScore > 40) {
      return 'SUSPICIOUS';
    } else {
      return 'SAFE';
    }
  }

  /// Clears in-memory caches (useful for testing or full re-scans).
  static void clearCache() {
    _appAnalysisCache.clear();
    _messageAnalysisCache.clear();
  }

  /// Analyzes an incoming SMS / notification message for scam or fraud indicators.
  ///
  /// Returns a map with keys: 'verdict' (SCAM, SUSPICIOUS, or SAFE), 'risk_score' (0-100), and 'reason'.
  /// In case of network failure or parsing errors, returns verdict 'UNKNOWN'.
  Future<Map<String, dynamic>> analyzeMessage(String messageText) async {
    final cacheKey = messageText.trim();
    if (_messageAnalysisCache.containsKey(cacheKey)) {
      return _messageAnalysisCache[cacheKey]!;
    }

    final prompt =
        "You are a scam detection AI for elderly users. Analyze the following SMS text. "
        "Return ONLY a JSON object with keys: 'verdict' (SCAM, SUSPICIOUS, or SAFE), 'risk_score' (0-100), and 'reason'. "
        "Message: $messageText";

    try {
      final key = apiKey;
      if (key.isEmpty) {
        debugPrint('[GroqService] Warning: GROQ_API_KEY is missing or empty.');
        return {
          'verdict': 'UNKNOWN',
          'risk_score': 0,
          'reason': 'API key not configured',
        };
      }

      http.Response response = await _client.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $key',
        },
        body: jsonEncode({
          'model': model,
          'messages': [
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.1,
          'response_format': {'type': 'json_object'},
        }),
      );

      // Handle 429 Rate Limit with automatic backoff retry
      if (response.statusCode == 429) {
        debugPrint('[GroqService] Rate limit 429 hit. Waiting 2.8s to retry...');
        await Future.delayed(const Duration(milliseconds: 2800));
        response = await _client.post(
          Uri.parse(_endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $key',
          },
          body: jsonEncode({
            'model': model,
            'messages': [
              {'role': 'user', 'content': prompt},
            ],
            'temperature': 0.1,
            'response_format': {'type': 'json_object'},
          }),
        );
      }

      if (response.statusCode != 200) {
        debugPrint('[GroqService] analyzeMessage HTTP error ${response.statusCode}: ${response.body}');
        return {
          'verdict': 'UNKNOWN',
          'risk_score': 0,
          'reason': 'Groq API returned error status ${response.statusCode}',
        };
      }

      final bodyJson = jsonDecode(response.body);
      final content = bodyJson['choices']?[0]?['message']?['content'] as String? ?? '';
      final parsed = _extractJson(content);

      final riskScore = int.tryParse(parsed['risk_score']?.toString() ?? '') ??
          (parsed['verdict']?.toString().toUpperCase() == 'SCAM'
              ? 90
              : parsed['verdict']?.toString().toUpperCase() == 'SUSPICIOUS'
                  ? 50
                  : 0);
      final reason = parsed['reason']?.toString() ?? '';

      // Risk Threshold Logic:
      // If score > 75: Verdict is "SCAM" (High Risk).
      // If score <= 75 and > 40: Verdict is "SUSPICIOUS" (Mild Risk).
      // If score <= 40: Verdict is "SAFE".
      final String verdict = getVerdictFromScore(riskScore);

      final result = {
        'verdict': verdict,
        'risk_score': riskScore,
        'reason': reason,
      };

      _messageAnalysisCache[cacheKey] = result;
      return result;
    } catch (e) {
      debugPrint('[GroqService] analyzeMessage exception: $e');
      return {
        'verdict': 'UNKNOWN',
        'risk_score': 0,
        'reason': 'Error analyzing message: $e',
      };
    }
  }

  /// Analyzes an Android app and its requested permissions for potential privacy or security risks.
  ///
  /// Returns a map with keys: 'verdict' (SAFE, SUSPICIOUS, or HIGH RISK), 'risk_score' (0-100), and 'reason'.
  /// In case of network failure or parsing errors, returns verdict 'UNKNOWN'.
  Future<Map<String, dynamic>> analyzeApp(
    String appName,
    String packageName,
    List<String> permissions,
  ) async {
    final cacheKey = '$packageName:${permissions.join(',')}';
    if (_appAnalysisCache.containsKey(cacheKey)) {
      return _appAnalysisCache[cacheKey]!;
    }

    final prompt =
        "You are a cybersecurity AI analyzing Android apps for elderly users. "
        "Analyze this app: Name: $appName, Package: $packageName, Permissions: $permissions. "
        "Guidelines: Legitimate, well-known mainstream apps (like e-commerce, shopping, banking, entertainment, food delivery, and social networks) "
        "that use permissions for standard functionality (e.g., SMS for OTP auto-fill, audio for voice search, location for delivery/navigation) "
        "should be classified as SAFE. Only classify as HIGH RISK if the app appears to be malware, spyware, deceptive, or requests dangerous "
        "permissions completely abusive or unrelated to its functionality. "
        "Return ONLY a JSON object with keys: 'verdict' (SAFE, SUSPICIOUS, or HIGH RISK), 'risk_score' (0-100), and 'reason'.";

    try {
      final key = apiKey;
      if (key.isEmpty) {
        debugPrint('[GroqService] Warning: GROQ_API_KEY is missing or empty.');
        return {
          'verdict': 'UNKNOWN',
          'risk_score': 0,
          'reason': 'API key not configured',
        };
      }

      http.Response response = await _client.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $key',
        },
        body: jsonEncode({
          'model': model,
          'messages': [
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.1,
          'response_format': {'type': 'json_object'},
        }),
      );

      // Handle 429 Rate Limit with automatic backoff retry
      if (response.statusCode == 429) {
        debugPrint('[GroqService] Rate limit 429 hit for $packageName. Waiting 2.8s to retry...');
        await Future.delayed(const Duration(milliseconds: 2800));
        response = await _client.post(
          Uri.parse(_endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $key',
          },
          body: jsonEncode({
            'model': model,
            'messages': [
              {'role': 'user', 'content': prompt},
            ],
            'temperature': 0.1,
            'response_format': {'type': 'json_object'},
          }),
        );
      }

      if (response.statusCode != 200) {
        debugPrint('[GroqService] analyzeApp HTTP error ${response.statusCode}: ${response.body}');
        return {
          'verdict': 'UNKNOWN',
          'risk_score': 0,
          'reason': 'Groq API returned error status ${response.statusCode}',
        };
      }

      final bodyJson = jsonDecode(response.body);
      final content = bodyJson['choices']?[0]?['message']?['content'] as String? ?? '';
      final parsed = _extractJson(content);

      final riskScore = int.tryParse(parsed['risk_score']?.toString() ?? '') ??
          (parsed['verdict']?.toString().toUpperCase() == 'SCAM'
              ? 90
              : parsed['verdict']?.toString().toUpperCase() == 'SUSPICIOUS'
                  ? 50
                  : 0);
      final reason = parsed['reason']?.toString() ?? '';

      // For app analysis, map score > 75 to HIGH RISK
      final scoreVerdict = getVerdictFromScore(riskScore);
      final String verdict = scoreVerdict == 'SCAM' ? 'HIGH RISK' : scoreVerdict;

      final result = {
        'verdict': verdict,
        'risk_score': riskScore,
        'reason': reason,
      };

      _appAnalysisCache[cacheKey] = result;
      return result;
    } catch (e) {
      debugPrint('[GroqService] analyzeApp exception: $e');
      return {
        'verdict': 'UNKNOWN',
        'risk_score': 0,
        'reason': 'Error analyzing app: $e',
      };
    }
  }

  /// Robust JSON extraction: handles markdown fences (```json ... ```) and surrounding prose.
  Map<String, dynamic> _extractJson(String content) {
    var raw = content.trim();

    // Remove markdown code fences if present
    if (raw.startsWith('```')) {
      final lines = raw.split('\n');
      if (lines.first.startsWith('```')) {
        lines.removeAt(0);
      }
      if (lines.isNotEmpty && lines.last.trim() == '```') {
        lines.removeLast();
      }
      raw = lines.join('\n').trim();
    }

    // Attempt direct decode
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {}

    // Extract between first { and last }
    final firstBrace = raw.indexOf('{');
    final lastBrace = raw.lastIndexOf('}');
    if (firstBrace != -1 && lastBrace != -1 && lastBrace > firstBrace) {
      final substring = raw.substring(firstBrace, lastBrace + 1);
      final decoded = jsonDecode(substring);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    }

    throw FormatException('Could not parse JSON from response content: $content');
  }
}
