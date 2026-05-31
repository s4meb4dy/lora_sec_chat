import 'dart:async';
import 'dart:developer' as developer;

class DevLogger {
  // Синглтон для глобального доступа из любой точки приложения
  DevLogger._internal();
  static final DevLogger instance = DevLogger._internal();

  // Внутреннее хранилище для истории логов (отображается при открытии окна)
  final List<String> _logHistory = [];
  
  // Асинхронный широковещательный поток для обновления UI в реальном времени
  final StreamController<List<String>> _logStreamController = StreamController<List<String>>.broadcast();

  // Геттеры для безопасного чтения данных из интерфейса
  List<String> get logHistory => List.unmodifiable(_logHistory);
  Stream<List<String>> get logStream => _logStreamController.stream;

  /// Логирование обычной системной информации (BLE, инициализация)
  void info(String tag, [dynamic message]) {
    final logLine = "[INFO] $tag: ${message ?? ''}";
    
    // Дублируем в системную консоль IDE
    developer.log(logLine, name: 'APP_LOG');
    
    // Отправляем в графический интерфейс
    _addLog(logLine);
  }

  /// Логирование предупреждений (потеря связи, неверный ID)
  void warn(String tag, [dynamic message]) {
    final logLine = "[WARN] $tag: ${message ?? ''}";
    
    developer.log(logLine, name: 'APP_LOG');
    _addLog(logLine);
  }

  /// Логирование критических ошибок и сбоев компиляции/дешифрования
  void error(String tag, [dynamic message]) {
    final logLine = "[ERROR] $tag: ${message ?? ''}";
    
    developer.log(logLine, name: 'APP_LOG', error: message);
    _addLog(logLine);
  }

  /// Внутренний метод упаковки и отправки строки лога в UI
  void _addLog(String line) {
    // Получаем текущее время в удобном формате ЧЧ:ММ:СС
    final now = DateTime.now();
    final timeStr = "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
    
    // Формируем финальную строку и пушим её наверх списка
    final formattedLine = "[$timeStr] $line";
    _logHistory.insert(0, formattedLine); 
    
    // Ограничиваем буфер до 150 строк, чтобы приложение не кушало лишнюю память
    if (_logHistory.length > 150) {
      _logHistory.removeLast();
    }
    
    // Уведомляем StreamBuilder в шторке настроек о том, что лог-лист обновился
    if (!_logStreamController.isClosed) {
      _logStreamController.add(_logHistory);
    }
  }

  /// Очистка консоли (если понадобится сбросить историю)
  void clearLogs() {
    _logHistory.clear();
    if (!_logStreamController.isClosed) {
      _logStreamController.add(_logHistory);
    }
  }
}