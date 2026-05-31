import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/models/chat_models.dart';

class ChatRoomScreen extends StatefulWidget {
  final ChatSession session;
  final int myId;
  final Stream<void> updateStream; 
  final Function(String) onSendMessage;

  const ChatRoomScreen({
    super.key,
    required this.session,
    required this.myId,
    required this.updateStream, 
    required this.onSendMessage,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _textController = TextEditingController();
  StreamSubscription? _updateSubscription; 

  @override
  void initState() {
    super.initState();
    _updateSubscription = widget.updateStream.listen((_) {
      if (mounted) {
        setState(() {}); 
      }
    });
  }

  @override
  void dispose() {
    _updateSubscription?.cancel(); 
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Чат с Нодой ${widget.session.peerId}')),
      body: Column(
        children: [
          Expanded(
            child: widget.session.messages.isEmpty
                ? const Center(child: Text('Нет сообщений. Напишите что-нибудь!'))
                : ListView.builder(
                    reverse: true,
                    itemCount: widget.session.messages.length,
                    itemBuilder: (context, index) {
                      final msg = widget.session.messages[index];
                      return Align(
                        alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
                        // Ограничиваем максимальную ширину контейнера до 80% экрана
                        child: FractionallySizedBox(
                          widthFactor: 0.8,
                          alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: Align(
                            // Сжимаем баббл под фактический размер текста
                            alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: msg.isMe ? Colors.teal[700] : Colors.grey[850],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: msg.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                children: [
                                  Text(msg.text, style: const TextStyle(fontSize: 16, color: Colors.white)),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        "${msg.timestamp.hour}:${msg.timestamp.minute.toString().padLeft(2, '0')}",
                                        style: const TextStyle(fontSize: 10, color: Colors.white60),
                                      ),
                                      if (msg.isMe) ...[
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.done, // Всегда одна галочка
                                          size: 14,
                                          // Синяя при доставке (ACK), серая — в пути
                                          color: msg.isDelivered ? Colors.blueAccent : Colors.white38,
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    decoration: const InputDecoration(
                      hintText: 'Введите зашифрованный текст...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.teal),
                  onPressed: () {
                    if (_textController.text.trim().isNotEmpty) {
                      widget.onSendMessage(_textController.text.trim());
                      _textController.clear();
                      setState(() {}); 
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}