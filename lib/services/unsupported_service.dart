import 'dart:typed_data';
import 'service_interface.dart';

class UnsupportedSerialService extends SerialServiceInterface {
  @override
  Stream<Uint8List> get dataStream => throw UnimplementedError('Platform not supported');

  @override
  bool get isConnected => false;

  @override
  Future<List<PortInfo>> getAvailablePorts() async => [];

  @override
  Future<PortInfo?> connect(PortInfo? portInfo) async => null;

  @override
  Future<void> disconnect() async {}

  @override
  Future<bool> write(Uint8List data) async => false;

  @override
  void dispose() {}
}

SerialServiceInterface getSerialService() => UnsupportedSerialService();