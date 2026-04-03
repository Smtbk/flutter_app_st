import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:crypto/crypto.dart';
import '../values/app_strings.dart';
import '../providers/device_provider.dart';
import '../widgets/port_selection_dialog.dart';
import '../widgets/debug_logger_view.dart';
import '../utils/ui_utils.dart';
import '../services/debug_logger.dart';


class BindPhraseNotifier extends Notifier<String> {
  @override
  String build() => ''; // Начальное состояние — пустая строка

  // Метод для обновления текста из UI
  void updatePhrase(String text) {
    state = text;
  }
}

final bindPhraseProvider = NotifierProvider<BindPhraseNotifier, String>(BindPhraseNotifier.new);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deviceState = ref.watch(deviceProvider);
    final deviceNotifier = ref.read(deviceProvider.notifier);

    final bool is500kHz = deviceState.switchBW;
    double sliderMin = 0.0;
    if (is500kHz) { if (!deviceState.newBoard) sliderMin = 1.0; }
    else { if (deviceState.softVersion < 0x0105) sliderMin = 2.0; }
    final double sliderMax = is500kHz ? 6.0 : 10.0;
    final int sliderDivisions = (sliderMax - sliderMin).toInt();
    final List<String> sliderLabels = is500kHz ? AppStrings.sfLabels500 : AppStrings.sfLabels812;
    final int sliderIndex = deviceState.sliderPosition.round().clamp(0, sliderLabels.length - 1);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('SOSC Tuner'),
        actions: [
          Icon(
            deviceState.isConnected ? Icons.usb : Icons.usb_off,
            color: deviceState.isConnected ? Colors.green : Theme.of(context).colorScheme.onSurface,
          ),
          MenuAnchor(
            childFocusNode: FocusNode(debugLabel: 'Menu Button'),
            menuChildren: <Widget>[
              MenuItemButton(
                onPressed: () async {
                  if (deviceState.isConnected) {
                    await deviceNotifier.disconnect();
                    return;
                  }
                  if (kIsWeb && deviceState.availablePorts.isEmpty) {
                      await deviceNotifier.connect(null); 
                      return;
                  }
                  if (deviceState.availablePorts.isEmpty) {
                    context.showAppMessage('Устройства не найдены. Подключите кабель.');
                    return;
                  }
                  showPortSelectionDialog(
                    context: context,
                    ports: deviceState.availablePorts,
                    onPortSelected: (port) {
                      deviceNotifier.connect(port);
                    },
                  );
                },
                trailingIcon: Icon(
                    deviceState.isConnected ? Icons.usb_off : Icons.usb,
                    color: deviceState.isConnected ? Theme.of(context).colorScheme.onSurface : Colors.green,
                ),
                child: Text(
                    deviceState.isConnected ? 'Отключить' : deviceState.connectedPort?.name ?? 'Выбрать порт',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                ),
              ),
              if (deviceState.isDevicePowerOn) MenuItemButton(
                onPressed: () {
                  deviceNotifier.resetState();
                  context.showAppMessage('Значения регистров сохранены!');
                },
                child: const Text('Сброс состояния'),
              ),
              if (kDebugMode && !deviceState.isConnected) MenuItemButton(
                onPressed: () {
                  deviceNotifier.emulateConnection();
                }, 
                child: const Text('Включить эмуляцию'),
              ),
            ],
            child: Icon(Icons.more_vert, color: Theme.of(context).colorScheme.onSurface),
            builder: (_, MenuController controller, Widget? child) {
              return IconButton(
                focusNode: FocusNode(debugLabel: 'Menu Button'),
                onPressed: () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    controller.open();
                  }
                },
                icon: const Icon(Icons.more_vert),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3, // Основной контент занимает 3/4 экрана
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: _buildContent(context, ref, deviceState, deviceNotifier, sliderMin, sliderMax, sliderDivisions, sliderLabels, sliderIndex),
              ),
            ),
          ),
          if (kDebugMode) ...[
            const Divider(height: 1),
            // Expanded, чтобы логгер занял оставшееся место
            const Expanded(
              flex: 1, // Логгер занимает 1/4 экрана
              child: DebugLoggerView(),
            ),
          ]
        ]
      ),
    );
  }

  // Вспомогательный метод для построения основного контента, чтобы не загромождать build.
  Widget _buildContent(
      BuildContext context,
      WidgetRef ref,
      DeviceState deviceState,
      DeviceNotifier deviceNotifier,
      double sliderMin,
      double sliderMax,
      int sliderDivisions,
      List<String> sliderLabels,
      int sliderIndex,
    ) {
    if (!deviceState.isConnected) {
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.link_off, size: 150, color: Colors.grey),
          SizedBox(height: 16),
          Text('Устройство не подключено', style: TextStyle(fontSize: 18)),
        ],
      );
    }

    if (deviceState.isLoading || !deviceState.isInitialized) {
      return const CircularProgressIndicator();
    }

    if (!deviceState.isDevicePowerOn) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Card(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Подключите питание устройства',
                style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const CircularProgressIndicator(),
        ],
      );
    }

    final bindPhrase = ref.watch(bindPhraseProvider);

    List<int>? bindBytes;
    bool invertIQ = false;

    if (bindPhrase.isNotEmpty) {
      String fullText = '-DMY_BINDING_PHRASE="$bindPhrase"';
      bindBytes = md5.convert(utf8.encode(fullText)).bytes.take(6).toList();
      invertIQ = (bindBytes[5] & 0x01) == 1;
    }
    
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16.0), 
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Версия ПО: 0x${deviceState.softVersion.toRadixString(16).padLeft(4, '0')}', style: TextStyle(fontSize: 16)),
          const SizedBox(height: 16),
          if (kDebugMode) Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Установка параметров', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Диод'),
                      Switch(
                        value: deviceState.ledState,
                        onChanged: (value) => deviceNotifier.setLed(value),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (deviceState.switchBW) const Text('Текущая полоса (500 кГц)'),
                      if (!deviceState.switchBW) const Text('Текущая полоса (812 кГц)'),
                      Switch(
                        value: deviceState.switchBW,
                        onChanged: (value) => deviceNotifier.setRange(value),
                      ),
                    ],
                  ),
                  if (deviceState.softVersion >= 0x0105) Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Ключ'),
                      Switch(
                        value: deviceState.keyValue,
                        onChanged: (value) => deviceNotifier.setKey(value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Тип сигнала:'),
                      RadioGroup<int> (
                        groupValue: deviceState.signalType,
                        onChanged:  (value) => deviceNotifier.setSsType(value ?? 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            RadioListTile<int>(title: Text('Пила вверх'), value: 0),
                            RadioListTile<int>(title: Text('Пила вниз'), value: 1),
                            RadioListTile<int>(title: Text('Треугольник'), value: 2),
                          ],
                        ),
                      ),
                    ],
                  )
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Лейбл для слайдера
          SizedBox(
            height: 96,
            child: Center(
              child: Text(
                sliderLabels[sliderIndex],
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),

          // Слайдер
          Slider(
            year2023: false,
            value: deviceState.sliderPosition.clamp(sliderMin, sliderMax),
            min: sliderMin,
            max: sliderMax,
            divisions: sliderDivisions > 0 ? sliderDivisions : null, // divisions must be > 0
            label: sliderLabels[sliderIndex],
            onChanged: (value) {
              deviceNotifier.updateSliderPosition(value);
            },
            onChangeEnd: (value) {
              deviceNotifier.setSsRate(value.round());
            },
          ),

          const SizedBox(height: 16),

          TextField(
            decoration: const InputDecoration(
              border: OutlineInputBorder(), 
              labelText: 'Бинд-фраза',    
              hintText: 'Введите бинд-фразу',
              prefixIcon: Icon(Icons.key), 
            ),
            onChanged: (text) {
              ref.read(bindPhraseProvider.notifier).updatePhrase(text);
              
              String fullText = '-DMY_BINDING_PHRASE="$text"';
              var tempBytes = md5.convert(utf8.encode(fullText)).bytes.take(6).toList();
              DebugLogger.instance.log('HomeScreen', 'Бинд-фраза: $tempBytes');
              DebugLogger.instance.log('HomeScreen', 'Пила (инверсия): ${(tempBytes[5] & 0x01) == 1}');
            },
          ),

          const SizedBox(height: 16),

          Text('Бинд-фраза: ${bindBytes ?? 'не задано'}'),
          if (invertIQ) const Text('Пила вниз') else const Text('Пила вверх'),

          const SizedBox(height: 16),
          
          // Кнопка сохранения
          ElevatedButton(
            onPressed: () {
              deviceNotifier.writeToMemory();
              context.showAppMessage('Значения регистров сохранены!');
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }
}