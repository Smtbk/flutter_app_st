import 'dart:typed_data';

extension HexStringUtils on Uint8List {
  String toHexString() => map((byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase()).join(' ');
}

/// Тип для возвращаемого значения из парсера ответа.
/// `(String, int)` -> (имя регистра, значение)
typedef CommandResponse = (String, int);

class CommandBuilder {
  // Приватный конструктор, чтобы нельзя было создать экземпляр класса.
  CommandBuilder._();

  // Параметры CRC-8
  static const int _CRC_POLY = 0x31; // Полином x^8 + x^5 + x^4 + 1
  static const int _CRC_INIT = 0xFF;
  static const int _CRC_XOR_OUT = 0x00;
  // Флаг чтения
  static const int _READ_FLAG = 0x80;

  // Адреса регистров
  static final Map<String, int> _registryAddresses = {
    "USER_LED": 0x00,
    "SS_TYPE": 0x05,
    "SS_RATE": 0x06,
    "RANGE": 0x07,
    "KEY": 0x0F,
    "START_CFG": 0x41,
    
    "USER_CODE_ID": 0x40,
    "CFG_DONE": 0x42,
    "WR_DONE": 0x46,
    "SET_EE_CFG": 0x47,
    "ENABLE_SOSC12": 0x48,
    "SOFT_VERSION": 0x49,
  };

  // Значения SS_RATE
  static final Map<int, int> _valuesBW0 = { 0: 0x05, 1: 0x06, 2: 0x03, 3: 0x04, 4: 0x0E, 5: 0x0D, 6: 0x0C, 7: 0x0B, 8: 0x0A, 9: 0x09, 10: 0x08 };
  static final Map<int, int> _valuesBW1 = { 0: 0x15, 1: 0x0F, 2: 0x14, 3: 0x13, 4: 0x12, 5: 0x11, 6: 0x10 };

  // Обратные маппинги для парсинга
  static final Map<int, int> _sliderBW0 = { for (var e in _valuesBW0.entries) e.value: e.key };
  static final Map<int, int> _sliderBW1 = { for (var e in _valuesBW1.entries) e.value: e.key };

  // Переменные для хранения состояния, необходимого для сборки и парсинга
  static int _boundWithNumber = 0;
  static String _registryAddress = "RANGE";

  /// Вычисляет CRC-8 для массива байт.
  static int _calculateCrc(Uint8List data) {
    int crc = _CRC_INIT;
    for (final byte in data) {
      crc ^= byte;
      for (int i = 0; i < 8; i++) {
        crc = (crc & 0x80) != 0 ? (crc << 1) ^ _CRC_POLY : (crc << 1);
        crc &= 0xFF;
      }
    }
    return crc ^ _CRC_XOR_OUT;
  }

  static Uint8List? buildCommand(String regName, {int value = 0, bool write = false}) {
    final int? baseAddress = _registryAddresses[regName];
    if (baseAddress == null) return null;

    final int address = write ? baseAddress : baseAddress | _READ_FLAG;
    _registryAddress = regName;
    int byteValue = 0;

    if (write) {
      switch (regName) {
        case "SS_RATE":
          final Map<int, int> values = _boundWithNumber == 0 ? _valuesBW0 : _valuesBW1;
          if (!values.containsKey(value)) return null;
          byteValue = values[value]!;
          break;
        case "RANGE":
          _boundWithNumber = value;
          byteValue = (value == 0) ? 0x24 : 0x09;
          break;
        case "START_CFG":
          byteValue = 0x01;
          break;
        default:
          byteValue = value;
          break;
      }
    }

    final data = Uint8List.fromList([
      address,
      0x00,
      byteValue,
    ]);

    final crc = _calculateCrc(data);
    return Uint8List.fromList([data[0], data[1], data[2], crc]);
  }

  static CommandResponse? parseResponse(Uint8List data) {
    if (data.length < 4) return null;

    final crc = _calculateCrc(data.sublist(0, 3));
    if (crc != data[3]) return null;

    final regName = _registryAddress;
    int value = 0;
    switch (regName) {
      case "SS_RATE":
        final values = _boundWithNumber == 0 ? _sliderBW0 : _sliderBW1;
        value = values[data[2]] ?? 5;
        break;
      case "RANGE":
        value = (data[2] == 0x09) ? 1 : 0;
        _boundWithNumber = value;
        break;
      case "SOFT_VERSION":
        value = (data[1] << 8) | data[2];
        break;
      case "USER_CODE_ID":
        value = ((data[1] << 8) | data[2]) == 0xFAAA ? 1 : 0;
        break;
      default:
        value = data[2];
        break;
    }
    return (regName, value);
  }
}