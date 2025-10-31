// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'SOSC Tuner';

  @override
  String get disconnect => 'Отключить';

  @override
  String get connect => 'Не подключено';

  @override
  String get noDevicesFound => 'Устройства не найдены. Подключите кабель.';
}
