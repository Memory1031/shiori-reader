import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiori/app/production_app.dart';
import 'package:shiori/data/local/book_decoder.dart';
import 'package:shiori/data/local/database/local_databases.dart';
import 'package:shiori/data/local/files/app_paths.dart';
import 'package:shiori/data/local/preferences_settings_store.dart';
import 'package:shiori/data/repositories/library_repository.dart';
import 'package:shiori/data/repositories/user_bookmark_repository.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/contracts/local_book_decoder.dart';
import 'package:shiori/domain/models/models.dart';
import 'package:shiori/domain/bookmark_position.dart';
import 'package:shiori/features/bookshelf/bookshelf_view.dart';
import 'package:shiori/features/reader/reader_bookmarks.dart';
import 'package:shiori/shared/app_logger.dart';
import 'package:shiori/shared/widgets/user_bookmark_scope.dart';
import 'package:shiori/data/updates/update_storage.dart';
import 'package:shiori/domain/contracts/app_updates.dart';
import 'completion_probe.dart' show elements;
import 'measurement.dart';
import '../../test/data/local/support/epub_fixtures.dart';

final token = CancellationSource().token;
T ok<T>(Result<T> result) {
  if (result is Success<T>) return result.value;
  throw StateError('repository: ${(result as Failure<T>).failure.kind}');
}

