import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/command_builder.dart';
import '../services/debug_logger.dart';
import '../services/service_interface.dart';
import '../services/emulated_service.dart';


@immutable
class DeviceState {
  final bool isLoading;
  final String? error;
  final List<PortInfo> availablePorts;
  final PortInfo? connectedPort;
  final bool isDevicePowerOn;
  final bool ledState;
  final bool switchBW;
  final bool newBoard;
  final double sliderPosition;
  final bool isInitialized;
  final int softVersion;
  final bool keyValue;
  final int signalType;

  const DeviceState({
    this.isLoading = false,
    this.error,
    this.availablePorts = const [],
    this.connectedPort,
    this.isDevicePowerOn = false,
    this.ledState = false,
    this.switchBW = false,
    this.newBoard = false,
    this.sliderPosition = 2.0,
    this.isInitialized = false,
    this.softVersion = 0,
    this.keyValue = false,
    this.signalType = 2,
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
    bool? newBoard,
    bool? keyValue,
    double? sliderPosition,
    bool? isInitialized,
    int? softVersion,
    int? signalType,
  }) {
    return DeviceState(
      isLoading: isLoading ?? this.isLoading,
      error: error != null ? error() : this.error,
      availablePorts: availablePorts ?? this.availablePorts,
      connectedPort: connectedPort != null ? connectedPort() : this.connectedPort,
      isDevicePowerOn: isDevicePowerOn ?? this.isDevicePowerOn,
      ledState: ledState ?? this.ledState,
      switchBW: switchBW ?? this.switchBW,
      newBoard: newBoard ?? this.newBoard,
      keyValue: keyValue ?? this.keyValue,
      sliderPosition: sliderPosition ?? this.sliderPosition,
      isInitialized: isInitialized ?? this.isInitialized,
      softVersion: softVersion ?? this.softVersion,
      signalType: signalType ?? this.signalType,
    );
  }
}

class DeviceNotifier extends Notifier<DeviceState> {

  late SerialServiceInterface _serialService;
  StreamSubscription? _dataSubscription;
  Timer? _periodicCheckTimer;
  DateTime? _lastResponseTime;

  final List<int> _receiveBuffer = [];

  @override
  DeviceState build() {
    _serialService = ref.watch(serialServiceProvider);
    _dataSubscription = _serialService.dataStream.listen(
      _onDataChunkReceived,
      onError: (error) { // Обработчик ошибок
        DebugLogger.instance.log('DeviceNotifier', 'Stream error: $error. Disconnecting.');
        disconnect();
      },
      onDone: () { // Обработчик завершения потока
        DebugLogger.instance.log('DeviceNotifier', 'Stream closed. Disconnecting.');
        // Вызываем disconnect только если мы все еще считаем себя подключенными
        if (state.isConnected) {
          disconnect();
        }
      },
    );
    _startPeriodicChecks();
    ref.onDispose(() {
      _dataSubscription?.cancel();
      _periodicCheckTimer?.cancel();
    });
    return const DeviceState();
  }

  Future<void> connect(PortInfo? port) async {
    state = state.copyWith(isLoading: true, error: () => null);
    final connectedPortInfo = await _serialService.connect(port);
    
    if (connectedPortInfo != null) {
      state = state.copyWith(isLoading: false, connectedPort: () => connectedPortInfo);
      _checkDeviceStatus();
    } else {
      state = state.copyWith(isLoading: false, error: () => "Не удалось подключиться");
    }
  }

  void _onDataChunkReceived(Uint8List data) {
    DebugLogger.instance.log('DeviceNotifier', 'Received chunk: ${data.toHexString()}');
    _receiveBuffer.addAll(data);
    _processBuffer();
  }

  void _handlePowerOff() {
    DebugLogger.instance.log('DeviceNotifier', 'Timeout power-off.');
    state = state.copyWith(
      isDevicePowerOn: false,
      isInitialized: false,
    );
  }

