import 'package:flutter/material.dart';
import 'package:sosc_tuner/services/service_interface.dart';

/// Показывает диалоговое окно для выбора порта из списка.
Future<void> showPortSelectionDialog({
  required BuildContext context,
  required List<PortInfo> ports, // <-- Принимаем List<PortInfo>
  required ValueChanged<PortInfo> onPortSelected, // <-- Возвращаем PortInfo
}) {
  return showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Выберите порт:'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: ports.length,
            itemBuilder: (context, index) {
              final port = ports[index];
              return ListTile(
                title: Text(port.name),
                subtitle: Text('VID:${port.vendorId} PID:${port.productId}'),
                onTap: () {
                  onPortSelected(port);
                  Navigator.of(context).pop();
                },
              );
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            child: const Text('Отмена'),
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ],
      );
    },
  );
}