Future<void> seed(AppPaths paths, Json info) async {
  await paths.prepare();
  await UpdateStorage(
    directory: Directory('${paths.disposable.path}/updates'),
    preferencesFile: File('${paths.users.path}/update-preferences.json'),
  ).savePreferences(
    const UpdatePreferences(channel: UpdateChannel.stable, automatic: false),
  );
  final settings = PreferencesSettingsStore(
    preferences: SharedPreferencesAsync(),
    paths: paths,
    logger: AppLogger(),
  );
  ok(
    await settings.save(
      ReaderSettings(controlsHintSeen: true),
      cancellation: token,
    ),
  );
  final db = ok(await LocalDatabases.open(paths));
  try {
    final library = LocalLibraryRepository(db.users);
    final marks = LocalUserBookmarkRepository(db.users);
    for (final fmt in [LocalBookFormat.epub, LocalBookFormat.txt]) {
      final kind = fmt.name;

      final paragraphs = List.generate(
        1000,
        (i) =>
            '第${i.toString().padLeft(4, "0")}段。风从远处的山谷吹来，林间的水声渐渐清晰。抬头望向夜空，群星一颗接着一颗地亮了起来。',
      );
      final files = epubFiles();
      files['OPS/text/b.xhtml'] = utf8.encode(
        '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>第二章</title></head><body><h1 id="b">第二章 溪流</h1>${paragraphs.map((p) => "<p>$p</p>").join()}</body></html>',
      );
      final bytes = fmt == LocalBookFormat.epub
          ? zipFiles(files)
          : utf8.encode(
              '第一章 开始\n天光渐暗，山路渐远。\n\n第二章 溪流\n${paragraphs.join("\n")}',
            );
      final imported = ok(
        await db.localBooks.importBook(
          bytes: Stream.value(bytes),
          format: fmt,
          addToShelf: true,
          cancellation: token,
          parse: (s) => const BookDecoder().decode(
            s,
            format: fmt,
            filename: '山谷来信.$kind',
            encoding: fmt == LocalBookFormat.txt ? TxtEncoding.utf8 : null,
            cancellation: token,
            chooseEncoding: (_) async => TxtEncoding.utf8,
          ),
        ),
      );
      final book = imported.book.content, key = book.detail.summary.key;
      final chapter = book.chapters.singleWhere((c) => c.blocks.length >= 1000);
      final ordinal = book.catalog.flatChapters
          .firstWhere((c) => c.key == chapter.key)
          .ordinal;
      final i = chapter.blocks.indexWhere(
        (b) => b is ParagraphBlock && b.text.contains('第0750段'),
      );
      check(
        i >= 750 && ordinal > 0,
        'fixture counts ${chapter.blocks.length} i=$i ordinal=$ordinal',
      );
      final a = BookmarkPositionIndex([chapter]).capture(
        chapter.key,
        ReaderPosition(
          contentRevision: chapter.contentRevision,
          blockIndex: i,
          blockKey: chapter.blocks[i].blockKey,
          blockFraction: .5,
          chapterFraction: (i + .5) / chapter.blocks.length,
        ),
      )!;
      final gen = ok(
        await library.beginProgressSession(key, cancellation: token),
      );
      check(
        ok(
          await library.saveProgress(
            ReadingProgress(
              snapshot: book.detail.summary,
              chapterKey: chapter.key,
              chapterOrdinalSnapshot: ordinal,
              catalogRevision: book.catalog.revision,
              position: a.position,
              completed: false,
              lastReadAt: DateTime.now().toUtc(),
            ),
            stamp: ProgressWriteStamp(generation: gen, sequence: 1),
            cancellation: token,
          ),
        ),
        'save',
      );
      final bm = UserBookmark(
        id: newReaderBookmarkId(),
        chapter: chapter.key,
        anchor: a,
        chapterTitle: chapter.title,
        createdAt: DateTime.now().toUtc(),
      );
      final prior = ok(await marks.readBookmarks(key, cancellation: token));
      check(
        ok(
          await marks.saveBookmark(
            bm,
            revision: prior.revision,
            cancellation: token,
          ),
        ),
        'bookmark',
      );
      final saved = ok(await library.getProgress(key, cancellation: token))!;
      check(saved.position == a.position, 'persistence');
      info[kind] = {
        'novel': key.novelId,
        'chapter': chapter.key.chapterId,
        'position': anchor(a.position),
        'blocks': chapter.blocks.length,
        'ordinal': ordinal,
        'bookmark': bm.id,
        'bytes': bytes.length,
      };
    }
    // Capture every committed write, even if a second one repairs it before
    // the bookshelf stream emits. Only the disposable database gets triggers.
    const columns =
        'novel_id,chapter_id,block_index,block_fraction,chapter_fraction,block_key,content_revision,completed';
    await db.users.customStatement(
      'CREATE TABLE probe_writes AS SELECT $columns FROM reading_progress WHERE 0',
    );
    for (final op in ['INSERT', 'UPDATE']) {
      await db.users.customStatement(
        'CREATE TRIGGER probe_$op AFTER $op ON reading_progress BEGIN INSERT INTO probe_writes VALUES (${columns.split(',').map((c) => 'NEW.$c').join(',')}); END',
      );
    }
  } finally {
    await db.close();
  }
}

