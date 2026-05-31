import 'dart:convert';
import 'dart:typed_data';
import 'package:encrypt/encrypt.dart' as enc;

class EncryptionService {
  // Статический синглтон-экземпляр для доступа из любого файла
  EncryptionService._internal();
  static final EncryptionService instance = EncryptionService._internal();

  late final enc.Encrypter _encrypter;
  bool _isInitialized = false;

  /// Инициализируем один раз при старте приложения в main.dart
  void init(String secretKey) {
    if (_isInitialized) return;
    _encrypter = enc.Encrypter(enc.AES(enc.Key.fromUtf8(secretKey), mode: enc.AESMode.cbc));
    _isInitialized = true;
  }

  // Твой метод шифрования (CBC и динамический IV)
  List<int> _encryptAES(List<int> data) {
    final iv = enc.IV.fromLength(16);
    final encrypted = _encrypter.encryptBytes(data, iv: iv);
    
    final finalBytes = BytesBuilder();
    finalBytes.add(iv.bytes);
    finalBytes.add(encrypted.bytes);
    return finalBytes.takeBytes();
  }

  // Твой метод дешифрования
  List<int> _decryptAES(List<int> data) {
    if (data.length < 16) throw Exception("Пакет слишком короткий для IV");
    
    final ivBytes = Uint8List.fromList(data.sublist(0, 16));
    final iv = enc.IV(ivBytes);
    
    final encryptedBytes = Uint8List.fromList(data.sublist(16));
    final encrypted = enc.Encrypted(encryptedBytes);
    return _encrypter.decryptBytes(encrypted, iv: iv);
  }

  // --- Методы упаковки (остаются чистыми) ---

  List<int> encryptToBlePacket({
    required String plainText,
    required int senderId,
    required int receiverId,
    required int messageId,
  }) {
    final textBytes = utf8.encode(plainText);
    final payload = BytesBuilder()..addByte(0x01); // 0x01 - MSG
    
    final idData = ByteData(4)..setUint32(0, messageId);
    payload.add(idData.buffer.asUint8List());
    payload.add(textBytes); 

    final encryptedPayload = _encryptAES(payload.takeBytes()); 

    return (BytesBuilder()
          ..addByte(senderId)
          ..addByte(receiverId)
          ..add(encryptedPayload))
        .takeBytes();
  }

  List<int> createAckPacket({
    required int senderId,
    required int receiverId,
    required int targetMessageId,
  }) {
    final payload = BytesBuilder()..addByte(0x02); // 0x02 - ACK
    
    final idData = ByteData(4)..setUint32(0, targetMessageId);
    payload.add(idData.buffer.asUint8List());

    final encryptedPayload = _encryptAES(payload.takeBytes());

    return (BytesBuilder()
          ..addByte(senderId)
          ..addByte(receiverId)
          ..add(encryptedPayload))
        .takeBytes();
  }

  Map<String, dynamic> parseDecryptedPacket(List<int> encryptedDataWithIds) {
    final encryptedBytes = encryptedDataWithIds.sublist(2);
    final List<int> decryptedPayload = _decryptAES(encryptedBytes);
    if (decryptedPayload.isEmpty) throw Exception("Пустой payload");

    final type = decryptedPayload[0];
    final idBytes = Uint8List.fromList(decryptedPayload.sublist(1, 5));
    final messageId = ByteData.view(idBytes.buffer).getUint32(0);

    if (type == 0x01) {
      final textBytes = decryptedPayload.sublist(5);
      return {"type": "MSG", "messageId": messageId, "text": utf8.decode(textBytes)};
    } else if (type == 0x02) {
      return {"type": "ACK", "messageId": messageId};
    }
    throw Exception("Неизвестный тип пакета");
  }

  String decryptFromBlePacket(Uint8List encryptedDataWithIds) {
    try {
      final parsed = parseDecryptedPacket(encryptedDataWithIds);
      if (parsed["type"] == "MSG") return parsed["text"];
      return "[Системный пакет]";
    } catch (e) {
      return "[Ошибка дешифрования AES]";
    }
  }
}