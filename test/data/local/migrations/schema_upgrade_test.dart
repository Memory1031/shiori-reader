import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;
import 'package:shiori/data/local/database/user_database.dart'
    show UserDatabase;
import 'package:shiori/data/local/database/cache_database.dart';
import 'package:shiori/data/local/database/local_databases.dart';
import 'package:shiori/data/local/files/app_paths.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/data/local/record_codec.dart';
import 'package:shiori/data/repositories/library_repository.dart';

void seed(File file, String kind, int version) {
  final snapshot =
      jsonDecode(
            File(
              'lib/data/local/database/schemas/$kind/drift_schema_v$version.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final db = sql.sqlite3.open(file.path);
  try {
    for (final entity in snapshot['fixed_sql'] as List) {
      db.execute(
        (entity['sql'] as List).singleWhere(
              (s) => s['dialect'] == 'sqlite',
            )['sql']
            as String,
      );
    }
    db.execute('PRAGMA user_version=$version');
    if (kind == 'user') {
      db.execute(
        "INSERT INTO bookshelf VALUES('s','n','original-summary',123,456)",
      );
      db.execute(
        "INSERT INTO progress_sessions(source_id,novel_id,generation,sequence) VALUES('s','n',3,8)",
      );
      db.execute(
        "INSERT INTO reading_progress(source_id,novel_id,chapter_id,summary_json,chapter_ordinal,catalog_revision,content_revision,block_key,block_index,block_fraction,chapter_fraction,completed,pixel_offset,layout_key,position_version,last_read_at,updated_at) VALUES('s','n','chapter','original-summary',2,'catalog','content','block',17,.25,.75,0,22.5,'layout',1,123,456)",
      );
      final summary = RecordCodec.summary(
        NovelSummary(
          key: NovelKey(sourceId: SourceId('s'), novelId: 'n'),
          title: 'Preserved book',
          authors: ['Author'],
        ),
      );
      db.execute('UPDATE bookshelf SET summary_json=?', [summary]);
      db.execute('UPDATE reading_progress SET summary_json=?', [summary]);
      if (version >= 2) {
        db.execute('INSERT INTO prefetch_settings VALUES(1,0,1)');
        db.execute(
          "INSERT INTO prefetch_choices VALUES('s','n','chapter','chosen')",
        );
      }
    } else {
      db.execute(
        "INSERT INTO chapter_cache VALUES('s','n','c','old-payload',1,1,123,NULL,123,11)",
      );
    }
  } finally {
    db.close();
  }
}

Map<String, Object?> rows(File file) {
  final db = sql.sqlite3.open(file.path);
  try {
    final names = db.select(
      "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
    );
    return {
      for (final row in names)
        row['name'] as String: db
            .select('SELECT * FROM "${row['name']}"')
            .map((r) => Map<String, Object?>.from(r))
            .toList(),
    };
  } finally {
    db.close();
  }
}

class FaultMigrator extends Migrator {
  FaultMigrator(super.database, this.target);
  final String target;
  @override
  Future<void> createTable(TableInfo table) async {
    if (table.actualTableName == target) {
      throw StateError('DB003 injected DDL failure');
    }
    await super.createTable(table);
  }
}

class FaultUsers extends UserDatabase {
  FaultUsers(super.executor);
  @override
  Migrator createMigrator() => FaultMigrator(this, 'local_books');
}

class FaultV4 extends UserDatabase {
  FaultV4(super.executor);
  @override
  Migrator createMigrator() => FaultMigrator(this, 'local_chapter_revisions');
}

class FaultV6 extends UserDatabase {
  FaultV6(super.executor);
  @override
  Migrator createMigrator() => FaultMigrator(this, 'progress_catalogs');
}

class FaultV10 extends UserDatabase {
  FaultV10(super.executor);
  @override
  Migrator createMigrator() =>
      FaultMigrator(this, 'reading_statistics_checkpoints');
}

class FaultV11 extends UserDatabase {
  FaultV11(super.executor);
  @override
  Future<void> repairOnlineOwnership() =>
      throw StateError('Injected error after prefetch migration');
}

class FaultCache extends CacheDatabase {
  FaultCache(super.executor);
  @override
  Migrator createMigrator() => FaultMigrator(this, 'image_owners');
}

class FaultV5 extends UserDatabase {
  FaultV5(super.executor);
  @override
  Future<void> customStatement(String statement, [List<Object?>? args]) async {
    await super.customStatement(statement, args);
    if (statement.contains('ADD COLUMN book_progress')) {
      throw StateError('Injected failure after v5 ALTER');
    }
  }
}

void main() {
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('shiori-migration-');
  });
  tearDown(() async {
    await root.delete(recursive: true);
  });
  test(
    'v5 snapshot column and version roll back together, then retry',
    () async {
      final file = File('${root.path}/users.sqlite');
      seed(file, 'user', 4);
      final before = rows(file);
      final db = FaultV5(NativeDatabase(file));
      await expectLater(db.customSelect('SELECT 1').get(), throwsA(anything));
      await db.close();
      expect(rows(file), before);
      final raw = sql.sqlite3.open(file.path);
      expect(raw.userVersion, 4);
      expect(
        raw.select('PRAGMA table_info(reading_progress)').map((r) => r['name']),
        isNot(contains('book_progress')),
      );
      raw.close();
      final retry = UserDatabase(NativeDatabase(file));
      final record = await retry
          .customSelect('SELECT book_progress FROM reading_progress')
          .getSingle();
      expect(record.data['book_progress'], isNull);
      expect(
        (await retry.customSelect('PRAGMA user_version').getSingle())
            .data
            .values
            .single,
        11,
      );
      await retry.close();
    },
  );

  test(
    'v9 statistics migration failure rolls back all tables and permits retry',
    () async {
      final file = File('${root.path}/users.sqlite');
      seed(file, 'user', 9);
      final before = rows(file), failing = FaultV10(NativeDatabase(file));
      await expectLater(
        failing.customSelect('SELECT 1').get(),
        throwsA(anything),
      );
      await failing.close();
      expect(rows(file), before);
      final raw = sql.sqlite3.open(file.path);
      expect(raw.userVersion, 9);
      raw.close();
      final retry = UserDatabase(NativeDatabase(file));
      expect(
        await retry.customSelect('SELECT * FROM reading_statistics_days').get(),
        isEmpty,
      );
      await retry.close();
    },
  );
  for (final version in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]) {
    test(
      'retained user v$version snapshot upgrades and preserves every old field',
      () async {
        final file = File('${root.path}/users.sqlite');
        seed(file, 'user', version);
        final before = rows(file);
        final db = UserDatabase(NativeDatabase(file));
        expect(
          (await db.customSelect('PRAGMA user_version').getSingle())
              .data
              .values
              .single,
          11,
        );
        final library = LocalLibraryRepository(db);
        final shelf =
            (await library.watchBookshelf().first
                    as Success<List<BookshelfEntry>>)
                .value;
        expect(shelf.single.snapshot.title, 'Preserved book');
        final progress =
            (await library.getProgress(
                      shelf.single.snapshot.key,
                      cancellation: CancellationSource().token,
                    )
                    as Success<ReadingProgress?>)
                .value!;
        expect(progress.position.blockIndex, 17);
        expect(progress.position.blockFraction, .25);
        expect(progress.snapshot, shelf.single.snapshot);
        expect(progress.bookProgress, isNull);
        expect(
          (await db.customSelect('PRAGMA index_list(user_bookmarks)').get())
              .map((row) => row.read<String>('name')),
          contains('bookmarks_book'),
        );
        await db.close();
        final after = rows(file);
        for (final name in before.keys) {
          if (name == 'prefetch_settings') {
            final settings = (after[name] as List).single as Map;
            expect(settings.remove('auto_notice_pending'), 1);
          }
          if (name == 'progress_sessions') {
            for (final row in (after[name] as List)) {
              if (version < 8) {
                expect((row as Map).remove('removal_generation'), 0);
              }
            }
          }
          if (name == 'reading_progress' && version < 5) {
            for (final row in (after[name] as List)) {
              (row as Map).remove('book_progress');
            }
          }
          expect(after[name], before[name], reason: name);
        }
        expect(after['local_books'], isEmpty);
      },
    );
  }
  test(
    'v10 opt-out choices are nullable only after a successful upgrade',
    () async {
      final file = File('${root.path}/users.sqlite');
      seed(file, 'user', 10);
      final raw = sql.sqlite3.open(file.path);
      raw.execute('UPDATE prefetch_settings SET next_enabled=0');
      raw.close();
      final before = rows(file);
      final broken = FaultV11(NativeDatabase(file));
      await expectLater(
        broken.customSelect('SELECT 1').get(),
        throwsA(anything),
      );
      await broken.close();
      expect(rows(file), before);
      final db = UserDatabase(NativeDatabase(file));
      addTearDown(db.close);
      final prefs = await db
          .customSelect('SELECT * FROM prefetch_settings')
          .getSingle();
      expect(prefs.read<int>('auto_notice_pending'), 0);
      expect(prefs.read<int>('next_enabled'), 0);
      await db.customStatement(
        "INSERT INTO prefetch_choices VALUES('s','n','another',NULL)",
      );
      expect(
        (await db.customSelect('SELECT target_id FROM prefetch_choices').get())
            .map((r) => r.data['target_id']),
        unorderedEquals(['chosen', null]),
      );
    },
  );
  test('v5 to v6 failure preserves progress and permits retry', () async {
    final file = File('${root.path}/users.sqlite');
    seed(file, 'user', 5);
    final before = rows(file);
    final failing = FaultV6(NativeDatabase(file));
    await expectLater(
      failing.customSelect('SELECT 1').get(),
      throwsA(anything),
    );
    await failing.close();
    expect(rows(file), before);
    final raw = sql.sqlite3.open(file.path);
    expect(raw.userVersion, 5);
    raw.close();
    final retry = UserDatabase(NativeDatabase(file));
    expect(
      await retry.customSelect('SELECT * FROM progress_catalogs').get(),
      isEmpty,
    );
    await retry.close();
    for (final name in before.keys) {
      final actual = rows(file)[name];
      if (name == 'prefetch_settings') {
        expect(
          ((actual as List).single as Map).remove('auto_notice_pending'),
          1,
        );
      }
      if (name == 'progress_sessions') {
        for (final row in actual as List) {
          expect((row as Map).remove('removal_generation'), 0);
        }
      }
      expect(actual, before[name]);
    }
  });
  test('v3 ALTER operations roll back when v4 table creation fails', () async {
    final file = File('${root.path}/users.sqlite');
    seed(file, 'user', 3);
    final before = rows(file);
    final db = FaultV4(NativeDatabase(file));
    await expectLater(db.customSelect('SELECT 1').get(), throwsA(anything));
    await db.close();
    expect(rows(file), before);
    final raw = sql.sqlite3.open(file.path);
    expect(raw.userVersion, 3);
    raw.close();
    final retry = UserDatabase(NativeDatabase(file));
    await retry.customSelect('SELECT 1').get();
    await retry.close();
  });
  test('v3 imported row fields survive v4 additions', () async {
    final file = File('${root.path}/users.sqlite');
    seed(file, 'user', 3);
    final raw = sql.sqlite3.open(file.path);
    raw.execute('INSERT INTO local_books VALUES(?,?,?,?,?)', [
      'a' * 64,
      'txt',
      'Kept',
      123,
      'b' * 64,
    ]);
    raw.close();
    final db = UserDatabase(NativeDatabase(file));
    final row = await db.customSelect('SELECT * FROM local_books').getSingle();
    expect(row.read<String>('title'), 'Kept');
    expect(row.read<int>('imported_at'), 123);
    expect(row.readNullable<String>('active_bundle'), isNull);
    expect(row.read<int>('parser_version'), 1);
    expect(row.read<int>('maintenance'), 0);
    await db.close();
  });
  test('retained cache v1 upgrades without replacing old payloads', () async {
    final file = File('${root.path}/cache.sqlite');
    seed(file, 'cache', 1);
    final before = rows(file);
    final db = CacheDatabase(NativeDatabase(file));
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      2,
    );
    await db.close();
    final after = rows(file);
    for (final name in before.keys) {
      expect(after[name], before[name]);
    }
    expect(after['image_cache'], isEmpty);
  });
  for (final kind in ['user', 'cache']) {
    test(
      '$kind migration failure rolls back tables and schema version',
      () async {
        final file = File('${root.path}/$kind.sqlite');
        seed(file, kind, 1);
        final before = rows(file);
        final db = kind == 'user'
            ? FaultUsers(NativeDatabase(file))
            : FaultCache(NativeDatabase(file));
        await expectLater(db.customSelect('SELECT 1').get(), throwsA(anything));
        await db.close();
        expect(rows(file), before);
        final check = sql.sqlite3.open(file.path);
        expect(check.userVersion, 1);
        check.close();
        final retry = kind == 'user'
            ? UserDatabase(NativeDatabase(file))
            : CacheDatabase(NativeDatabase(file));
        await retry.customSelect('SELECT 1').get();
        await retry.close();
        for (final name in before.keys) {
          final actual = rows(file)[name];
          if (name == 'progress_sessions') {
            for (final row in actual as List) {
              expect((row as Map).remove('removal_generation'), 0);
            }
          }
          if (name == 'reading_progress') {
            for (final row in actual as List) {
              (row as Map).remove('book_progress');
            }
          }
          expect(actual, before[name]);
        }
      },
    );
  }
  for (final kind in ['user', 'cache']) {
    test(
      '$kind corrupt file and owned book bytes survive failed opening',
      () async {
        final paths = AppPaths(
          support: root,
          temporary: root,
          environment: StorageEnvironment.development,
        );
        await paths.prepare();
        final file = kind == 'user' ? paths.userDatabase : paths.cacheDatabase;
        final bytes = utf8.encode('DB003 deliberately invalid SQLite');
        await file.writeAsBytes(bytes);
        final book = File('${paths.localBooks.path}/owned/original');
        await book.parent.create(recursive: true);
        await book.writeAsString('keep imported original');
        final result = await LocalDatabases.open(paths);
        expect(result, isA<Failure<LocalDatabases>>());
        expect(await file.readAsBytes(), bytes);
        expect(await book.readAsString(), 'keep imported original');
      },
    );
  }
}
