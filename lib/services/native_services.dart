import 'dart:io' show Platform;

import 'service_interface.dart';
import 'android_service.dart';
import 'desktop_service.dart';

SerialServiceInterface getSerialService() {
  if (Platform.isAndroid) {
    return AndroidSerialService();
  }
  return DesktopSerialService();
}