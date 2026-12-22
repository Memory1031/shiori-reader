import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:shiori/data/local/book_decoder.dart';
import 'package:shiori/domain/contracts/local_book_decoder.dart';
import 'support/epub_fixtures.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiori/data/local/database/user_database.dart';
import 'package:shiori/data/local/files/app_paths.dart';
import 'package:shiori/data/local/managed_local_books.dart';
import 'package:shiori/data/local/record_codec.dart';
import 'package:shiori/data/repositories/local_reading_repository.dart';
import 'package:shiori/domain/contracts/contracts.dart';
import 'package:shiori/domain/models/models.dart';
import 'local_reading_test.dart' show ForbiddenOnline;
import 'epub_html_links_test.dart' show htmlLinkFiles;
import 'epub_front_matter_test.dart' show frontMatterFiles, page, picture;

T ok<T>(Result<T> result) => (result as Success<T>).value;
CancellationToken token() => CancellationSource().token;
Future<bool> ownershipBlockedInIsolate(String path) => Isolate.run(() {
  final connection = sqlite.sqlite3.open(path);
  try {
    connection.execute('BEGIN EXCLUSIVE');
    return false;
  } on sqlite.SqliteException catch (error) {
    return error.resultCode == 5;
  } finally {
    connection.close();
  }
});
LocalBookContent fixture(LocalImportSession session, {MediaRef? media}) {
  final chapter = LocalBookIdentity.chapter(session.key, 'txt:0');
  return LocalBookContent(
    detail: NovelDetail(
      summary: NovelSummary(
        key: session.key,
        title: 'Same title',
        cover: media,
      ),
    ),
    catalog: Catalog(
      novelKey: session.key,
      volumes: [
        Volume(
          groupId: 'body',
          chapters: [
            Chapter(
              key: chapter,
              title: 'One',
              ordinal: 0,
              volumeGroupId: 'body',
            ),
          ],
        ),
      ],
    ),
    chapters: [
      ChapterContent(
        key: chapter,
        title: 'One',
        blocks: [
          ParagraphBlock(text: 'Original offline text'),
          if (media != null) ImageBlock(media: media),
        ],
      ),
    ],
  );
}

