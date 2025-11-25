import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../values/app_strings.dart';
import '../providers/device_provider.dart';
import '../widgets/port_selection_dialog.dart';
import '../widgets/debug_logger_view.dart';


class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deviceState = ref.watch(deviceProvider);
    final deviceNotifier = ref.read(deviceProvider.notifier);

    final bool is500kHz = deviceState.switchBW;
    final double sliderMin = (!is500kHz && deviceState.softVersion < 0x0105) ? 2.0 : 0.0;
    final double sliderMax = is500kHz ? 5.0 : 10.0;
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
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Устройства не найдены. Подключите кабель.')),
                    );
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
                child: _buildContent(context, deviceState, deviceNotifier, sliderMin, sliderMax, sliderDivisions, sliderLabels, sliderIndex),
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
    
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 16.0), 
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Версия ПО: 0x${deviceState.softVersion.toRadixString(16).padLeft(4, '0')}', style: TextStyle(fontSize: 16)),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Установка параметров', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (kDebugMode) Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Диод'),
                      Switch(
                        value: deviceState.ledState,
                        onChanged: (value) => deviceNotifier.setLed(value),
                      ),
                    ],
                  ),
                  if (kDebugMode) Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Переключение полосы'),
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
                  if (!deviceState.switchBW) Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Тип сигнала:'),
                      RadioGroup<int> (
                        groupValue: deviceState.signalType,
                        onChanged:  (value) => deviceNotifier.setSsType(value ?? 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ListTile(title: Text('Пила вверх'), leading: Radio<int>(value: 0)),
                            ListTile(title: Text('Пила вниз'), leading: Radio<int>(value: 1)),
                            ListTile(title: Text('Треугольник'), leading: Radio<int>(value: 2)),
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
              // Это аналог `onValueChangeFinished`
              deviceNotifier.setSsRate(value.round());
            },
          ),

          const SizedBox(height: 16),
          
          // Кнопка сохранения
          ElevatedButton(
            onPressed: () {
              deviceNotifier.writeToMemory();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Значения регистров сохранены!')),
              );
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }
}