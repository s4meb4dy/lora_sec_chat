import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/models/chat_models.dart';
import '../../core/logger/dev_logger.dart';
import '../../encryption_service.dart';
import '../../notification_service.dart';
import '../tabs/chats_list_tab.dart';
import '../tabs/settings_tab.dart';
import 'chat_room_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final int initialMyId;
  final Stream<List<int>> incomingDataStream; 
  final Function(List<int>) onWriteBytes;     

  const MainNavigationScreen({
    super.key,
    required this.initialMyId,
    required this.incomingDataStream,
    required this.onWriteBytes,
  });

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  late int _myId;
  final List<ChatSession> _chatSessions = [];
  StreamSubscription? _bleSubscription;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;

  final StreamController<void> _messageUpdateController = StreamController<void>.broadcast();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _myId = widget.initialMyId;
    _initBleListener();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bleSubscription?.cancel();
    _messageUpdateController.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    setState(() {
      _lifecycleState = state;
    });
  }

  void _initBleListener() {
    _bleSubscription = widget.incomingDataStream.listen((bytes) {
      if (bytes.length < 18) return; 

      int packetSenderId = bytes[0];
      int packetReceiverId = bytes[1];

      if (packetReceiverId != _myId) return;

      try {
        final parsed = EncryptionService.instance.parseDecryptedPacket(bytes);
        final hexStr = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

        if (parsed["type"] == "MSG") {
          final int incomingMsgId = parsed["messageId"];
          final String text = parsed["text"];

          DevLogger.instance.info('LoRa', 'Получено сообщение от ноды $packetSenderId (MsgID:$incomingMsgId)');

          final newMessage = MessageModel(
            messageId: incomingMsgId,
            text: text,
            senderId: packetSenderId,
            receiverId: packetReceiverId,
            isMe: false,
            rawHex: hexStr,
            timestamp: DateTime.now(),
            isDelivered: true,
          );

          _handleIncomingMessage(newMessage, packetSenderId);

          // Если приложение свернуто — пушим локальное уведомление в шторку
          if (_lifecycleState != AppLifecycleState.resumed) {
            NotificationService.instance.showNotification(
              id: packetSenderId,
              title: 'Нода $packetSenderId',
              body: text,
            );
          }

          // Генерируем технический ACK пакет обратно автору
          final ackPacket = EncryptionService.instance.createAckPacket(
            senderId: _myId, 
            receiverId: packetSenderId, 
            targetMessageId: incomingMsgId
          );
          widget.onWriteBytes(ackPacket);
          DevLogger.instance.info('LoRa', 'Отправлено подтверждение ACK для сообщения MsgID:$incomingMsgId');

        } else if (parsed["type"] == "ACK") {
          final int targetMsgId = parsed["messageId"];
          DevLogger.instance.warn('LoRa', 'Получен ACK-ответ от ноды $packetSenderId для сообщения MsgID:$targetMsgId');
          
          _handleAckReceived(targetMsgId, packetSenderId);
        }

      } catch (e) {
        DevLogger.instance.error('Crypto', 'Сбой обработки криптопакета: $e');
      }
    });
  }

  void _handleIncomingMessage(MessageModel msg, int peerId) {
    setState(() {
      int chatIndex = _chatSessions.indexWhere((session) => session.peerId == peerId);
      if (chatIndex != -1) {
        _chatSessions[chatIndex].messages.insert(0, msg);
      } else {
        _chatSessions.add(ChatSession(peerId: peerId, messages: [msg]));
      }

      _chatSessions.sort((a, b) {
        if (a.messages.isEmpty) return 1;
        if (b.messages.isEmpty) return -1;
        return b.messages.first.timestamp.compareTo(a.messages.first.timestamp);
      });
    });
    _messageUpdateController.add(null);
  }

  void _handleAckReceived(int targetMsgId, int peerId) {
    for (var session in _chatSessions) {
      if (session.peerId == peerId) {
        for (var msg in session.messages) {
          if (msg.messageId == targetMsgId && msg.isMe) {
            setState(() {
              msg.isDelivered = true;
            });
            DevLogger.instance.info('UI', 'Статус сообщения MsgID:$targetMsgId обновлен: Доставлено ✔');
            _messageUpdateController.add(null);
            return;
          }
        }
      }
    }
  }

  void _updateMyId(int newId) => setState(() => _myId = newId);

  void _createNewChatSession(int peerId) {
    if (_chatSessions.any((s) => s.peerId == peerId)) {
      _openChatScreen(peerId);
      return;
    }
    setState(() {
      _chatSessions.add(ChatSession(peerId: peerId, messages: []));
    });
    _openChatScreen(peerId);
  }

  void _openChatScreen(int peerId) {
    final session = _chatSessions.firstWhere((s) => s.peerId == peerId);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ChatRoomScreen(
          session: session,
          myId: _myId,
          updateStream: _messageUpdateController.stream, 
          onSendMessage: (text) async { // МОДИФИЦИРОВАНО: Сделали функцию async для задержек
            try {
              final int newMsgId = DateTime.now().millisecondsSinceEpoch ~/ 1000;

              // Кодируем полный пакет
              final packet = EncryptionService.instance.encryptToBlePacket(
                plainText: text, 
                senderId: _myId, 
                receiverId: peerId, 
                messageId: newMsgId,
              );
              
              // ПОЛНЫЙ ЛОГ ОТПРАВКИ: Форматируем пакет в красивый HEX вид
              final hexPacketStr = packet.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');
              DevLogger.instance.info('LoRa', 'ОТПРАВКА пакета на ESP (полный размер: ${packet.length} B):\n[HEX]: $hexPacketStr');

              // МОДИФИЦИРОВАНО: Логика нарезки пакета на безопасные чанки до 240 байт
              const int maxChunkSize = 240; 
              int offset = 0;

              while (offset < packet.length) {
                int end = offset + maxChunkSize;
                if (end > packet.length) {
                  end = packet.length;
                }
                
                final chunk = packet.sublist(offset, end);
                widget.onWriteBytes(chunk); // Шлем порцию байт в характеристику
                
                offset = end;

                // Даем 70 мс микропаузы, чтобы ESP32 успел переварить буфер BLE-характеристики
                if (offset < packet.length) {
                  await Future.delayed(const Duration(milliseconds: 70));
                }
              }

              setState(() {
                session.messages.insert(0, MessageModel(
                  messageId: newMsgId,
                  text: text,
                  senderId: _myId,
                  receiverId: peerId,
                  isMe: true,
                  rawHex: hexPacketStr,
                  timestamp: DateTime.now(),
                  isDelivered: false,
                ));
              });
            } catch (e) {
              DevLogger.instance.error('UI', 'Ошибка отправки: $e');
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabs = [
      ChatsListTab(
        chatSessions: _chatSessions,
        onChatSelected: _openChatScreen,
        onNewChatCreated: _createNewChatSession,
      ),
      SettingsTab(currentId: _myId, onIdChanged: _updateMyId),
    ];

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: tabs),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble), label: 'Чаты'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Настройки'),
        ],
      ),
    );
  }
}