void main() {
  late Directory temp;
  late AppPaths paths;
  late UserDatabase db;
  late ManagedLocalBooks store;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('shiori-local-test-');
    paths = AppPaths(
      support: Directory('${temp.path}/a'),
      temporary: temp,
      environment: StorageEnvironment.development,
    );
    await paths.prepare();
    db = UserDatabase(NativeDatabase(paths.userDatabase));
    store = ok(await ManagedLocalBooks.open(paths, db));
  });
  test(
    'bounded ownership wait preserves a still-active owner and staging',
    () async {
      final staging = File('${paths.localImportStaging.path}/import-live');
      await staging.writeAsString('keep');
      final result = await ManagedLocalBooks.open(
        paths,
        db,
        ownershipTimeout: const Duration(milliseconds: 100),
      );
      expect(result, isA<Failure<ManagedLocalBooks>>());
      expect(await staging.readAsString(), 'keep');
      expect(
        await ownershipBlockedInIsolate(
          '${paths.users.path}/local-books-owner.sqlite',
        ),
        isTrue,
      );
    },
  );
  test(
    'live owner excludes startup cleanup until its pending import settles',
    () async {
      final parsing = Completer<LocalImportSession>();
      final release = Completer<void>();
      final importing = store.importBook(
        bytes: Stream.value(utf8.encode('owned import')),
        format: LocalBookFormat.txt,
        parse: (session) async {
          parsing.complete(session);
          await release.future;
          return fixture(session);
        },
        addToShelf: true,
        cancellation: token(),
      );
      final session = await parsing.future;
      final secondDb = UserDatabase(NativeDatabase(paths.userDatabase));
      try {
        expect(await ManagedLocalBooks.open(paths, secondDb), isA<Failure>());
        expect(
          utf8.decode(
            await session.openOriginal().expand((bytes) => bytes).toList(),
          ),
          'owned import',
        );
        final lockPath =
            '${paths.localBooks.parent.path}/local-books-owner.sqlite';
        expect(await ownershipBlockedInIsolate(lockPath), true);
        final closing = store.close();
        expect(await ManagedLocalBooks.open(paths, secondDb), isA<Failure>());
        release.complete();
        final imported = ok(await importing).book;
        await closing;
        await store.close();
        store = ok(await ManagedLocalBooks.open(paths, db));
        expect(
          ok(
            await store.read(
              imported.content.detail.summary.key,
              cancellation: token(),
            ),
          ),
          isNotNull,
        );
        expect(
          await db.customSelect('SELECT * FROM bookshelf').get(),
          hasLength(1),
        );
      } finally {
        if (!release.isCompleted) release.complete();
        await importing;
        await secondDb.close();
      }
    },
  );
  test(
    'failed startup releases ownership without cleaning originals',
    () async {
      await store.close();
      final original = File('${paths.localBooks.path}/${'f' * 64}/original');
      await original.parent.create();
      await original.writeAsString('keep');
      final broken = UserDatabase(NativeDatabase.memory());
      await broken.customStatement('DROP TABLE local_books');
      try {
        expect(await ManagedLocalBooks.open(paths, broken), isA<Failure>());
        expect(await original.readAsString(), 'keep');
        store = ok(await ManagedLocalBooks.open(paths, db));
      } finally {
        await broken.close();
      }
    },
  );
  test(
    'ownership file links are rejected without changing their target',
    () async {
      await store.close();
      final lock = '${paths.localBooks.parent.path}/local-books-owner.sqlite';
      final target = File('${temp.path}/keep');
      await target.writeAsString('keep');
      await File(lock).delete();
      await Link(lock).create(target.path);
      expect(await ManagedLocalBooks.open(paths, db), isA<Failure>());
      expect(await target.readAsString(), 'keep');
    },
    skip: Platform.isWindows,
  );
  test('generated navigation labels survive a managed book reopen', () async {
    final imported = ok(
      await store.importBook(
        bytes: Stream.value(
          zipFiles(
            frontMatterFiles({
              'cover': page('未知', picture, type: 'cover'),
              'title': page('标题', '<p>离线星空 1</p><p>测试作者</p>'),
              'a': page('A', '<p>First.</p>'),
              'source': page('Title page', '<p>Original.</p>'),
              'b': page('B', '<p>Next.</p>'),
            }),
          ),
        ),
        format: LocalBookFormat.epub,
        parse: (session) => const BookDecoder().decode(
          session,
          format: LocalBookFormat.epub,
          filename: 'fixture.epub',
          cancellation: token(),
          chooseEncoding: (_) async => TxtEncoding.utf8,
        ),
        cancellation: token(),
      ),
    ).book;
    await store.close();
    store = ok(await ManagedLocalBooks.open(paths, db));
    final reopened = ok(
      await store.read(
        imported.content.detail.summary.key,
        cancellation: token(),
      ),
    )!;
    final navigation = reopened.content.navigation;
    expect(navigation[0].generatedLabel, LocalNavigationLabel.cover);
    expect(navigation[1].generatedLabel, LocalNavigationLabel.titlePage);
    expect(navigation[3].title, navigation[1].title);
    expect(navigation[3].generatedLabel, isNull);
    expect(reopened.content.chapters, imported.content.chapters);
  });

  test(
    'EPUB manifest limit remains separate from the larger TXT budget',
    () async {
      final imported = ok(
        await store.importBook(
          bytes: Stream.value(zipFiles(epubFiles())),
          format: LocalBookFormat.epub,
          parse: (session) => const BookDecoder().decode(
            session,
            format: LocalBookFormat.epub,
            filename: 'fixture.epub',
            cancellation: token(),
            chooseEncoding: (_) async => TxtEncoding.utf8,
          ),
          cancellation: token(),
        ),
      ).book;
      final key = imported.content.detail.summary.key;
      final file = File(
        '${paths.localBooks.path}/${key.novelId}/manifest.json',
      );
      final writer = await file.open(mode: FileMode.append);
      try {
        await writer.truncate(ManagedLocalBooks.maxManifestBytes + 1);
      } finally {
        await writer.close();
      }
      final result = await store.read(key, cancellation: token());
      expect((result as Failure).failure.kind, FailureKind.tooLarge);
    },
  );

  test(
    'unchanged manifest reuses decoded record and changed file is revalidated',
    () async {
      final imported = ok(
        await store.importBook(
          bytes: Stream.value(utf8.encode('cache test')),
          format: LocalBookFormat.txt,
          parse: (session) async => fixture(session),
          cancellation: token(),
        ),
      ).book;
      final key = imported.content.detail.summary.key;
      final first = ok(await store.read(key, cancellation: token()));
      final second = ok(await store.read(key, cancellation: token()));
      expect(identical(first, second), isTrue);
      final manifest = File(
        '${paths.localBooks.path}/${key.novelId}/manifest.json',
      );
      await manifest.writeAsString(' ', mode: FileMode.append, flush: true);
      expect(
        await store.read(key, cancellation: token()),
        isA<Failure<LocalBookRecord?>>(),
      );
    },
  );

  tearDown(() async {
    await store.close();
    await db.close();
    await temp.delete(recursive: true);
  });
  test(
    'existing import gains authored rendition without changing stored chapter identity',
    () async {
      final files = epubFiles(ncx: true);
      files['OPS/text/a.xhtml'] = utf8.encode(
        '<html><head><title>Title</title><style>.column{float:right;color:blue;}</style></head><body><div class="column"><p>A</p><p>B</p></div></body></html>',
      );
      final imported = ok(
        await store.importBook(
          bytes: Stream.value(zipFiles(files)),
          format: LocalBookFormat.epub,
          cancellation: token(),
          parse: (session) => const BookDecoder().decode(
            session,
            format: LocalBookFormat.epub,
            filename: 'fixture.epub',
            cancellation: token(),
            chooseEncoding: (_) async => TxtEncoding.utf8,
          ),
        ),
      ).book;
      final chapter = imported.content.chapters.first;
      await store.close();
      store = ok(await ManagedLocalBooks.open(paths, db));
      final rendition = ok(
        await store.loadPagePresentation(chapter.key, cancellation: token()),
      );
      expect(rendition, contains('float:right'));
      expect(rendition, contains('<p>A</p><p>B</p>'));
      final reread = ok(
        await store.read(chapter.key.novelKey, cancellation: token()),
      )!;
      expect(
        reread.content.chapters.first.contentRevision,
        chapter.contentRevision,
      );
      expect(
        ok(
          await store.loadPagePresentation(
            imported.content.chapters.last.key,
            cancellation: token(),
          ),
        ),
        isNull,
      );
    },
  );

  test(
    'existing import derives positioned SVG links without a semantic reparse',
    () async {
      final files = epubFiles(ncx: true);
      files['OPS/text/a.xhtml'] = utf8.encode(
        '''<html><head><title>目录</title></head>
<body style="margin:0;padding:0;"><div>
<svg style="margin:0;padding:0;" xmlns="http://www.w3.org/2000/svg"
 xmlns:xlink="http://www.w3.org/1999/xlink" version="1.1"
 width="100%" height="100%" viewBox="0 0 1440 2048">
<image width="1440" height="2048" xlink:href="../images/%E6%98%9F%20%E7%A9%BA.png"/>
<a xlink:href="b.xhtml" target="_top">
<rect x="245" y="715" width="684" height="114" fill-opacity="0.0"/>
<text x="275" y="795" font-size="35" font-family="sans-serif">第１话　测试章节</text>
<title>第１话　测试章节</title>
</a>
</svg></div></body></html>''',
      );
      files['OPS/text/b.xhtml'] = utf8.encode(
        '''<html><body><svg xmlns="http://www.w3.org/2000/svg"
 xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 1440 2048">
<image width="1440" height="2048" xlink:href="../images/%E6%98%9F%20%E7%A9%BA.png"/>
<text x="275" y="795">第１话　测试章节</text>
</svg></body></html>''',
      );
      final imported = ok(
        await store.importBook(
          bytes: Stream.value(zipFiles(files)),
          format: LocalBookFormat.epub,
          cancellation: token(),
          parse: (session) => const BookDecoder().decode(
            session,
            format: LocalBookFormat.epub,
            filename: 'fixture.epub',
            cancellation: token(),
            chooseEncoding: (_) async => TxtEncoding.utf8,
          ),
        ),
      ).book;
      final chapter = imported.content.chapters.first;
      final titlePage = imported.content.chapters.last;
      expect(
        ok(
          await store.loadPagePresentation(
            titlePage.key,
            cancellation: token(),
          ),
        ),
        contains('shiori-svg-page'),
      );
      final original = File(
        '${paths.localBooks.path}/${chapter.key.novelKey.novelId}/original',
      );
      final hiddenOriginal = File('${original.path}.hidden');
      await original.rename(hiddenOriginal.path);
      // The no-link SVG title page must use the already-derived hotspot table
      // instead of reading and parsing the immutable original again.
      expect(
        ok(await store.loadContentLinks(titlePage.key, cancellation: token())),
        isEmpty,
      );
      await hiddenOriginal.rename(original.path);
      final manifestFile = File(
        '${paths.localBooks.path}/${chapter.key.novelKey.novelId}/manifest.json',
      );
      final manifest =
          jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
      // Previously imported manifest: no hotspots, no persisted renditions.
      manifest['links'] = <Object>[];
      manifest['presentationHash'] = null;
      manifest.remove('svgHotspotsScanned');
      await File(
        '${paths.localBooks.path}/${chapter.key.novelKey.novelId}/presentations.json',
      ).delete();
      final oldManifest = utf8.encode(jsonEncode(manifest));
      await manifestFile.writeAsBytes(oldManifest, flush: true);
      await db.customStatement(
        'UPDATE local_books SET manifest_hash=?,parser_version=12 WHERE digest=?',
        [sha256.convert(oldManifest).toString(), chapter.key.novelKey.novelId],
      );
      await store.close();
      store = ok(await ManagedLocalBooks.open(paths, db));
      final rendition = ok(
        await store.loadPagePresentation(chapter.key, cancellation: token()),
      )!;
      expect(rendition, contains('data:image/png;base64,'));
      expect(RegExp('第１话　测试章节').allMatches(rendition).length, 1);
      final reread = ok(
        await store.read(chapter.key.novelKey, cancellation: token()),
      )!;
      expect(reread.content.links, isEmpty);
      expect(
        reread.content.chapters.first.contentRevision,
        chapter.contentRevision,
      );
      final links = ok(
        await LocalReadingRepository(
          local: store,
          online: ForbiddenOnline(),
        ).loadContentLinks(chapter.key, cancellation: token()),
      );
      expect(links.where((link) => link.region != null), hasLength(1));
      expect(links.single.target, reread.content.chapters.last.key);
      await original.rename(hiddenOriginal.path);
      expect(
        ok(await store.loadContentLinks(titlePage.key, cancellation: token())),
        isEmpty,
      );
      await hiddenOriginal.rename(original.path);

      ok(
        await store.reparseBook(
          chapter.key.novelKey,
          chooseEncoding: (_) async => TxtEncoding.utf8,
          cancellation: token(),
        ),
      );
      await store.close();
      store = ok(await ManagedLocalBooks.open(paths, db));
      final currentRecord = ok(
        await store.read(chapter.key.novelKey, cancellation: token()),
      )!;
      // The reparse persists the hotspot found by its presentation parse,
      // and reading it back neither duplicates it nor needs the original.
      expect(
        currentRecord.content.links.where((link) => link.region != null),
        hasLength(1),
      );
      await original.rename(hiddenOriginal.path);
      final currentLinks = ok(
        await store.loadContentLinks(chapter.key, cancellation: token()),
      );
      await hiddenOriginal.rename(original.path);
      expect(currentLinks.where((link) => link.region != null), hasLength(1));

      final bundle =
          (await db
                  .customSelect(
                    'SELECT active_bundle FROM local_books WHERE digest=?',
                    variables: [Variable(chapter.key.novelKey.novelId)],
                  )
                  .getSingle())
              .read<String>('active_bundle');
      final bundleManifest = File(
        '${paths.localBooks.path}/${chapter.key.novelKey.novelId}/revisions/$bundle/manifest.json',
      );
      final bundleData =
          jsonDecode(await bundleManifest.readAsString())
              as Map<String, dynamic>;
      // An older bundle: renditions persisted, hotspots never scanned.
      bundleData['links'] = <Object>[];
      bundleData.remove('svgHotspotsScanned');
      final oldBundle = utf8.encode(jsonEncode(bundleData));
      await bundleManifest.writeAsBytes(oldBundle, flush: true);
      await db.customStatement(
        'UPDATE local_books SET manifest_hash=?,parser_version=12 WHERE digest=?',
        [sha256.convert(oldBundle).toString(), chapter.key.novelKey.novelId],
      );
      await store.close();
      store = ok(await ManagedLocalBooks.open(paths, db));
      final bundledLinks = ok(
        await LocalReadingRepository(
          local: store,
          online: ForbiddenOnline(),
        ).loadContentLinks(chapter.key, cancellation: token()),
      );
      expect(bundledLinks.where((link) => link.region != null), hasLength(1));
    },
  );

  test(
    'legacy SVG scan retains matching hotspots after a stale page request',
    () async {
      final files = epubFiles(ncx: true);
      files['OPS/text/a.xhtml'] = utf8.encode(
        '''<html><body><svg xmlns="http://www.w3.org/2000/svg"
 xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 1440 2048">
<image width="1440" height="2048" xlink:href="../images/%E6%98%9F%20%E7%A9%BA.png"/>
<text x="275" y="795">旧扉页</text></svg></body></html>''',
      );
      files['OPS/text/b.xhtml'] = utf8.encode(
        '''<html><body><svg xmlns="http://www.w3.org/2000/svg"
 xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 1440 2048">
<image width="1440" height="2048" xlink:href="../images/%E6%98%9F%20%E7%A9%BA.png"/>
<a xlink:href="a.xhtml"><rect x="245" y="715" width="684" height="114"
 fill-opacity="0.0"/><text x="275" y="795">回到扉页</text></a>
</svg></body></html>''',
      );
      final imported = ok(
        await store.importBook(
          bytes: Stream.value(zipFiles(files)),
          format: LocalBookFormat.epub,
          cancellation: token(),
          parse: (session) => const BookDecoder().decode(
            session,
            format: LocalBookFormat.epub,
            filename: 'fixture.epub',
            cancellation: token(),
            chooseEncoding: (_) async => TxtEncoding.utf8,
          ),
        ),
      ).book;
      final key = imported.content.detail.summary.key;
      final a = imported.content.chapters.first;
      final b = imported.content.chapters.last;
      ok(
        await store.reparseBook(
          key,
          chooseEncoding: (_) async => TxtEncoding.utf8,
          cancellation: token(),
        ),
      );
      final bundle =
          (await db
                  .customSelect(
                    'SELECT active_bundle FROM local_books WHERE digest=?',
                    variables: [Variable(key.novelId)],
                  )
                  .getSingle())
              .read<String>('active_bundle');
      final manifestFile = File(
        '${paths.localBooks.path}/${key.novelId}/revisions/$bundle/manifest.json',
      );
      final manifest =
          jsonDecode(await manifestFile.readAsString()) as Map<String, dynamic>;
      final chapters = manifest['chapters'] as List;
      chapters[0] = RecordCodec.chapter(
        ChapterContent(key: a.key, title: '旧版扉页标题', blocks: a.blocks),
      );
      manifest['links'] = <Object>[];
      manifest.remove('svgHotspotsScanned');
      final oldBundle = utf8.encode(jsonEncode(manifest));
      await manifestFile.writeAsBytes(oldBundle, flush: true);
      await db.customStatement(
        'UPDATE local_books SET manifest_hash=?,parser_version=12 WHERE digest=?',
        [sha256.convert(oldBundle).toString(), key.novelId],
      );
      await store.close();
      store = ok(await ManagedLocalBooks.open(paths, db));
      final original = File('${paths.localBooks.path}/${key.novelId}/original');
      final hiddenOriginal = File('${original.path}.hidden');

      for (final first in [a.key, b.key]) {
        final firstLinks = ok(
          await store.loadContentLinks(first, cancellation: token()),
        );
        expect(
          firstLinks.where((link) => link.region != null),
          first == b.key ? hasLength(1) : isEmpty,
        );
        await original.rename(hiddenOriginal.path);
        final second = first == a.key ? b.key : a.key;
        final secondLinks = ok(
          await store.loadContentLinks(second, cancellation: token()),
        );
        expect(
          secondLinks.where((link) => link.region != null),
          second == b.key ? hasLength(1) : isEmpty,
        );
        await hiddenOriginal.rename(original.path);
        await store.close();
        store = ok(await ManagedLocalBooks.open(paths, db));
      }
    },
  );

  test(
    'linkless SVG scans once for current and legacy presentations',
    () async {
      final files = epubFiles(ncx: true);
      files['OPS/text/a.xhtml'] = utf8.encode(
        '''<html><body><svg xmlns="http://www.w3.org/2000/svg"
      viewBox="0 0 1440 2048"><image width="1440" height="2048"
      href="../images/%E6%98%9F%20%E7%A9%BA.png"/>
      <text x="275" y="795">无链接的扉页</text></svg></body></html>''',
      );
      final imported = ok(
        await store.importBook(
          bytes: Stream.value(zipFiles(files)),
          format: LocalBookFormat.epub,
          cancellation: token(),
          parse: (session) => const BookDecoder().decode(
            session,
            format: LocalBookFormat.epub,
            filename: 'fixture.epub',
            cancellation: token(),
            chooseEncoding: (_) async => TxtEncoding.utf8,
          ),
        ),
      ).book;
      final chapter = imported.content.chapters.first;
      final key = chapter.key.novelKey;
      final original = File('${paths.localBooks.path}/${key.novelId}/original');
      final hiddenOriginal = File('${original.path}.hidden');
      expect(
        ok(
          await store.loadPagePresentation(chapter.key, cancellation: token()),
        ),
        contains('shiori-svg-page'),
      );
      await original.rename(hiddenOriginal.path);
      expect(
        ok(await store.loadContentLinks(chapter.key, cancellation: token())),
        isEmpty,
      );
      await hiddenOriginal.rename(original.path);

      // A persisted old bundle can lack a link side table. Its first fallback
      // scan is also conclusive when it finds no hotspots.
      ok(
        await store.reparseBook(
          key,
          chooseEncoding: (_) async => TxtEncoding.utf8,
          cancellation: token(),
        ),
      );
      await store.close();
      store = ok(await ManagedLocalBooks.open(paths, db));
      expect(
        ok(await store.loadContentLinks(chapter.key, cancellation: token())),
        isEmpty,
      );
      await original.rename(hiddenOriginal.path);
      expect(
        ok(await store.loadContentLinks(chapter.key, cancellation: token())),
        isEmpty,
      );
      await hiddenOriginal.rename(original.path);

      await db.customStatement(
        'UPDATE local_books SET parser_version=12 WHERE digest=?',
        [key.novelId],
      );
      await store.close();
      store = ok(await ManagedLocalBooks.open(paths, db));
      expect(
        ok(
          await store.loadPagePresentation(chapter.key, cancellation: token()),
        ),
        contains('shiori-svg-page'),
      );
      expect(
        ok(await store.loadContentLinks(chapter.key, cancellation: token())),
        isEmpty,
      );
      await original.rename(hiddenOriginal.path);
      expect(
        ok(await store.loadContentLinks(chapter.key, cancellation: token())),
        isEmpty,
      );
      await hiddenOriginal.rename(original.path);
    },
  );

  Future<Result<LocalBookImportResult>> add(
    String text, {
    LocalBookParser? parse,
    CancellationToken? cancellation,
  }) => store.importBook(
    bytes: Stream.value(utf8.encode(text)),
    format: LocalBookFormat.txt,
    parse: parse ?? (s) async => fixture(s),
    cancellation: cancellation ?? token(),
  );

  test(
    'duplicate bytes skip parser; same title different bytes keep distinct identity',
    () async {
      final firstImport = ok(await add('a'));
      final duplicateImport = ok(
        await add('a', parse: (_) => throw StateError('Must not parse twice')),
      );
      final secondImport = ok(await add('b'));
      expect(firstImport.disposition, LocalBookImportDisposition.created);
      expect(duplicateImport.disposition, LocalBookImportDisposition.existing);
      expect(secondImport.disposition, LocalBookImportDisposition.created);
      final first = firstImport.book;
      final duplicate = duplicateImport.book;
      final second = secondImport.book;
      expect(
        first.content.detail.summary.key,
        duplicate.content.detail.summary.key,
      );
      expect(first.importedAt, duplicate.importedAt);
      expect(
        first.content.detail.summary.key,
        isNot(second.content.detail.summary.key),
      );
      expect(
        await db.customSelect('SELECT * FROM local_books').get(),
        hasLength(2),
      );
      expect(await paths.localImportStaging.list().toList(), isEmpty);
    },
  );

  test(
    'SQL transaction failure rolls back published directory and can retry',
    () async {
      await db.customStatement(
        "CREATE TRIGGER fail_import BEFORE INSERT ON local_books BEGIN SELECT RAISE(ABORT,'test'); END",
      );
      expect(await add('a'), isA<Failure<LocalBookImportResult>>());
      expect(await paths.localBooks.list().toList(), isEmpty);
      expect(await paths.localImportStaging.list().toList(), isEmpty);
      await db.customStatement('DROP TRIGGER fail_import');
      expect(await add('a'), isA<Success<LocalBookImportResult>>());
    },
  );

  test('parser and media IO failures do not publish a half book', () async {
    expect(
      await add('a', parse: (_) => throw const FormatException('broken')),
      isA<Failure<LocalBookImportResult>>(),
    );
    expect(
      await add(
        'b',
        parse: (s) async {
          await s.writeMedia(
            Stream.error(const FileSystemException('disk full')),
          );
          return fixture(s);
        },
      ),
      isA<Failure<LocalBookImportResult>>(),
    );
    expect(await db.customSelect('SELECT * FROM local_books').get(), isEmpty);
    expect(await paths.localBooks.list().toList(), isEmpty);
    expect(await paths.localImportStaging.list().toList(), isEmpty);
  });

  test(
    'cancellation interrupts stalled input and cancellation before publish rolls back',
    () async {
      final source = CancellationSource();
      final listening = Completer<void>();
      final input = StreamController<List<int>>(onListen: listening.complete);
      final result = store.importBook(
        bytes: input.stream,
        format: LocalBookFormat.txt,
        parse: (s) async => fixture(s),
        cancellation: source.token,
      );
      await listening.future;
      source.cancel();
      expect((await result).isCancelled, isTrue);
      await input.close();
      final later = CancellationSource();
      expect(
        (await add(
          'a',
          cancellation: later.token,
          parse: (s) async {
            later.cancel();
            return fixture(s);
          },
        )).isCancelled,
        isTrue,
      );
      expect(await db.customSelect('SELECT * FROM local_books').get(), isEmpty);
    },
  );

  test(
    'restart recovers staged and renamed but uncommitted imports, preserves committed data',
    () async {
      final saved = ok(await add('a')).book;
      final orphan = sha256.convert([99]).toString();
      await Directory('${paths.localBooks.path}/$orphan').create();
      await Directory(
        '${paths.localImportStaging.path}/import-interrupted',
      ).create();
      await store.close();
      await db.close();
      db = UserDatabase(NativeDatabase(paths.userDatabase));
      store = ok(await ManagedLocalBooks.open(paths, db));
      expect(
        ok(
          await store.read(
            saved.content.detail.summary.key,
            cancellation: token(),
          ),
        )!.content.chapters,
        saved.content.chapters,
      );
      expect(await paths.localBooks.list().toList(), hasLength(1));
      expect(await paths.localImportStaging.list().toList(), isEmpty);
    },
  );

  test(
    'root relocation preserves chapter/block keys and media bytes',
    () async {
      final saved = ok(
        await add(
          'a',
          parse: (s) async {
            expect(
              await s.openOriginal().expand((b) => b).toList(),
              utf8.encode('a'),
            );
            return fixture(
              s,
              media: await s.writeMedia(Stream.value([1, 2, 3])),
            );
          },
        ),
      ).book;
      await store.close();
      await db.close();
      await Directory('${temp.path}/a').rename('${temp.path}/b');
      paths = AppPaths(
        support: Directory('${temp.path}/b'),
        temporary: temp,
        environment: StorageEnvironment.development,
      );
      db = UserDatabase(NativeDatabase(paths.userDatabase));
      store = ok(await ManagedLocalBooks.open(paths, db));
      final reopened = ok(
        await store.read(
          saved.content.detail.summary.key,
          cancellation: token(),
        ),
      )!;
      expect(reopened.content.chapters, saved.content.chapters);
      expect(
        ok(
          await store.readMedia(
            reopened.content.detail.summary.cover!,
            cancellation: token(),
          ),
        ),
        [1, 2, 3],
      );
    },
  );

  test('disposable clear and bookshelf removal preserve owned files', () async {
    final saved = ok(await add('a')).book;
    await db.customStatement(
      "INSERT INTO bookshelf VALUES('local',?,'fixture',1,1)",
      [saved.content.detail.summary.key.novelId],
    );
    await db.customStatement('DELETE FROM bookshelf');
    await paths.disposable.delete(recursive: true);
    expect(
      ok(
        await store.read(
          saved.content.detail.summary.key,
          cancellation: token(),
        ),
      ),
      isNotNull,
    );
    expect(
      await File(
        '${paths.localBooks.path}/${saved.content.detail.summary.key.novelId}/original',
      ).readAsString(),
      'a',
    );
  });

  test(
    'unmanaged references and traversal are rejected; corrupt media never delivered',
    () async {
      expect(
        await add(
          'bad',
          parse: (s) async => fixture(
            s,
            media: MediaRef(
              sourceId: LocalBookIdentity.sourceId,
              mediaId: '../outside',
            ),
          ),
        ),
        isA<Failure<LocalBookImportResult>>(),
      );
      final saved = ok(
        await add(
          'a',
          parse: (s) async =>
              fixture(s, media: await s.writeMedia(Stream.value([1, 2, 3]))),
        ),
      ).book;
      final ref = saved.content.detail.summary.cover!;
      await File('${paths.localBooks.path}/${ref.mediaId}').writeAsBytes([9]);
      expect(await store.readMedia(ref, cancellation: token()), isA<Failure>());
      expect(
        await store.readMedia(
          MediaRef(sourceId: LocalBookIdentity.sourceId, mediaId: '../outside'),
          cancellation: token(),
        ),
        isA<Failure>(),
      );
    },
  );

  test('v2 migration retains shelf and prefetch settings', () async {
    await store.close();
    await db.close();
    final snapshot =
        jsonDecode(
              File(
                'lib/data/local/database/schemas/user/drift_schema_v2.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final old = UserDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          for (final entity in snapshot['fixed_sql'] as List) {
            raw.execute(
              (entity['sql'] as List).singleWhere(
                    (s) => s['dialect'] == 'sqlite',
                  )['sql']
                  as String,
            );
          }
          raw.execute("INSERT INTO bookshelf VALUES('s','n','keep',1,1)");
          raw.execute('INSERT INTO prefetch_settings VALUES(1,1,0)');
          raw.execute('PRAGMA user_version=2');
        },
      ),
    );
    try {
      expect(
        await old.customSelect('SELECT * FROM local_books').get(),
        isEmpty,
      );
      expect(
        (await old
                .customSelect('SELECT summary_json FROM bookshelf')
                .getSingle())
            .data['summary_json'],
        'keep',
      );
      expect(
        (await old
                .customSelect('SELECT next_enabled FROM prefetch_settings')
                .getSingle())
            .data['next_enabled'],
        0,
      );
    } finally {
      await old.close();
    }
  });

  test('oversized media rolls back and never exceeds its byte limit', () async {
    final chunk = List<int>.filled(1024 * 1024, 0);
    final result = await add(
      'large',
      parse: (s) async {
        await s.writeMedia(
          Stream.fromIterable(List.generate(33, (_) => chunk)),
        );
        return fixture(s);
      },
    );
    expect((result as Failure).failure.kind, FailureKind.tooLarge);
    expect(await paths.localImportStaging.list().toList(), isEmpty);
    expect(await db.customSelect('SELECT * FROM local_books').get(), isEmpty);
  });

  group('persisted EPUB artifacts', () {
    // An SVG title page with one hotspot, a linkless SVG page and plain text.
    Map<String, List<int>> svgBook() {
      final files = epubFiles(ncx: true);
      files['OPS/text/a.xhtml'] = utf8.encode(
        '''<html><body><svg xmlns="http://www.w3.org/2000/svg"
 xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 1440 2048">
<image width="1440" height="2048" xlink:href="../images/%E6%98%9F%20%E7%A9%BA.png"/>
<a xlink:href="b.xhtml"><rect x="245" y="715" width="684" height="114"
 fill-opacity="0.0"/><text x="275" y="795">第１话</text></a>
</svg></body></html>''',
      );
      files['OPS/text/b.xhtml'] = utf8.encode(
        '''<html><body><svg xmlns="http://www.w3.org/2000/svg"
 viewBox="0 0 1440 2048"><image width="1440" height="2048"
 href="../images/%E6%98%9F%20%E7%A9%BA.png"/>
<text x="275" y="795">无链接的扉页</text></svg></body></html>''',
      );
      return files;
    }

    Future<LocalBookRecord> importEpub(Map<String, List<int>> files) async =>
        ok(
          await store.importBook(
            bytes: Stream.value(zipFiles(files)),
            format: LocalBookFormat.epub,
            cancellation: token(),
            parse: (session) => const BookDecoder().decode(
              session,
              format: LocalBookFormat.epub,
              filename: 'fixture.epub',
              cancellation: token(),
              chooseEncoding: (_) async => TxtEncoding.utf8,
            ),
          ),
        ).book;

    Directory root(NovelKey key) =>
        Directory('${paths.localBooks.path}/${key.novelId}');

    Future<Map<String, dynamic>> manifestAt(File file) async =>
        jsonDecode(await file.readAsString()) as Map<String, dynamic>;

    test(
      'HTML anchor identities survive import, cold open and reparse',
      () async {
        final imported = await importEpub(htmlLinkFiles());
        final key = imported.content.detail.summary.key;
        final source = imported.content.chapters.first.key;
        final first = imported.content.links.first;
        expect(first.presentationId, 0);
        expect(first.targetOffset, greaterThan(0));
        await store.close();
        await db.close();
        db = UserDatabase(NativeDatabase(paths.userDatabase));
        store = ok(await ManagedLocalBooks.open(paths, db));
        final reopened = ok(
          await store.loadContentLinks(source, cancellation: token()),
        );
        expect(reopened.first.toJson(), first.toJson());
        final page = ok(
          await store.loadPagePresentation(source, cancellation: token()),
        )!;
        expect(page, contains('href="https://shiori.invalid/link/0"'));
        expect(page, isNot(contains('b.xhtml#b')));
        ok(
          await store.reparseBook(
            key,
            chooseEncoding: (_) async => TxtEncoding.utf8,
            cancellation: token(),
          ),
        );
        expect(
          ok(
            await store.loadContentLinks(source, cancellation: token()),
          ).first.toJson(),
          first.toJson(),
        );
        expect(
          ok(await store.loadPagePresentation(source, cancellation: token())),
          page,
        );
      },
    );

    test(
      'import writes the same pinned artifacts a reparse of it publishes',
      () async {
        final imported = await importEpub(svgBook());
        final key = imported.content.detail.summary.key;
        final presentations = File('${root(key).path}/presentations.json');
        final manifestFile = File('${root(key).path}/manifest.json');
        // Written by the import itself, before any read of the book.
        expect(await presentations.exists(), isTrue);
        final manifest = await manifestAt(manifestFile);
        expect(
          manifest['presentationHash'],
          sha256.convert(await presentations.readAsBytes()).toString(),
        );
        expect(manifest['svgHotspotsScanned'], isTrue);
        expect(
          imported.content.links.where((link) => link.region != null),
          hasLength(1),
        );
        final importedPresentations = await presentations.readAsBytes();
        final importedManifest = await manifestFile.readAsBytes();

        ok(
          await store.reparseBook(
            key,
            chooseEncoding: (_) async => TxtEncoding.utf8,
            cancellation: token(),
          ),
        );
        final bundle =
            (await db
                    .customSelect(
                      'SELECT active_bundle FROM local_books WHERE digest=?',
                      variables: [Variable(key.novelId)],
                    )
                    .getSingle())
                .read<String>('active_bundle');
        final published = '${root(key).path}/revisions/$bundle';
        expect(
          await File('$published/presentations.json').readAsBytes(),
          importedPresentations,
        );
        expect(
          await File('$published/manifest.json').readAsBytes(),
          importedManifest,
        );
        // The reparse retires the import's root artifacts.
        expect(await presentations.exists(), isFalse);
        expect(await manifestFile.exists(), isFalse);
      },
    );

    test(
      'an empty presentation map is persisted and trusted over the original',
      () async {
        final imported = await importEpub(epubFiles(ncx: true));
        final key = imported.content.detail.summary.key;
        final presentations = File('${root(key).path}/presentations.json');
        expect(await presentations.readAsString(), '{}');
        expect(
          (await manifestAt(
            File('${root(key).path}/manifest.json'),
          ))['presentationHash'],
          sha256.convert(utf8.encode('{}')).toString(),
        );
        await store.close();
        store = ok(await ManagedLocalBooks.open(paths, db));
        final original = File('${root(key).path}/original');
        await original.rename('${original.path}.hidden');
        for (final chapter in imported.content.chapters) {
          expect(
            ok(
              await store.loadPagePresentation(
                chapter.key,
                cancellation: token(),
              ),
            ),
            isNull,
          );
          expect(
            await store.loadContentLinks(chapter.key, cancellation: token()),
            isA<Success<List<LocalContentLink>>>(),
          );
        }
      },
    );

    test(
      'renditions the presentation parse rejects persist nothing for them',
      () async {
        // The decoder accepted the book, but its renditions are unavailable,
        // e.g. beyond their size limit: the import still succeeds.
        final imported = ok(
          await store.importBook(
            bytes: Stream.value(utf8.encode('accepted, not renderable')),
            format: LocalBookFormat.epub,
            parse: (session) async => fixture(session),
            cancellation: token(),
          ),
        ).book;
        final key = imported.content.detail.summary.key;
        expect(
          await File('${root(key).path}/presentations.json').exists(),
          isFalse,
        );
        final manifest = await manifestAt(
          File('${root(key).path}/manifest.json'),
        );
        expect(manifest['presentationHash'], isNull);
        expect(manifest.containsKey('svgHotspotsScanned'), isFalse);
        expect(
          ok(await store.read(key, cancellation: token()))!.content.chapters,
          hasLength(1),
        );
      },
    );

    test(
      'tampered persisted presentations fail their pinned checksum',
      () async {
        final imported = await importEpub(svgBook());
        final key = imported.content.detail.summary.key;
        final chapter = imported.content.chapters.first;
        final presentations = File('${root(key).path}/presentations.json');
        final bytes = await presentations.readAsBytes();
        // Same length, different content.
        bytes[bytes.length ~/ 2] ^= 0x01;
        await presentations.writeAsBytes(bytes, flush: true);
        await store.close();
        store = ok(await ManagedLocalBooks.open(paths, db));
        final original = File('${root(key).path}/original');
        await original.rename('${original.path}.hidden');
        final result = await store.loadPagePresentation(
          chapter.key,
          cancellation: token(),
        );
        expect((result as Failure<String?>).failure.kind, FailureKind.parse);
      },
    );

    test('a cold first read after import never needs the original', () async {
      final imported = await importEpub(svgBook());
      final key = imported.content.detail.summary.key;
      final a = imported.content.chapters.first;
      final b = imported.content.chapters.last;
      await store.close();
      store = ok(await ManagedLocalBooks.open(paths, db));
      final original = File('${root(key).path}/original');
      // Any extraction reads the original, so hiding it proves there is none.
      await original.rename('${original.path}.hidden');
      final links = LocalReadingRepository(
        local: store,
        online: ForbiddenOnline(),
      );
      // The linkless page first, so no hotspot on it can satisfy the scan.
      expect(
        ok(await store.loadPagePresentation(b.key, cancellation: token())),
        contains('shiori-svg-page'),
      );
      expect(
        ok(await links.loadContentLinks(b.key, cancellation: token())),
        isEmpty,
      );
      expect(
        ok(await store.loadPagePresentation(a.key, cancellation: token())),
        contains('shiori-svg-page'),
      );
      final hotspots = ok(
        await links.loadContentLinks(a.key, cancellation: token()),
      ).where((link) => link.region != null);
      expect(hotspots, hasLength(1));
      expect(hotspots.single.target, b.key);
    });

    test(
      'reading presentations reuses the manifest the record was decoded from',
      () async {
        final imported = await importEpub(svgBook());
        final key = imported.content.detail.summary.key;
        final chapter = imported.content.chapters.first;
        // Reparsed bundles are where presentations used to be validated by
        // decoding the manifest a second time.
        ok(
          await store.reparseBook(
            key,
            chooseEncoding: (_) async => TxtEncoding.utf8,
            cancellation: token(),
          ),
        );
        await store.close();
        store = ok(await ManagedLocalBooks.open(paths, db));
        final bundle =
            (await db
                    .customSelect(
                      'SELECT active_bundle FROM local_books WHERE digest=?',
                      variables: [Variable(key.novelId)],
                    )
                    .getSingle())
                .read<String>('active_bundle');
        final manifest = File(
          '${root(key).path}/revisions/$bundle/manifest.json',
        );
        // Use a whole-second timestamp and the same stat API as the cache;
        // lastModified() can expose a different precision on some platforms.
        await manifest.setLastModified(DateTime.utc(2025));
        final originalStat = await manifest.stat();
        // Decode once, as a read before the Reader opens does.
        ok(await store.read(key, cancellation: token()));
        // Same size and time keep the decoded record current, but any second
        // read of the manifest would now fail its checksum.
        await manifest.writeAsBytes(
          List.filled(originalStat.size, 0x20),
          flush: true,
        );
        await manifest.setLastModified(originalStat.modified);
        final restoredStat = await manifest.stat();
        expect(restoredStat.modified, originalStat.modified);
        expect(restoredStat.size, originalStat.size);
        expect(
          ok(
            await store.loadPagePresentation(
              chapter.key,
              cancellation: token(),
            ),
          ),
          contains('shiori-svg-page'),
        );
      },
    );
  });
}
