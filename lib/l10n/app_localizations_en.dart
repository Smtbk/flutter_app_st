// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'SOSC Tuner';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get connect => 'Not connected';

  @override
  String get noDevicesFound => 'No devices found. Connect the cable.';
}
