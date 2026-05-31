import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import 'core/logger/dev_logger.dart';

class BleService {
  // Синглтон для удобного доступа со всех экранов
  BleService._internal();
  static final BleService instance = BleService._internal();

  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;
  StreamSubscription<List<int>>? _onDataReceivedSubscription;
  
  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _writeCharacteristic;
  BluetoothCharacteristic? _readCharacteristic;

  // UUID из твоей прошивки ESP32
  static const String _serviceUuid = "4fafc201-1fb5-459e-8fcc-c5c9c331914b";
  static const String _characteristicUuidRx = "beb5483e-36e1-4688-b7f5-ea07361b26a8"; // Куда мобилка пишет
  static const String _characteristicUuidTx = "d442e092-6346-440b-b8c2-cf447f26d36e"; // Откуда мобилка слушает

  // Стрим входящих байт для связи с UI чата
  final StreamController<Uint8List> _incomingDataController = StreamController<Uint8List>.broadcast();
  Stream<Uint8List> get incomingDataStream => _incomingDataController.stream;

  bool _isConnecting = false;
  bool get isScanning => FlutterBluePlus.isScanningNow;
  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  /// Старт сканирования устройств (ESP32-C3) с автоматическим запросом разрешений
  Future<void> startScanning() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      DevLogger.instance.warn('BLE: Сканирование доступно только на Android/iOS.');
      return;
    }

    try {
      _isConnecting = false;
      DevLogger.instance.info('BLE: Запрос разрешений у системы...');
      
      Map<Permission, PermissionStatus> statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();

      if (statuses[Permission.location]?.isDenied ?? true) {
        DevLogger.instance.error('BLE: Доступ к геолокации отклонен.');
        return;
      }
      if (statuses[Permission.bluetoothScan]?.isDenied ?? true) {
        DevLogger.instance.error('BLE: Доступ к сканированию отклонен.');
        return;
      }

      if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
        DevLogger.instance.error('BLE: Bluetooth на телефоне выключен!');
        return;
      }

      DevLogger.instance.info('BLE: Запуск сканирования радиоэфира...');

      StreamSubscription? scanSub;
      scanSub = FlutterBluePlus.scanResults.listen((results) async {
        if (_isConnecting) return;

        for (ScanResult r in results) {
          if (r.device.platformName.contains("ESP32") || r.advertisementData.serviceUuids.contains(Guid(_serviceUuid))) {
            _isConnecting = true;
            DevLogger.instance.info('BLE: Найдена целевая нода: ${r.device.platformName}. Останавливаем сканирование...');
            
            await FlutterBluePlus.stopScan();
            scanSub?.cancel();
            
            await connectToDevice(r.device);
            break;
          }
        }
      }, onError: (e) => DevLogger.instance.error('BLE: Ошибка при сканировании', e));

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 15));

    } catch (e) {
      _isConnecting = false;
      DevLogger.instance.error('BLE: Критический сбой при старте сканирования', e);
    }
  }

  /// Подключение к найденной ESP32 и поиск нужной крипто-характеристики
  Future<void> connectToDevice(BluetoothDevice device) async {
    try {
      DevLogger.instance.info('BLE: Связь с ${device.platformName}...');
      
      await device.connect(
        autoConnect: false,
        timeout: const Duration(seconds: 15),
        license: License.free, // Фикс обязательного параметра новых версий плагина
      );

      _connectedDevice = device;
      DevLogger.instance.info('BLE: Успешно подключено! Поиск сервис-характеристик...');

      List<BluetoothService> services = await device.discoverServices();
      for (BluetoothService s in services) {
        if (s.uuid.toString() == _serviceUuid) {
          for (BluetoothCharacteristic c in s.characteristics) {
            String uuidStr = c.uuid.toString().toLowerCase();
            
            if (uuidStr == _characteristicUuidRx.toLowerCase()) {
              _writeCharacteristic = c;
            } else if (uuidStr == _characteristicUuidTx.toLowerCase()) {
              _readCharacteristic = c;
            }
          }
        }
      }

      if (_writeCharacteristic != null && _readCharacteristic != null) {
        DevLogger.instance.info('BLE: Найдена RX и TX. Включаем прослушку эфира...');
        
        // Включаем уведомления (Notify) на TX характеристике платы
        await _readCharacteristic!.setNotifyValue(true);
        
        _onDataReceivedSubscription?.cancel();
        _onDataReceivedSubscription = _readCharacteristic!.lastValueStream.listen((value) {
          if (value.isNotEmpty) {
            Uint8List incomingBytes = Uint8List.fromList(value);
            DevLogger.instance.info('BLE: Получены новые байты от ESP32 (${incomingBytes.length} байт)');
            // Кидаем байты в стрим, чтобы чат их поймал
            _incomingDataController.add(incomingBytes);
          }
        });

        DevLogger.instance.info('BLE: Крипто-мост полностью настроен (Прием/Передача)!');
        _monitorConnection(device);
      } else {
        DevLogger.instance.error('BLE: Не удалось найти полный комплект характеристик (RX/TX).');
      }

    } catch (e) {
      DevLogger.instance.error('BLE: Не удалось установить соединение', e);
    }
  }

  /// Отправка зашифрованного пакета байт на ESP32
  Future<void> writeData(Uint8List data) async {
    if (_writeCharacteristic == null) {
      DevLogger.instance.error('BLE: Отмена отправки. Нет сопряжения с крипто-мостом.');
      return;
    }

    try {
      DevLogger.instance.info('BLE: Пишем в характеристику ${data.length} байт...');
      await _writeCharacteristic!.write(data, withoutResponse: false);
      DevLogger.instance.info('BLE: Пакет доставлен на ESP32-C3!');
    } catch (e) {
      DevLogger.instance.error('BLE: Ошибка записи данных', e);
    }
  }

  /// Отслеживание статуса соединения
  void _monitorConnection(BluetoothDevice device) {
    _connectionSubscription?.cancel();
    _connectionSubscription = device.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected) {
        DevLogger.instance.warn('BLE: Соединение с ESP32 потеряно.');
        _writeCharacteristic = null;
        _readCharacteristic = null;
        _connectedDevice = null;
        _onDataReceivedSubscription?.cancel();
      }
    });
  }

  /// Принудительное закрытие сессии
  Future<void> disconnect() async {
    _connectionSubscription?.cancel();
    _onDataReceivedSubscription?.cancel();
    if (_connectedDevice != null) {
      await _connectedDevice!.disconnect();
    }
    _writeCharacteristic = null;
    _readCharacteristic = null;
    _connectedDevice = null;
    DevLogger.instance.info('BLE: Устройство отключено.');
  }
}