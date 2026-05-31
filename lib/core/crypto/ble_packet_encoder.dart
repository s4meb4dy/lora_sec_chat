import 'dart:typed_data';

class BlePacket {
  final int senderId;
  final int receiverId;
  final Uint8List ivBytes;
  final Uint8List encryptedPayload;

  BlePacket({
    required this.senderId,
    required this.receiverId,
    required this.ivBytes,
    required this.encryptedPayload,
  });

  /// Конвертирует структуру пакета в единый массив байт (Uint8List) для отправки по BLE
  Uint8List toBytes() {
    final builder = BytesBuilder();
    builder.addByte(senderId);   // 1-й байт
    builder.addByte(receiverId); // 2-й байт
    builder.add(ivBytes);        // 16 байт (с 3 по 18)
    builder.add(encryptedPayload); // Все оставшиеся байты
    return builder.toBytes();
  }

  /// Парсит полученный из BLE массив байт обратно в структуру пакета
  factory BlePacket.fromBytes(Uint8List bytes) {
    if (bytes.length < 18) {
      throw Exception('Ошибка разбора пакета: размер меньше 18 байт заголовка');
    }

    final senderId = bytes[0];
    final receiverId = bytes[1];
    final ivBytes = bytes.sublist(2, 18);
    final encryptedPayload = bytes.sublist(18);

    return BlePacket(
      senderId: senderId,
      receiverId: receiverId,
      ivBytes: ivBytes,
      encryptedPayload: encryptedPayload,
    );
  }
}