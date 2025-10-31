import 'dart:async';
import 'dart:typed_data';
import 'dart:io' show Platform;
import 'dart:convert';
import 'package:flutter_libserialport/flutter_libserialport.dart' as fsp;
import 'package:enough_convert/enough_convert.dart';
import 'debug_logger.dart';
import 'service_interface.dart';


String _fixWindowsEncoding(String? input) {
  if (input == null || input.isEmpty || !Platform.isWindows) {
    return input ?? '';
  }
  try {
    const codec = Windows1251Codec(allowInvalid: false);
    final bytes = latin1.encode(input);
    return codec.decode(bytes);
  } catch (e) {
    DebugLogger.instance.log('EncodingFixer', 'Failed to fix encoding for "$input": $e');
    return input;
  }
}

class DesktopSerialService extends SerialServiceInterface {
  final StreamController<Uint8List> _dataStreamController = StreamController<Uint8List>.broadcast();
  StreamSubscription? _streamSubscription;
  fsp.SerialPort? _port;
  bool _isConnected = false;

  @override
  Stream<Uint8List> get dataStream => _dataStreamController.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  Future<List<PortInfo>> getAvailablePorts() async {
    try {
      final available = fsp.SerialPort.availablePorts;
      return available.map((address) {
        final port = fsp.SerialPort(address);
        final rawName = port.description ?? port.productName ?? address;
        final descriptiveName = _fixWindowsEncoding(rawName);
        final info = PortInfo(
          name: descriptiveName,
          address: address,
          vendorId: port.vendorId,
          productId: port.productId,
        );
        port.dispose();
        return info;
      }).toList();
    } catch (e) {
      DebugLogger.instance.log('DesktopSerialService', 'Error listing ports: $e');
      return [];
    }
  }

  @override
  Future<PortInfo?> connect(PortInfo? portInfo) async {
    try {
      _port = fsp.SerialPort(portInfo!.address);
      if (!_port!.open(mode: fsp.SerialPortMode.readWrite)) return null;

      final config = fsp.SerialPortConfig()
        ..baudRate = 115200
        ..bits = 8
        ..parity = fsp.SerialPortParity.none
        ..stopBits = 1;
      _port!.config = config;

      final reader = fsp.SerialPortReader(_port!);
      _streamSubscription = reader.stream.listen(_dataStreamController.add);
      _isConnected = true;
      DebugLogger.instance.log('DesktopSerialService', "Connected to ${portInfo.name}");
      
      return portInfo;
    } catch (e) {
      DebugLogger.instance.log('DesktopSerialService', "Connection error: $e");
      await disconnect();
      return null;
    }
  }

  @override
  Future<void> disconnect() async {
    await _streamSubscription?.cancel();
    _streamSubscription = null;
    _port?.close();
    _port?.dispose();
    _port = null;
    _isConnected = false;
  }

  @override
  Future<bool> write(Uint8List data) async {
    if (!_isConnected || _port == null) return false;
    try {
      return _port!.write(data) == data.length;
    } catch (e) {
      DebugLogger.instance.log('DesktopSerialService', "Write Error: $e");
      return false;
    }
  }

  @override
  void dispose() {
    disconnect();
    _dataStreamController.close();
  }
}