import 'dart:async';
import 'package:flutter/services.dart';
import 'debug_logger.dart';
import 'service_interface.dart';

class AndroidSerialService extends SerialServiceInterface {
  static const _methodChannel = MethodChannel('ru.cyclone.sosc_tuner/methods');
  static const _eventChannel = EventChannel('ru.cyclone.sosc_tuner/events');

  final StreamController<Uint8List> _dataStreamController = StreamController<Uint8List>.broadcast();
  StreamSubscription? _eventSubscription;
  bool _isConnected = false;

  AndroidSerialService() {
    _eventSubscription = _eventChannel.receiveBroadcastStream().listen((event) {
      if (event is Uint8List) _dataStreamController.add(event);
    }, onError: (error) {
      DebugLogger.instance.log('AndroidSerialService', "Event Error: $error");
      _isConnected = false;
    });
  }

  @override
  Stream<Uint8List> get dataStream => _dataStreamController.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  Future<List<PortInfo>> getAvailablePorts() async {
    try {
      final List<dynamic>? ports = await _methodChannel.invokeMethod('getAvailablePorts');
      if (ports == null) return [];

      return ports.map((p) {
        final map = Map<String, dynamic>.from(p);
        return PortInfo(
          name: map['name'],
          address: "android://${map['deviceId']}/${map['portIndex']}",
          vendorId: map['vendorId'],
          productId: map['productId'],
          extras: {'deviceId': map['deviceId'], 'portIndex': map['portIndex']},
        );
      }).toList();
    } on PlatformException catch (e) {
      DebugLogger.instance.log('AndroidSerialService', "Failed to list ports: ${e.message}");
      return [];
    }
  }

  @override
  Future<PortInfo?> connect(PortInfo? portInfo) async {
    try {
      final deviceId = portInfo!.extras['deviceId'];
      final portIndex = portInfo.extras['portIndex'];
      if (deviceId == null || portIndex == null) return null;

      await _methodChannel.invokeMethod('connect', {'deviceId': deviceId, 'portIndex': portIndex});
      _isConnected = true;
      
      return portInfo;
    } on PlatformException catch (e) {
      DebugLogger.instance.log('AndroidSerialService', "Connection failed: ${e.message}");
      _isConnected = false;
      return null;
    }
  }

  @override
  Future<void> disconnect() async {
    if (!_isConnected) return;
    try {
      await _methodChannel.invokeMethod('disconnect');
    } finally {
      _isConnected = false;
    }
  }

  @override
  Future<bool> write(Uint8List data) async {
    if (!_isConnected) return false;
    try {
      return await _methodChannel.invokeMethod('write', {'data': data}) ?? false;
    } catch (e) {
      DebugLogger.instance.log('AndroidSerialService', "Write failed: $e");
      return false;
    }
  }

  @override
  void dispose() {
    disconnect();
    _eventSubscription?.cancel();
    _dataStreamController.close();
  }
}