class MessageModel {
  final int messageId; // Уникальный ID сообщения (timestamp в секундах)
  final String text;
  final int senderId;
  final int receiverId;
  final bool isMe;
  final String rawHex;
  final DateTime timestamp;
  bool isDelivered; // Статус доставки сообщения

  MessageModel({
    required this.messageId,
    required this.text,
    required this.senderId,
    required this.receiverId,
    required this.isMe,
    required this.rawHex,
    required this.timestamp,
    this.isDelivered = false,
  });
}

class ChatSession {
  final int peerId;
  final List<MessageModel> messages;

  ChatSession({
    required this.peerId,
    required this.messages,
  });

  MessageModel? get lastMessage => messages.isNotEmpty ? messages.first : null;
}