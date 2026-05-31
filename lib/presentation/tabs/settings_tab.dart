import 'package:flutter/material.dart';
import '../../core/logger/dev_logger.dart';

class SettingsTab extends StatelessWidget {
  final int currentId;
  final Function(int) onIdChanged;

  const SettingsTab({super.key, required this.currentId, required this.onIdChanged});

  @override
  Widget build(BuildContext context) {
    final controller = TextEditingController(text: currentId.toString());

    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Конфигурация устройства', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            ListTile(
              title: const Text('Мой текущий ID адресации'),
              trailing: Chip(label: Text('$currentId', style: const TextStyle(fontWeight: FontWeight.bold))),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Сменить мой ID'),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () {
                    final newId = int.tryParse(controller.text);
                    if (newId != null) {
                      onIdChanged(newId);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('ID изменен на $newId')),
                      );
                    }
                  },
                  child: const Text('ОК'),
                ),
              ],
            ),
            const Divider(height: 40),
            Card(
              color: Colors.grey[900],
              child: ListTile(
                leading: const Icon(Icons.bug_report, color: Colors.orangeAccent),
                title: const Text('Консоль логирования'),
                subtitle: const Text('Просмотр BLE-сессий и крипто-пакетов'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: const Color(0xFF1E1E1E),
                    builder: (context) => Container(
                      height: MediaQuery.of(context).size.height * 0.7,
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Системные Логи (BLE/AES)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                              IconButton(
                                icon: const Icon(Icons.close, color: Colors.white70),
                                onPressed: () => Navigator.pop(context),
                              )
                            ],
                          ),
                          const Divider(),
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: StreamBuilder<List<String>>(
                                stream: DevLogger.instance.logStream,
                                initialData: DevLogger.instance.logHistory, // Чтобы сразу показать уже накопленные логи
                                builder: (context, snapshot) {
                                  final logs = snapshot.data ?? [];
                                  if (logs.isEmpty) {
                                    return const Text(
                                      ' Ожидание логов...\n Подключите ESP32-C3 и отправьте сообщение.',
                                      style: TextStyle(fontFamily: 'monospace', color: Colors.greenAccent, fontSize: 13),
                                    );
                                  }
                                  return ListView.builder(
                                    itemCount: logs.length,
                                    itemBuilder: (context, index) {
                                      Color textColor = Colors.greenAccent;
                                      if (logs[index].contains('[ERROR]')) textColor = Colors.redAccent;
                                      if (logs[index].contains('[WARN]')) textColor = Colors.orangeAccent;
                                      
                                      return Text(
                                        logs[index],
                                        style: TextStyle(fontFamily: 'monospace', color: textColor, fontSize: 12),
                                      );
                                    },
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}