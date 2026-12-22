import '../../domain/contracts/contracts.dart';
import '../../domain/models/models.dart';
import 'json_preferences.dart';

class PreferencesSearchHistoryStore extends JsonPreferences<SearchHistory>
    implements SearchHistoryStore {
  PreferencesSearchHistoryStore({
    required super.preferences,
    required super.paths,
    required super.logger,
  });

  @override
  String get key => paths.searchHistoryKey;
  @override
  SearchHistory defaults() => SearchHistory();
  @override
  SearchHistory decode(Map<String, dynamic> json) =>
      SearchHistory((json['queries'] as List).cast<String>());
}
