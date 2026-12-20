import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class PaliAiBreakdownItem {
  final String word;
  final String grammar;

  const PaliAiBreakdownItem({
    required this.word,
    required this.grammar,
  });
}

class PaliAiCheckResult {
  final bool isCorrect;
  final String correctedPaliMm;
  final String correctedPaliRoman;
  final String explanation;
  final String naturalSuggestionMm;
  final String naturalSuggestionRoman;
  final List<PaliAiBreakdownItem> breakdown;

  const PaliAiCheckResult({
    required this.isCorrect,
    required this.correctedPaliMm,
    required this.correctedPaliRoman,
    required this.explanation,
    required this.naturalSuggestionMm,
    required this.naturalSuggestionRoman,
    required this.breakdown,
  });

  factory PaliAiCheckResult.fromJson(Map<String, dynamic> json) {
    final rawBreakdown = json['breakdown'];
    final items = <PaliAiBreakdownItem>[];
    if (rawBreakdown is List) {
      for (final entry in rawBreakdown) {
        if (entry is Map) {
          final w = (entry['word'] ?? '').toString().trim();
          final g = (entry['grammar'] ?? '').toString().trim();
          if (w.isNotEmpty) {
            items.add(PaliAiBreakdownItem(word: w, grammar: g));
          }
        }
      }
    }
    return PaliAiCheckResult(
      isCorrect: json['isCorrect'] == true,
      correctedPaliMm: (json['correctedPaliMm'] ?? '').toString().trim(),
      correctedPaliRoman: (json['correctedPaliRoman'] ?? '').toString().trim(),
      explanation: (json['explanation'] ?? '').toString().trim(),
      naturalSuggestionMm: (json['naturalSuggestionMm'] ?? '').toString().trim(),
      naturalSuggestionRoman:
          (json['naturalSuggestionRoman'] ?? '').toString().trim(),
      breakdown: items,
    );
  }
}

class PaliAiCheckerException implements Exception {
  final String code;
  final String messageMm;
  final String messageEn;

  const PaliAiCheckerException({
    required this.code,
    required this.messageMm,
    required this.messageEn,
  });

  String localized(bool isMyanmar) => isMyanmar ? messageMm : messageEn;
}

/// Free AI Pāḷi Grammar Checker client backed by a Cloudflare Worker + Gemini Flash.
class PaliAiCheckerService {
  PaliAiCheckerService._();

  /// Replace with your deployed Cloudflare Worker URL (e.g.
  /// `https://pali-bank-ai-checker.<your-subdomain>.workers.dev`).
  static const String defaultEndpoint =
      'https://pali-bank-ai-checker.palibank.workers.dev';

  static const int dailyLimit = 15;
  static const String _prefCountDate = 'pali_ai_check_date';
  static const String _prefCountVal = 'pali_ai_check_count';
  static const String _prefCustomEndpoint = 'pali_ai_checker_endpoint';

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static Future<String> getEndpoint() async {
    final prefs = await SharedPreferences.getInstance();
    final custom = prefs.getString(_prefCustomEndpoint)?.trim();
    if (custom != null && custom.startsWith('https://')) {
      return custom;
    }
    return defaultEndpoint;
  }

