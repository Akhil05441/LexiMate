import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  // ⚠️ KEEP YOUR WORKING KEY HERE
  static const String _apiKey = "AIzaSyAExRIMyB_3gaaDEug4gsS6RpNfGL6BVNg";

  // Auto-Discovery Code (Keeps your app working)
  Future<GenerativeModel> _getSmartModel() async {
    try {
      final url = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models?key=$_apiKey');
      final response = await http.get(url);
      String bestModelName = 'gemini-1.5-flash';

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final models = data['models'] as List;
        final available = models
            .where((m) => m['supportedGenerationMethods'].contains('generateContent'))
            .map((m) => m['name'].toString().replaceFirst('models/', ''))
            .toList();

        if (available.contains('gemini-1.5-flash')) bestModelName = 'gemini-1.5-flash';
        else if (available.contains('gemini-pro')) bestModelName = 'gemini-pro';
        else if (available.isNotEmpty) bestModelName = available.first;
      }
      return GenerativeModel(model: bestModelName, apiKey: _apiKey);
    } catch (e) {
      return GenerativeModel(model: 'gemini-1.5-flash', apiKey: _apiKey);
    }
  }

  /// 1. Simplify Text with Language Selection
  Future<String> simplifyText(String text, String language) async {
    try {
      final model = await _getSmartModel();
      // NLP Prompt: Translate AND Simplify
      final prompt = "Act as a special education tutor. Rewrite the following text to be simple and easy to read for a student with dyslexia. Translate the result into $language. Text: $text";
      
      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);
      return response.text ?? "No response.";
    } catch (e) {
      return "Error: $e";
    }
  }

  /// 2. Analyze Image with Language Selection
  Future<String> analyzeImage(Uint8List imageBytes, String language) async {
    try {
      final model = await _getSmartModel();
      final prompt = "Analyze this image. If it's text, extract it and rewrite it simply for a student in $language. If it's a diagram, explain it simply in $language.";
      
      final content = [
        Content.multi([TextPart(prompt), DataPart('image/jpeg', imageBytes)])
      ];
      
      final response = await model.generateContent(content);
      return response.text ?? "I couldn't see that clearly.";
    } catch (e) {
      return "Vision Error: $e";
    }
  }
}