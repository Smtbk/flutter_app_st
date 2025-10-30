import 'dart:async';
import 'dart:typed_data';

export 'unsupported_service.dart'
  if (dart.library.io) 'native_services.dart'
  if (dart.library.js_util) 'web_service.dart';


class PortInfo {
  final String name;
  final String address;
  final int? vendorId;
  final int? productId;
  final Map<String, dynamic> extras;

  PortInfo({
    required this.name,
    required this.address,
    this.vendorId,
    this.productId,
    this.extras = const {},
  });
}

/// Абстрактный класс, определяющий контракт для всех наших сервисов.
abstract class SerialServiceInterface {
  /// Поток для получения данных из порта.
  Stream<Uint8List> get dataStream;

  /// Флаг, показывающий, активно ли соединение.
  bool get isConnected;

  /// Возвращает список доступных портов.
  Future<List<PortInfo>> getAvailablePorts();

  /// Подключается к указанному порту.
  Future<PortInfo?> connect(PortInfo? portInfo);

  /// Отключается от текущего порта.
  Future<void> disconnect();

  /// Записывает данные в порт.
  Future<bool> write(Uint8List data);

  /// (Для Веба) Запрашивает новое устройство через диалог браузера.
  Future<dynamic> requestNewDevice() {
    throw UnimplementedError('This method is only available on the web platform.');
  }

  /// (Для Веба) Подключается к новому устройству, полученному из requestNewDevice.
  Future<PortInfo?> connectToNewDevice(dynamic deviceHandle) {
    throw UnimplementedError('This method is only available on the web platform.');
  }

  /// Освобождает все ресурсы.
  void dispose();
}