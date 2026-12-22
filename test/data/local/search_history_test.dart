import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/data/local/files/app_paths.dart';
import 'package:shiori/data/local/preferences_search_history_store.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/features/search/recent_searches.dart';
import 'package:shiori/shared/app_logger.dart';

import 'repositories_test.dart' show Preferences;

void main() {
  test(
    'recent queries serialize edits, retain ten distinct entries and survive reopening',
    () async {
      final prefs = Preferences();
      RecentSearches open([
        StorageEnvironment environment = StorageEnvironment.production,
      ]) => RecentSearches(
        PreferencesSearchHistoryStore(
          preferences: prefs,
          paths: AppPaths(
            support: Directory('unused'),
            temporary: Directory('unused'),
            environment: environment,
          ),
          logger: AppLogger(),
        ),
      );

      final recent = open();
      await Future.wait([
        recent.load(),
        for (var i = 0; i < 12; i++) recent.remember('书 $i'),
        recent.remember('  书 4  '),
        recent.remember('   '),
      ]);
      final restored = open();
      await restored.load();
      expect(restored.queries, [
        for (final i in [4, 11, 10, 9, 8, 7, 6, 5, 3, 2]) '书 $i',
      ]);
      final dev = open(StorageEnvironment.development);
      await dev.load();
      expect(dev.queries, isEmpty);

      prefs.fail = true;
      await restored.remove('书 4');
      expect(restored.failure?.operation, Operation.settingsWrite);
      expect(restored.queries, recent.queries);
      prefs.fail = false;
      await restored.remove('书 4');
      expect(restored.failure, isNull);
      final afterDelete = open();
      await afterDelete.load();
      expect(afterDelete.queries, recent.queries.skip(1));
      await afterDelete.clear();
      final cleared = open();
      await cleared.load();
      expect(cleared.queries, isEmpty);
    },
  );
}
