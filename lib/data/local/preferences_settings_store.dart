import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import 'json_preferences.dart';

class PreferencesSettingsStore extends JsonPreferences<ReaderSettings>
    implements SettingsStore {
  PreferencesSettingsStore({
    required super.preferences,
    required super.paths,
    required super.logger,
  });

  @override
  String get key => paths.settingsKey;
  @override
  ReaderSettings defaults() => ReaderSettings();
  @override
  ReaderSettings decode(Map<String, dynamic> json) =>
      ReaderSettings.fromJson(json);
}