Future<void> resume(
  AppPaths paths,
  Measurements log,
  Json info,
  String stage,
  Json previous,
  Object? moved,
  int start,
) async {
  final kind = stage.split('.').first;
  final savedTurn = stage.endsWith('.saved');
  final delayed = stage.endsWith('.delayed');
  final key = NovelKey(
    sourceId: SourceId('local'),
    novelId: previous['novel'] as String,
  );
  final wanted = savedTurn ? moved : previous['position'];
  BookshelfView? shelf() => widgets<BookshelfView>().firstOrNull;
  await log.measure(
    'P6.$stage.shelf',
    () async {
      runApp(ProductionApp(resolvePaths: () async => paths));
      await waitFor(() {
        final s = shelf()?.controller;
        return s != null &&
            s.shelfReady &&
            s.historyReady &&
            s.sorted.length == 2 &&
            s.progressFor(key) != null;
      }, 'shelf $kind');
    },
    since: start,
    reader: false,
  );
  final library = shelf()!.controller.repository as LocalLibraryRepository;
  final snap = shelf()!.controller.progressFor(key)!;
  check(
    snap.chapterKey.chapterId == previous['chapter'] &&
        jsonEncode(anchor(snap.position)) == jsonEncode(wanted),
    'shelf mismatch',
  );
  final bm = widgets<UserBookmarkScope>().first.repository;
  Future<void> verifyBookmark() async {
    final record = ok(
      await bm.readBookmarks(key, cancellation: token),
    ).bookmarks.single;
    check(
      record.id == previous['bookmark'] &&
          record.chapter == snap.chapterKey &&
          record.located &&
          jsonEncode(anchor(record.anchor.position)) ==
              jsonEncode(previous['position']),
      'bookmark mismatch',
    );
  }

  Future<List<Object>> audit(ReaderPosition from, ReaderPosition to) async {
    final rows = await library.db
        .customSelect('SELECT * FROM probe_writes ORDER BY rowid')
        .get();
    final result = <Object>[];
    var advanced = false;
    for (final row in rows) {
      final d = row.data;
      final a = [
        d['block_index'],
        d['block_fraction'],
        d['chapter_fraction'],
        d['block_key'],
        d['content_revision'],
      ];
      final next = jsonEncode(a) == jsonEncode(anchor(to));
      check(
        d['novel_id'] == key.novelId &&
            d['chapter_id'] == snap.chapterKey.chapterId &&
            d['completed'] == 0 &&
            (next || (!advanced && jsonEncode(a) == jsonEncode(anchor(from)))),
        'intermediate progress overwrite',
      );
      advanced = advanced || next;
      result.add(a);
    }
    if (from != to) check(advanced, 'turn never persisted');
    await library.db.customStatement('DELETE FROM probe_writes');
    return result;
  }

  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final clock = Stopwatch()..start();
  for (final pass in ['cold', 'warm']) {
    await Future<void>.delayed(
      Duration(milliseconds: delayed && pass == 'cold' ? 5000 : 450),
    );
    final card = elements().firstWhere(
      (e) =>
          e.widget.key == ValueKey(key) &&
          e.findAncestorWidgetOfExactType<BookshelfView>() != null,
    );
    final box = card.findRenderObject() as RenderBox;
    final point = box.localToGlobal(box.size.center(Offset.zero));
    final id = pass == 'cold' ? 1 : 2;
    check(
      point.dy > 0 &&
          point.dy < view.physicalSize.height / view.devicePixelRatio,
      'offscreen',
    );
    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(pointer: id, position: point, timeStamp: clock.elapsed),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await log.measure('P6.$stage.$pass', () async {
      GestureBinding.instance.handlePointerEvent(
        PointerUpEvent(pointer: id, position: point, timeStamp: clock.elapsed),
      );
      await waitFor(() {
        final c = active()?.viewportController;
        return c != null &&
            !c.isRestoring &&
            c.capture() != null &&
            visible(c, snap.position);
      }, '$stage $pass text missing');
    });
    final r = active()!,
        controller = r.viewportController!,
        p = controller.capture()!;
    check(
      r.content.key == snap.chapterKey &&
          p == snap.position &&
          !controller.usedFallback,
      '$pass wrong page',
    );
    await verifyBookmark();
    if (!savedTurn) {
      await waitFor(
        () => active()?.actions.isBookmarked?.call() == true,
        'bookmark',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 360));
    var expected = p;
    if (delayed && pass == 'warm') {
      await controller.next();
      await idle();
      expected = controller.capture()!;
      check(expected.chapterFraction > p.chapterFraction, 'turn');
      info['afterTurn'] = anchor(expected);
    }
    active()!.actions.exitToShelf!();
    await waitFor(
      () => active() == null && shelf()?.controller.shelfReady == true,
      'exit',
    );
    final saved = ok(await library.getProgress(key, cancellation: token))!;
    check(
      saved.position == expected &&
          saved.chapterKey == snap.chapterKey &&
          !saved.completed,
      'progress overwrite',
    );
    await verifyBookmark();
    info[pass] = {
      'exit': anchor(saved.position),
      'writes': await audit(p, expected),
      'bookmarkOK': true,
    };
  }
}
