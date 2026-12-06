enum Role { user, model }

/// Modelo que representa un mensaje dentro de la conversación.
class ChatMessage {
  final Role role;
  final String text;
  final DateTime time;
  final bool isError;

  ChatMessage({
    required this.role,
    required this.text,
    DateTime? time,
    this.isError = false,
  }) : time = time ?? DateTime.now();

  bool get isUser => role == Role.user;

  /// Convierte el mensaje al formato JSON que espera la API de Gemini:
  Map<String, dynamic> toGeminiJson() => {
        'role': role.name,
        'parts': [
          {'text': text}
        ],
      };
}