  void _processBuffer() {
    while (true) {
      if (_receiveBuffer.isEmpty) {
        break;
      }

      final startIndex = _receiveBuffer.indexOf(0xF0);
      if (startIndex == -1) break;
      if (startIndex > 0) {
        _receiveBuffer.removeRange(0, startIndex);
      }
      if (_receiveBuffer.length >= 4) {
        final packet = Uint8List.fromList(_receiveBuffer.sublist(0, 4));
        _receiveBuffer.removeRange(0, 4);
        
        final response = CommandBuilder.parseResponse(packet);
        
        if (response != null) {
          _lastResponseTime = DateTime.now();
          if (!state.isDevicePowerOn) {
            DebugLogger.instance.log('DeviceNotifier', 'Device power detected. Starting initialization.');
            state = state.copyWith(isDevicePowerOn: true);
            _performInitialization();
            continue; 
          }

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
            case "USER_CODE_ID":
              state = state.copyWith(newBoard: value == 1);
              break;
            case "SOFT_VERSION":
              state = state.copyWith(softVersion: value);
              break;
            case "KEY":
              state = state.copyWith(keyValue: value == 3);
              break;
            case "SS_TYPE":
              state = state.copyWith(signalType: value);
              break;
          }
        } else {
          DebugLogger.instance.log('DeviceNotifier', 'Parser rejected packet: ${packet.toHexString()}');
        }
        continue;
      }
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
        if (state.isDevicePowerOn) {
          if (_lastResponseTime != null && 
              DateTime.now().difference(_lastResponseTime!).inSeconds >= 4) {
            DebugLogger.instance.log('DeviceNotifier', 'No response for > 4s. Assuming power OFF.');
            _handlePowerOff();
          }
        }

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
    state = state.copyWith(isInitialized: false);

    await _sendCommandAndWait(CommandBuilder.buildCommand("RANGE"));
    await Future.delayed(const Duration(milliseconds: 100));

    await _sendCommandAndWait(CommandBuilder.buildCommand("USER_CODE_ID"));
    await Future.delayed(const Duration(milliseconds: 100));

    await _sendCommandAndWait(CommandBuilder.buildCommand("SS_RATE"));
    await Future.delayed(const Duration(milliseconds: 100));

    await _sendCommandAndWait(CommandBuilder.buildCommand("SS_TYPE"));
    await Future.delayed(const Duration(milliseconds: 100));

    await _sendCommandAndWait(CommandBuilder.buildCommand("USER_LED"));
    await Future.delayed(const Duration(milliseconds: 100));

    await _sendCommandAndWait(CommandBuilder.buildCommand("SOFT_VERSION"));
    await Future.delayed(const Duration(milliseconds: 100));

    await _sendCommandAndWait(CommandBuilder.buildCommand("KEY"));
    await Future.delayed(const Duration(milliseconds: 100));

    state = state.copyWith(isInitialized: true);
    DebugLogger.instance.log('DeviceNotifier', 'Initialization sequence complete.');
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
      isInitialized: false,
      connectedPort: () => null,
      availablePorts: List.empty(),
    );
    _serialService = ref.watch(serialServiceProvider);
  }

  void setLed(bool value) {
    state = state.copyWith(ledState: value);
    final command = CommandBuilder.buildCommand("USER_LED", value: value ? 1 : 0, write: true);
    _sendCommandAndWait(command);
  }

  void setRange(bool value) {
    state = state.copyWith(switchBW: value);
    final command = CommandBuilder.buildCommand("RANGE", value: value ? 1 : 0, write: true);
    _sendCommandAndWait(command);
  }

  void setSsRate(int value) {
    final command = CommandBuilder.buildCommand("SS_RATE", value: value, write: true);
    _sendCommandAndWait(command);
  }

  void setSsType(int value) {
    state = state.copyWith(signalType: value);
    final command = CommandBuilder.buildCommand("SS_TYPE", value: value, write: true);
    _sendCommandAndWait(command);
  }
  
  void updateSliderPosition(double newPosition) {
    state = state.copyWith(sliderPosition: newPosition);
  }

  void resetState() {
    setSsRate(2);
    updateSliderPosition(2.0);
    setSsType(2);
    writeToMemory();
  }

  void writeToMemory() {
    final command = CommandBuilder.buildCommand("START_CFG", value: 1, write: true);
    _sendCommandAndWait(command);
  }

  void setKey(bool value) {
    state = state.copyWith(keyValue: value);
    final command = CommandBuilder.buildCommand("KEY", value: value ? 3 : 2, write: true);
    _sendCommandAndWait(command);
  }

  Future<void> requestWebAppDevice() async {
    final service = ref.read(serialServiceProvider);

    try {
      final newDeviceHandle = await service.requestNewDevice();
      if (newDeviceHandle != null) {
        await service.connectToNewDevice(newDeviceHandle);
      }
    } catch(e) {
      DebugLogger.instance.log('DeviceNotifier', 'requestWebAppDevice failed: $e');
    }
  }

  void emulateConnection() {
    state = state.copyWith(
      connectedPort: () => PortInfo(name: 'Эмуляция', address: 'emulated'),
      isDevicePowerOn: true,
      isInitialized: true,
      softVersion: 0x0105,
      newBoard: false,
    );
    _serialService = EmulatedSerialService();
  }
}

final serialServiceProvider = Provider<SerialServiceInterface>((ref) {
  final service = getSerialService();
  ref.onDispose(() => service.dispose());
  return service;
});

final deviceProvider = NotifierProvider<DeviceNotifier, DeviceState>(DeviceNotifier.new);