  static Future<void> setCustomEndpoint(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_prefCustomEndpoint);
    } else {
      await prefs.setString(_prefCustomEndpoint, trimmed);
    }
  }

  static Future<int> getRemainingToday() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDate = prefs.getString(_prefCountDate);
    if (savedDate != _todayKey()) return dailyLimit;
    final used = prefs.getInt(_prefCountVal) ?? 0;
    return (dailyLimit - used).clamp(0, dailyLimit);
  }

  static Future<void> _recordUsage() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    final savedDate = prefs.getString(_prefCountDate);
    final used = savedDate == today ? (prefs.getInt(_prefCountVal) ?? 0) : 0;
    await prefs.setString(_prefCountDate, today);
    await prefs.setInt(_prefCountVal, used + 1);
  }

  static Future<PaliAiCheckResult> checkSentence({
    required String text,
    required bool isMyanmar,
    http.Client? client,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const PaliAiCheckerException(
        code: 'empty',
        messageMm: 'စစ်ဆေးလိုသော ပါဠိဝါကျကို ရေးထည့်ပါ။',
        messageEn: 'Please enter a Pāḷi sentence to check.',
      );
    }
    if (trimmed.length > 600) {
      throw const PaliAiCheckerException(
        code: 'too_long',
        messageMm: 'စာသား အများဆုံး စာလုံးအရေအတွက် ၆၀၀ အထိသာ စစ်ဆေးနိုင်ပါသည်။',
        messageEn: 'Please keep your text under 600 characters.',
      );
    }

    final remaining = await getRemainingToday();
    if (remaining <= 0) {
      throw const PaliAiCheckerException(
        code: 'daily_limit',
        messageMm:
            'ယနေ့အတွက် အခမဲ့ AI စစ်ဆေးခွင့် ($dailyLimit ကြိမ်) ပြည့်သွားပါပြီ။ မနက်ဖြန်တွင် ပြန်လည်အသုံးပြုနိုင်ပါသည်။',
        messageEn:
            'You have reached today’s free limit ($dailyLimit checks). Please come back tomorrow!',
      );
    }

    final endpoint = await getEndpoint();
    final httpClient = client ?? http.Client();
    final shouldClose = client == null;
    try {
      final response = await httpClient
          .post(
            Uri.parse(endpoint),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'text': trimmed,
              'lang': isMyanmar ? 'my' : 'en',
            }),
          )
          .timeout(const Duration(seconds: 22));

      if (response.statusCode == 429) {
        throw const PaliAiCheckerException(
          code: 'rate_limited',
          messageMm:
              'ယခုချိန် AI အသုံးပြုမှု များနေပါသည်။ စက္ကန့်အနည်းငယ်အကြာ ပြန်ကြိုးစားပါ။',
          messageEn:
              'The AI service is busy right now. Please try again in a few moments.',
        );
      }
      if (response.statusCode != 200) {
        throw PaliAiCheckerException(
          code: 'server_error',
          messageMm:
              'AI ဝန်ဆောင်မှုသို့ ချိတ်ဆက်၍ မရသေးပါ (${response.statusCode})။ ခဏအကြာ ပြန်ကြိုးစားပါ။',
          messageEn:
              'Could not reach the AI service right now (${response.statusCode}). Please try again shortly.',
        );
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const PaliAiCheckerException(
          code: 'invalid_response',
          messageMm: 'AI တုံ့ပြန်ချက် ဖတ်၍မရပါ။ ထပ်မံကြိုးစားပါ။',
          messageEn: 'Invalid response from AI. Please try again.',
        );
      }

      final result = PaliAiCheckResult.fromJson(decoded);
      if (result.correctedPaliMm.isEmpty &&
          result.correctedPaliRoman.isEmpty &&
          result.explanation.isEmpty) {
        throw const PaliAiCheckerException(
          code: 'empty_response',
          messageMm: 'AI ထံမှ အဖြေအပြည့်အစုံ မရရှိပါ။ ထပ်မံကြိုးစားပါ။',
          messageEn: 'Received an empty AI response. Please try again.',
        );
      }

      await _recordUsage();
      return result;
    } on PaliAiCheckerException {
      rethrow;
    } on TimeoutException {
      throw const PaliAiCheckerException(
        code: 'timeout',
        messageMm:
            'တုံ့ပြန်ချိန် ကြာလွန်းနေပါသည်။ အင်တာနက်လိုင်း စစ်ဆေးပြီး ပြန်ကြိုးစားပါ။',
        messageEn: 'The AI request timed out. Please try again.',
      );
    } on FormatException {
      throw const PaliAiCheckerException(
        code: 'invalid_response',
        messageMm: 'AI တုံ့ပြန်ချက် ဖတ်၍မရပါ။ ထပ်မံကြိုးစားပါ။',
        messageEn: 'Invalid response from AI. Please try again.',
      );
    } on Object {
      throw const PaliAiCheckerException(
        code: 'network_error',
        messageMm:
            'အင်တာနက်ချိတ်ဆက်မှု မအောင်မြင်ပါ။ လိုင်းစစ်ဆေးပြီး ထပ်မံကြိုးစားပါ။',
        messageEn: 'Network error. Please check your connection and try again.',
      );
    } finally {
      if (shouldClose) httpClient.close();
    }
  }
}
