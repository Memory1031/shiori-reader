import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import 'json_preferences.dart';

class PreferencesAppSettingsStore extends JsonPreferences<AppSettings>
    implements AppSettingsStore {
  PreferencesAppSettingsStore({
    required super.preferences,
    required super.paths,
    required super.logger,
  });

  @override
  String get key => paths.appSettingsKey;
  @override
  AppSettings defaults() => AppSettings();
  @override
  AppSettings decode(Map<String, dynamic> json) => AppSettings.fromJson(json);
}
