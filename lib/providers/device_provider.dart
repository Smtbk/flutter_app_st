import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/command_builder.dart';
import '../services/debug_logger.dart';
import '../services/service_interface.dart';


@immutable
class DeviceState {
  final bool isLoading;
  final String? error;
  final List<PortInfo> availablePorts;
  final PortInfo? connectedPort;
  final bool isDevicePowerOn;
  final bool ledState;
  final bool switchBW;
  final double sliderPosition;
  final int softVersion;

  const DeviceState({
    this.isLoading = false,
    this.error,
    this.availablePorts = const [],
    this.connectedPort,
    this.isDevicePowerOn = false,
    this.ledState = false,
    this.switchBW = false,
    this.sliderPosition = 2.0,
    this.softVersion = 0,
  });

  bool get isConnected => connectedPort != null;

  DeviceState copyWith({
    bool? isLoading,
    ValueGetter<String?>? error,
    List<PortInfo>? availablePorts,
    ValueGetter<PortInfo?>? connectedPort,
    bool? isDevicePowerOn,
    bool? ledState,
    bool? switchBW,
    double? sliderPosition,
    int? softVersion,
  }) {
    return DeviceState(
      isLoading: isLoading ?? this.isLoading,
      error: error != null ? error() : this.error,
      availablePorts: availablePorts ?? this.availablePorts,
      connectedPort: connectedPort != null ? connectedPort() : this.connectedPort,
      isDevicePowerOn: isDevicePowerOn ?? this.isDevicePowerOn,
      ledState: ledState ?? this.ledState,
      switchBW: switchBW ?? this.switchBW,
      sliderPosition: sliderPosition ?? this.sliderPosition,
      softVersion: softVersion ?? this.softVersion,
    );
  }
}

class DeviceNotifier extends Notifier<DeviceState> {

  late SerialServiceInterface _serialService;
  StreamSubscription? _dataSubscription;
  Timer? _periodicCheckTimer;

  @override
  DeviceState build() {
    _serialService = ref.watch(serialServiceProvider);
    _dataSubscription = _serialService.dataStream.listen(_onDataReceived);
    _startPeriodicChecks();
    ref.onDispose(() {
      _dataSubscription?.cancel();
      _periodicCheckTimer?.cancel();
    });
    return const DeviceState();
  }

  Future<void> connect(PortInfo? port) async { // <-- Принимаем PortInfo
    state = state.copyWith(isLoading: true, error: () => null);

    final connectedPortInfo = await _serialService.connect(port);
    
    if (connectedPortInfo != null) {
      // Успех! Обновляем состояние с полученным PortInfo
      state = state.copyWith(isLoading: false, connectedPort: () => connectedPortInfo);
      _checkDeviceStatus(); // Запускаем основную логику!
    } else {
      // Ошибка
      state = state.copyWith(isLoading: false, error: () => "Не удалось подключиться");
    }
  }

  void _onDataReceived(Uint8List data) {
    DebugLogger.instance.log('DeviceNotifier', 'Received: ${data.toHexString()}');
    if (data.isNotEmpty && data[0] == 0xF0) {
      if (!state.isDevicePowerOn) {
        DebugLogger.instance.log('DeviceNotifier', 'Device powered ON. Starting initialization.');
        state = state.copyWith(isDevicePowerOn: true);
        _performInitialization();
      }
      return;
    }
    final response = CommandBuilder.parseResponse(data);
    if (response == null) return;

    DebugLogger.instance.log('DeviceNotifier', 'Parsed response: $response');
    final (regName, value) = response;
    switch (regName) {
      case "USER_LED":
        state = state.copyWith(ledState: value == 1);
        break;
      case "SS_RATE":
        state = state.copyWith(sliderPosition: value.toDouble());
        break;
      case "RANGE":
        state = state.copyWith(switchBW: value == 1);
        break;
      case "SOFT_VERSION":
        state = state.copyWith(softVersion: value);
        break;
    }
  }

  void _startPeriodicChecks() {
    _periodicCheckTimer?.cancel();
    _periodicCheckTimer = Timer.periodic(const Duration(seconds: 3), (_) async { // <-- Делаем асинхронным

      final currentPorts = await _serialService.getAvailablePorts();

      if (!listEquals(currentPorts.map((p) => p.address).toList(), state.availablePorts.map((p) => p.address).toList())) {
        state = state.copyWith(availablePorts: currentPorts);
      }

      if (state.isConnected && !currentPorts.any((p) => p.address == state.connectedPort!.address)) {
        DebugLogger.instance.log('DeviceNotifier', 'Connected port ${state.connectedPort!.name} disconnected.');
        disconnect();
        return;
      }
      
      if (state.isConnected) {
        _checkDeviceStatus();
      }
    });
  }

  void _checkDeviceStatus() {
    DebugLogger.instance.log('DeviceNotifier', 'Requesting status (RANGE)...');
    final command = CommandBuilder.buildCommand("RANGE");
    if (command != null) {
      _serialService.write(command);
    }
  }

  Future<void> _performInitialization() async {
    await _sendCommandAndWait(CommandBuilder.buildCommand("SS_RATE"));
    await Future.delayed(const Duration(milliseconds: 100));
    await _sendCommandAndWait(CommandBuilder.buildCommand("USER_LED"));
    await Future.delayed(const Duration(milliseconds: 100));
    await _sendCommandAndWait(CommandBuilder.buildCommand("SOFT_VERSION"));
  }

  Future<void> _sendCommandAndWait(Uint8List? command) async {
    if (command == null) return;
    DebugLogger.instance.log('DeviceNotifier', 'Sent: ${command.toHexString()}');
    await _serialService.write(command);
  }

  Future<void> disconnect() async {
    await _serialService.disconnect();
    state = state.copyWith(
      isLoading: false,
      isDevicePowerOn: false,
      connectedPort: () => null,
    );
  }

  void setLed(bool value) {
    final command = CommandBuilder.buildCommand("USER_LED", value: value ? 1 : 0, write: true);
    _sendCommandAndWait(command);
  }

  void setRange(bool value) {
    final command = CommandBuilder.buildCommand("RANGE", value: value ? 1 : 0, write: true);
    _sendCommandAndWait(command);
  }

  void setSsRate(int value) {
    final command = CommandBuilder.buildCommand("SS_RATE", value: value, write: true);
    _sendCommandAndWait(command);
  }
  
  void updateSliderPosition(double newPosition) {
    state = state.copyWith(sliderPosition: newPosition);
  }

  void writeToMemory() {
    final command = CommandBuilder.buildCommand("START_CFG", value: 1, write: true);
    _sendCommandAndWait(command);
  }

  /// Метод, вызываемый из UI для запроса устройства в вебе.
  Future<void> requestWebAppDevice() async {
    // Получаем наш сервис через ref.read, так как нам не нужно на него подписываться.
    final service = ref.read(serialServiceProvider);

    try {
      // Вызываем метод из интерфейса.
      final newDeviceHandle = await service.requestNewDevice();
      if (newDeviceHandle != null) {
        // Если пользователь выбрал устройство, подключаемся к нему.
        await service.connectToNewDevice(newDeviceHandle);
      }
    } catch(e) {
      DebugLogger.instance.log('DeviceNotifier', 'requestWebAppDevice failed: $e');
      // Здесь можно обновить state с сообщением об ошибке, если нужно.
    }
  }
}

final serialServiceProvider = Provider<SerialServiceInterface>((ref) {
  final service = getSerialService();
  ref.onDispose(() => service.dispose());
  return service;
});

final deviceProvider = NotifierProvider<DeviceNotifier, DeviceState>(DeviceNotifier.new);