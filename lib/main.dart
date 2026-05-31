import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'core/logger/dev_logger.dart';
import 'presentation/screens/main_navigatation.dart';
import 'ble_service.dart';
import 'encryption_service.dart';
import 'notification_service.dart';

void main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    
    EncryptionService.instance.init("12345678901234567890123456789012");

    // Инициализируем локальные уведомления для бэкграунда
    await NotificationService.instance.init();

    FlutterError.onError = (FlutterErrorDetails details) {
      DevLogger.instance.error('Flutter Framework Error', details.exceptionAsString());
    };
    
    runApp(const LoraSecureApp()); 
  }, (error, stack) {
    DevLogger.instance.error('Uncaught Asynchronous Error', error.toString());
  });
}

class LoraSecureApp extends StatefulWidget {
  const LoraSecureApp({super.key});

  @override
  State<LoraSecureApp> createState() => _LoraSecureAppState();
}

class _LoraSecureAppState extends State<LoraSecureApp> {
  int? _mySelectedId; 

  @override
  Widget build(BuildContext context) {
    final myBleService = BleService.instance;

    return MaterialApp(
      title: 'LoRa Secure Chat',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        primaryColor: Colors.teal,
        colorScheme: const ColorScheme.dark(
          primary: Colors.teal,
          secondary: Colors.tealAccent,
        ),
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
      home: _mySelectedId == null 
          ? _IdSetupScreen(onIdConfigured: (id) {
              setState(() {
                _mySelectedId = id;
              });
              myBleService.startScanning();
            })
          : MainNavigationScreen(
              initialMyId: _mySelectedId!, 
              incomingDataStream: myBleService.incomingDataStream, 
              onWriteBytes: (bytes) {
                myBleService.writeData(Uint8List.fromList(bytes));
              }, 
            ),
    );
  }
}

class _IdSetupScreen extends StatelessWidget {
  final Function(int) onIdConfigured;
  
  const _IdSetupScreen({required this.onIdConfigured});

  @override
  Widget build(BuildContext context) {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Card(
            elevation: 8,
            color: const Color(0xFF1E1E1E),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.radio, size: 64, color: Colors.tealAccent),
                    const SizedBox(height: 16),
                    const Text(
                      'Инициализация Ноды',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Введите ваш уникальный физический ID для адресации в LoRa-сети',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      autofocus: true,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 20, letterSpacing: 2, fontWeight: FontWeight.bold, color: Colors.tealAccent),
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'Ваш Локальный ID',
                        hintText: 'например: 5',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'ID не может быть пустым';
                        final parsed = int.tryParse(value);
                        if (parsed == null || parsed <= 0 || parsed > 255) return 'Введите число от 1 до 255';
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          if (formKey.currentState!.validate()) {
                            final id = int.parse(controller.text.trim());
                            onIdConfigured(id);
                          }
                        },
                        child: const Text('ВОЙТИ В ЭФИР', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    )
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}