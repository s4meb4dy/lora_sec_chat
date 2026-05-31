import 'package:flutter/material.dart';
import '../../core/models/chat_models.dart';

class ChatsListTab extends StatelessWidget {
  final List<ChatSession> chatSessions;
  final Function(int) onChatSelected;
  final Function(int) onNewChatCreated;

  const ChatsListTab({
    super.key,
    required this.chatSessions,
    required this.onChatSelected,
    required this.onNewChatCreated,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Сообщения LoRa')),
      body: chatSessions.isEmpty
          ? const Center(child: Text('Нет активных чатов.\nНажмите (+), чтобы начать.', textAlign: TextAlign.center))
          : ListView.builder(
              itemCount: chatSessions.length,
              itemBuilder: (context, index) {
                final session = chatSessions[index];
                final lastMsg = session.lastMessage;
                return ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.teal,
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  title: Text('Нода ID: ${session.peerId}'),
                  subtitle: Text(
                    lastMsg != null ? lastMsg.text : 'Нет сообщений',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(lastMsg != null 
                      ? "${lastMsg.timestamp.hour}:${lastMsg.timestamp.minute.toString().padLeft(2,'0')}" 
                      : ""),
                  onTap: () => onChatSelected(session.peerId),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateChatDialog(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showCreateChatDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новый чат'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Введите ID собеседника'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          ElevatedButton(
            onPressed: () {
              final id = int.tryParse(controller.text);
              if (id != null) {
                Navigator.pop(context);
                onNewChatCreated(id);
              }
            },
            child: const Text('Создать'),
          ),
        ],
      ),
    );
  }
}