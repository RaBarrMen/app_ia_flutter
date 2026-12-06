import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/chat_message.dart';

/// Excepción propia para mostrar errores entendibles en la interfaz.
class GeminiException implements Exception {
  final String message;
  GeminiException(this.message);

  @override
  String toString() => message;
}

class GeminiService {
static const String _apiKey = 'MI_CLAVE_DE_API';
  static const String _model =
      String.fromEnvironment('GEMINI_MODEL', defaultValue: 'gemini-3.5-flash-lite');
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  /// Instrucción de sistema: define el comportamiento del asistente.
  static const String _systemInstruction =
      'Eres un asistente amable que responde en español, de forma clara y breve.';

  final http.Client _client;

  GeminiService({http.Client? client}) : _client = client ?? http.Client();

  String get modelName => _model;
  bool get hasApiKey => _apiKey.isNotEmpty;

  /// Envía el historial completo (multi-turno) y devuelve la respuesta de la IA.
  Future<String> sendMessage(List<ChatMessage> history) async {
    if (!hasApiKey) {
      throw GeminiException(
          'Falta la API key. Ejecuta: flutter run --dart-define=GEMINI_API_KEY=tu_clave');
    }

    final uri = Uri.parse('$_baseUrl/$_model:generateContent');

    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': _systemInstruction}
        ]
      },
      'contents': history
          .where((m) => !m.isError)
          .map((m) => m.toGeminiJson())
          .toList(),
      'generationConfig': {
        'temperature': 0.7,
        'maxOutputTokens': 1024,
      },
    });

    try {
      // Reintentos: si el servidor está saturado (503) o hay un error
      const maxIntentos = 3;
      for (var intento = 1; ; intento++) {
        final response = await _client
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': _apiKey, 
              },
              body: body,
            )
            .timeout(const Duration(seconds: 60));

        final data = jsonDecode(utf8.decode(response.bodyBytes));
        print('Gemini ${response.statusCode} (intento $intento)');

        if (response.statusCode == 200) return _extraerTexto(data);

        final temporal = [429, 500, 502, 503, 504].contains(response.statusCode);
        if (temporal && intento < maxIntentos) {
          await Future.delayed(Duration(seconds: 2 * intento));
          continue;
        }

        final msg = data['error']?['message'] ?? 'Error desconocido';
        throw GeminiException(_traducirError(response.statusCode, msg));
      }
    } on SocketException {
      throw GeminiException('Sin conexión a internet.');
    } on TimeoutException {
      throw GeminiException('La IA tardó demasiado en responder. Intenta de nuevo.');
    } on FormatException {
      throw GeminiException('La respuesta del servidor no es un JSON válido.');
    }
  }

  String _extraerTexto(Map<String, dynamic> data) {
    final candidates = data['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      final reason = data['promptFeedback']?['blockReason'];
      throw GeminiException(reason != null
          ? 'La solicitud fue bloqueada por seguridad ($reason).'
          : 'La IA no devolvió respuesta.');
    }
    final parts = candidates[0]['content']?['parts'] as List? ?? [];
    final texto = parts
        .where((p) => p['thought'] != true)
        .map((p) => p['text'] ?? '')
        .join()
        .trim();
    if (texto.isEmpty) throw GeminiException('La IA devolvió una respuesta vacía.');
    return texto;
  }

  String _traducirError(int code, String msg) {
    switch (code) {
      case 400:
        return 'Petición inválida (400): $msg';
      case 401:
      case 403:
        return 'API key inválida o sin permisos ($code).';
      case 404:
        return 'Modelo "$_model" no encontrado (404). Cambia GEMINI_MODEL.';
      case 429:
        return 'Límite de peticiones alcanzado (429). Espera un momento.';
      case 503:
        return 'El servidor de Gemini está saturado (503). Intenta en unos segundos.';
      default:
        return 'Error del servidor ($code): $msg';
    }
  }
}