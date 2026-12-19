class ChatSession {
  const ChatSession(
      {required this.id, required this.title, required this.updatedAt});
  final String id, title;
  final DateTime updatedAt;
  factory ChatSession.fromJson(Map<String, dynamic> j) => ChatSession(
      id: j['id'] as String,
      title: j['title'] as String,
      updatedAt: DateTime.parse(j['updated_at'] as String));
}

class ChatMessage {
  const ChatMessage(
      {required this.id,
      required this.role,
      required this.content,
      required this.sourceUsed,
      required this.createdAt});
  final String id, role, content;
  final bool sourceUsed;
  final DateTime createdAt;
  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
      id: j['id'] as String,
      role: j['role'] as String,
      content: j['content'] as String,
      sourceUsed: j['source_used'] as bool? ?? false,
      createdAt: DateTime.parse(j['created_at'] as String));
}
