import 'dart:async';
import 'dart:developer' as dev_log;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';


class DebugLogger {
  static final instance = DebugLogger._internal();
  DebugLogger._internal();

  final _logController = StreamController<String>.broadcast();
  Stream<String> get logStream => _logController.stream;

  void log(String tag, String message) {
    if (kDebugMode) {
      final logEntry = "[$tag] $message";
      dev_log.log(logEntry, name: 'SOSC_TUNER');
      _logController.add(logEntry);
    }
  }

  void dispose() {
    _logController.close();
  }
}

//--- Riverpod Provider ---

// CHANGED: Наследуемся от Notifier<List<String>>
class _LogListNotifier extends Notifier<List<String>> {
  
  // NEW: Реализуем метод build()
  @override
  List<String> build() {
    // Подписываемся на поток
    final subscription = DebugLogger.instance.logStream.listen((logEntry) {
      // При получении нового лога, добавляем его в начало списка
      state = [logEntry, ...state];
    });

    // Очищаем подписку при уничтожении провайдера
    ref.onDispose(() => subscription.cancel());

    // Начальное состояние - пустой список
    return [];
  }
}

// CHANGED: Используем новый синтаксис для NotifierProvider
final loggerProvider = NotifierProvider<_LogListNotifier, List<String>>(_LogListNotifier.new);