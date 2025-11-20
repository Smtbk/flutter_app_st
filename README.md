# SoscTuner

Конфигуратор для платы. Позволяет установить диапазон подавления.

## Для начала

Чтобы установить актуальную версию приложения для своей системы перейдите в раздел [Releases](http://gitspb.cyclone-nw.ru/programming/sosctuner_flutter/-/releases)

## Сборка

Ниже кратко описаны требования и команды для сборки и запуска проекта на поддерживаемых платформах.

Общие шаги:
1. Установите Flutter SDK (https://flutter.dev).
2. Откройте проект и выполните:

```bash
flutter pub get
```

Для запуска:
```bash
flutter run
```

3. Для отладки используйте:
```bash
flutter run --debug
```

### Для сборки на конкретной платформе

где <platform> — windows, linux, android или web.

Windows
- Требуется: Flutter SDK, Visual Studio 2022 с компонентом "Desktop development with C++".
- Сборка:
  - Запуск в отладке: `flutter run -d windows`
  - Сборка релиза: `flutter build windows`
- Файлы сборки и настройки: [windows/CMakeLists.txt](windows/CMakeLists.txt)

Linux
- Требуется: Flutter SDK, cmake, pkg-config, GTK3 и заголовочные файлы (например, libgtk-3-dev), компилятор C++.
- Сборка:
  - Запуск в отладке: `flutter run -d linux`
  - Сборка релиза: `flutter build linux`
- Файлы сборки и настройки: [linux/CMakeLists.txt](linux/CMakeLists.txt)

Android
- Требуется: Flutter SDK, Android SDK/NDK, Android Studio (рекомендуется), JDK 11.
- Сборка:
  - Запуск на устройстве/эмуляторе: `flutter run -d android`
  - Сборка APK: `flutter build apk`
  - Сборка AAB: `flutter build appbundle`
- Конфигурация Gradle: [android/app/build.gradle.kts](android/app/build.gradle.kts)
- В проекте используется библиотека для работы с USB: см. [pubspec.yaml](pubspec.yaml)

Web
- Требуется: Flutter SDK и современный браузер (Chrome/Edge/Firefox).
- Сборка:
  - Запуск в отладке: `flutter run -d web-server` или `flutter run -d chrome`
  - Сборка релиза: `flutter build web`
- Файлы: [web/index.html](web/index.html)

Поддерживаемые платформы
- Поддерживаются: Windows, Linux, Android и Web.
- Пока не поддерживаются: iOS и macOS.

Дополнительно
- Интерфейс к последовательным портам реализован через абстракцию [`SerialServiceInterface`](lib/services/service_interface.dart). Для веб-платформ есть реализация в [lib/services/web_service.dart](lib/services/web_service.dart).
- Для управляемых зависимостей и настроек смотрите: [pubspec.yaml](pubspec.yaml)

