import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:sosc_tuner/services/command_builder.dart';
import 'package:web/web.dart' as web;

import 'package:serial/serial.dart';

import 'package:sosc_tuner/services/debug_logger.dart';
import 'service_interface.dart';

class WebSerialService implements SerialServiceInterface {
  final StreamController<Uint8List> _dataStreamController = StreamController<Uint8List>.broadcast();
  SerialPort? _port;
  bool _isReading = false;
  // Для Web Serial API нам не нужно хранить хэндл, сам объект порта - это и есть хэндл.

  @override
  Stream<Uint8List> get dataStream => _dataStreamController.stream;

  @override
  bool get isConnected => _port?.connected ?? false;

  @override
  Future<List<PortInfo>> getAvailablePorts() async {
    try {
      // Получаем JS-Promise и конвертируем его в Dart Future
      final jsPortsArray = await web.window.navigator.serial.getPorts().toDart;
      final List<PortInfo> portInfos = [];

      // Итерируемся по JSArray
      for (final port in jsPortsArray.toDart) {
        final info = port.getInfo();
        portInfos.add(PortInfo(
          name: 'Web Serial (VID:${info.usbVendorId} PID:${info.usbProductId})',
          address: 'web-${info.usbVendorId}-${info.usbProductId}',
          vendorId: info.usbVendorId,
          productId: info.usbProductId,
          extras: {'port': port}, // Сохраняем сам объект порта
        ));
      }
      return portInfos;
    } catch (e) {
      DebugLogger.instance.log('WebSerialService', 'Error getting ports: $e');
      return [];
    }
  }

  @override
  Future<PortInfo?> connect(PortInfo? portInfo) async {
    await disconnect(); // Сначала отключаемся от всего
    try {
      SerialPort port;
      if (portInfo != null && portInfo.extras['port'] is SerialPort) {
        port = portInfo.extras['port'] as SerialPort;
        DebugLogger.instance.log('WebSerialService', "Connecting to existing port...");
      } else {
        DebugLogger.instance.log('WebSerialService', "Requesting new port from user...");
        port = await web.window.navigator.serial.requestPort().toDart;
      }

      _port = port;
      await _port!.open(baudRate: 115200).toDart;

      DebugLogger.instance.log('WebSerialService', "Port opened. Starting read loop...");
      _startReadLoop();

      // Создаем и возвращаем PortInfo для нового подключения
      final info = _port!.getInfo();
      return PortInfo(
        name: 'Web Serial (VID:${info.usbVendorId})',
        address: 'web-${info.usbVendorId}-${info.usbProductId}',
        vendorId: info.usbVendorId,
        productId: info.usbProductId,
        extras: {'port': _port},
      );
    } catch (e) {
      DebugLogger.instance.log('WebSerialService', "Failed to connect: $e");
      _port = null;
      return null;
    }
  }

  void _startReadLoop() async {
    if (_isReading || !isConnected || _port?.readable == null) return;
    _isReading = true;

    try {
      final reader = _port!.readable!.getReader() as web.ReadableStreamDefaultReader;
      while (_isReading && isConnected) {
        final result = await reader.read().toDart;
        final data = result.value;
        if (data != null) {
          // Конвертируем JSUint8Array в Dart Uint8List
          _dataStreamController.add((data as JSUint8Array).toDart);
        }
        if (result.done) {
          break;
        }
      }
      reader.releaseLock();
    } catch(e) {
      DebugLogger.instance.log('WebSerialService', "Read loop error: $e");
    } finally {
      _isReading = false;
    }
  }

  @override
  Future<void> disconnect() async {
    if (_port == null) return;
    _isReading = false; // Сигнал для остановки цикла чтения

    // Ждем небольшую паузу, чтобы цикл чтения успел завершиться
    await Future.delayed(const Duration(milliseconds: 50));

    try {
      await _port?.close().toDart;
    } catch (e) {
      DebugLogger.instance.log('WebSerialService', 'Error closing port: $e');
    }
    _port = null;
  }

  @override
  Future<bool> write(Uint8List data) async {
    if (!isConnected || _port?.writable == null) return false;

    final writer = _port!.writable!.getWriter();
    try {
      // Конвертируем Dart Uint8List в JS-совместимый JSUint8Array
      await writer.write(data.toJS).toDart;
      DebugLogger.instance.log('WebSerialService', "Write command: ${data.toHexString()}");
      return true;
    } catch (e) {
      DebugLogger.instance.log('WebSerialService', "Write error: $e");
      return false;
    } finally {
      writer.releaseLock();
    }
  }

  @override
  void dispose() {
    disconnect();
    _dataStreamController.close();
  }

  // --- Методы-заглушки для соответствия интерфейсу ---
  @override
  Future<dynamic> requestNewDevice() {
    return connect(null);
  }

  @override
  Future<PortInfo?> connectToNewDevice(dynamic deviceHandle) async {
    if (deviceHandle is PortInfo) {
      return connect(deviceHandle);
    }
    return null;
  }
}

SerialServiceInterface getSerialService() => WebSerialService();
