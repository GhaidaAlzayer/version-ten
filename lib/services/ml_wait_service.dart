// lib/services/ml_wait_service.dart

import 'dart:convert';
import 'package:http/http.dart' as http;

class MlWaitResult {
  final int    estimatedWaitMins;
  final String label;
  final String range;
  final String crowdLevel;

  const MlWaitResult({
    required this.estimatedWaitMins,
    required this.label,
    required this.range,
    required this.crowdLevel,
  });
}

class MlWaitService {
  static const String _baseUrl = 'https://qlife-api.onrender.com';

  static const Map<String, Map<String, String>> _hospitalMeta = {
    'cHguACzjo29N8fsVwsxK': {'name': 'Al-Mana Medical Center',         'branch': 'Main',       'city': 'Jubail'},
    'TFjgh3XzJgXpRC6b4jqD': {'name': 'Al-Mana Medical Center',         'branch': 'Al-Rakah',   'city': 'Dammam'},
    'XdrLz5DQQLIM2yOkKeFA': {'name': 'Al-Mana General Hospital',       'branch': 'Al-Aziziah', 'city': 'Dammam'},
    'nC1I7e7tnmITVFJXHFjL': {'name': 'Al-Mana General Hospital',       'branch': 'Main',       'city': 'Khobar'},
    'sk8zsuOYSGzU8PZH0tnz': {'name': 'Al-Mana General Hospital',       'branch': 'Main',       'city': 'Dammam'},
    'udUBB7YI5Kn292qFCqcl': {'name': 'Al-Mana General Hospital',       'branch': 'Main',       'city': 'Jubail'},
    'cjBqgyt9afdlSGhsXFW8': {'name': 'Dr. Sulaiman Al Habib Hospital', 'branch': 'Main',       'city': 'Khobar'},
    'dq6Ii3sp7pLSboZ0tLq1': {'name': 'Saudi German Hospital',          'branch': 'Main',       'city': 'Dammam'},
    'ojlqeeqymqIixMBA8mfY': {'name': 'King Fahad University Hospital', 'branch': 'Main',       'city': 'Dammam'},
  };

  static String _timeOfDay() {
    final h = DateTime.now().hour;
    if (h < 7)  return 'Early Morning';
    if (h < 10) return 'Morning';
    if (h < 12) return 'Late Morning';
    if (h < 17) return 'Afternoon';
    if (h < 21) return 'Evening';
    return 'Night';
  }

  static String _dayOfWeek() {
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    return days[DateTime.now().weekday - 1];
  }

  /// Single prediction — used by hospital_details_screen
  static Future<MlWaitResult?> predict({
    required String hospitalId,
    required int    queueLength,
    int             painScore = 5,
  }) async {
    final meta = _hospitalMeta[hospitalId];
    if (meta == null) return null;

    try {
      final resp = await http.post(
        Uri.parse('$_baseUrl/predict/from_pain_score'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'hospital_name': meta['name'],
          'branch':        meta['branch'],
          'city':          meta['city'],
          'day_of_week':   _dayOfWeek(),
          'time_of_day':   _timeOfDay(),
          'pain_score':    painScore,
          'queue_length':  queueLength,
        }),
      ).timeout(const Duration(seconds: 8));

      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body) as Map<String, dynamic>;
        return MlWaitResult(
          estimatedWaitMins: j['estimated_wait_mins'] as int,
          label:             j['estimated_wait_label'] as String,
          range:             j['confidence_range']     as String,
          crowdLevel:        j['crowd_level']          as String,
        );
      }
    } catch (_) {}
    return null;
  }

  /// Recalculate ALL patients in a hospital — call after any queue event
  static Future<void> recalculate({
    required String hospitalId,
    String triggeredBy = 'system',
  }) async {
    try {
      await http.post(
        Uri.parse('$_baseUrl/recalculate/$hospitalId'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'triggered_by': triggeredBy}),
      ).timeout(const Duration(seconds: 10));
    } catch (_) {}
  }
}