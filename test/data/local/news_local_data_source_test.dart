import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:news_app_c19/data/local/cache_models.dart';
import 'package:news_app_c19/data/local/news_local_data_source.dart';
import 'package:news_app_c19/hive/hive_registrar.g.dart';
import 'package:news_app_c19/models/news_response.dart';
import 'package:news_app_c19/models/sources_response.dart';

/// The only test file that touches a real Hive database. Everything above the
/// data source is tested against a fake, so this is where the generated
/// TypeAdapters get proven.
void main() {
  late Directory tempDir;
  late Box<CachedSources> sourcesBox;
  late Box<CachedArticles> articlesBox;
  late HiveNewsLocalDataSource dataSource;

  setUpAll(() async {
    // Hive.initFlutter() asks path_provider for the documents directory, and
    // path_provider has no platform channel under `flutter test`. Hive.init
    // with an explicit path is the unit-test entry point.
    tempDir = Directory.systemTemp.createTempSync('news_app_hive_test');
    Hive.init(tempDir.path);
    // Once per FILE. A second call throws "already a TypeAdapter for typeId".
    Hive.registerAdapters();
    sourcesBox = await Hive.openBox<CachedSources>('test_sources');
    articlesBox = await Hive.openBox<CachedArticles>('test_articles');
    dataSource = HiveNewsLocalDataSource(sourcesBox, articlesBox);
  });

  setUp(() async {
    await sourcesBox.clear();
    await articlesBox.clear();
  });

  tearDownAll(() async {
    // Close before deleting, or Windows refuses to remove files Hive still holds.
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  group('sources', () {
    test('reads null for a key that was never written', () async {
      expect(await dataSource.readSources('general'), isNull);
    });

    test('round-trips a source through the generated adapter', () async {
      await dataSource.saveSources('general', [
        Source(id: 'bbc-news', name: 'BBC News', country: 'gb'),
      ]);

      final read = await dataSource.readSources('general');

      expect(read!.single.id, 'bbc-news');
      expect(read.single.name, 'BBC News');
      expect(read.single.country, 'gb');
    });

    test('round-trips a source whose every field is null', () async {
      await dataSource.saveSources('general', [Source()]);

      final read = await dataSource.readSources('general');

      expect(read!.single.id, isNull);
      expect(read.single.name, isNull);
    });

    test('keeps categories apart', () async {
      await dataSource.saveSources('general', [Source(id: 'bbc-news')]);
      await dataSource.saveSources('sports', [Source(id: 'espn')]);

      expect((await dataSource.readSources('general'))!.single.id, 'bbc-news');
      expect((await dataSource.readSources('sports'))!.single.id, 'espn');
    });

    test('a fresh write is fresh, a missing key is not', () async {
      await dataSource.saveSources('general', [Source(id: 'bbc-news')]);

      expect(dataSource.hasFreshSources('general'), isTrue);
      expect(dataSource.hasFreshSources('never-written'), isFalse);
    });

    test(
      'an entry older than the TTL is not fresh but is still readable',
      () async {
        // Fabricate the age by writing the envelope directly. Never sleep in a test.
        await sourcesBox.put(
          'general',
          CachedSources(
            sources: [Source(id: 'bbc-news')],
            savedAt: DateTime.now().subtract(const Duration(hours: 2)),
          ),
        );

        expect(dataSource.hasFreshSources('general'), isFalse);
        expect(
          (await dataSource.readSources('general'))!.single.id,
          'bbc-news',
        );
      },
    );
  });

  group('articles', () {
    test('round-trips an article with a nested source', () async {
      // The assertion that proves AdapterSpec<Source>() was needed: no box ever
      // stores a bare Source, but Article.source is one.
      await dataSource.saveArticles('bbc-news', [
        Article(
          title: 'Headline',
          source: Source(id: 'bbc-news', name: 'BBC News'),
        ),
      ]);

      final read = await dataSource.readArticles('bbc-news');

      expect(read!.single.title, 'Headline');
      expect(read.single.source!.name, 'BBC News');
    });

    test('round-trips an article with a null source', () async {
      await dataSource.saveArticles('bbc-news', [Article(title: 'Headline')]);

      final read = await dataSource.readArticles('bbc-news');

      expect(read!.single.source, isNull);
    });

    test('a fresh write is fresh, a missing key is not', () async {
      await dataSource.saveArticles('bbc-news', [Article(title: 'Headline')]);

      expect(dataSource.hasFreshArticles('bbc-news'), isTrue);
      expect(dataSource.hasFreshArticles('never-written'), isFalse);
    });
  });

  group('housekeeping', () {
    test('evictExpired drops entries past the retention window', () async {
      await sourcesBox.put(
        'ancient',
        CachedSources(
          sources: [Source(id: 'old')],
          savedAt: DateTime.now().subtract(const Duration(days: 30)),
        ),
      );
      await dataSource.saveSources('fresh', [Source(id: 'new')]);
      await articlesBox.put(
        'ancient-source',
        CachedArticles(
          articles: [Article(title: 'Old')],
          savedAt: DateTime.now().subtract(const Duration(days: 30)),
        ),
      );

      await dataSource.evictExpired();

      expect(await dataSource.readSources('ancient'), isNull);
      expect((await dataSource.readSources('fresh'))!.single.id, 'new');
      expect(await dataSource.readArticles('ancient-source'), isNull);
    });

    test('evictExpired keeps stale-but-usable entries', () async {
      // The regression test for the offline demo: eviction runs at startup, so
      // if it deleted everything past the freshness TTL it would delete exactly
      // the entries the offline fallback serves. Retention is the longer horizon.
      await sourcesBox.put(
        'stale',
        CachedSources(
          sources: [Source(id: 'yesterday')],
          savedAt: DateTime.now().subtract(const Duration(days: 2)),
        ),
      );

      await dataSource.evictExpired();

      expect(dataSource.hasFreshSources('stale'), isFalse);
      expect((await dataSource.readSources('stale'))!.single.id, 'yesterday');
    });

    test('clear empties both caches', () async {
      await dataSource.saveSources('general', [Source(id: 'bbc-news')]);
      await dataSource.saveArticles('bbc-news', [Article(title: 'Headline')]);

      await dataSource.clear();

      expect(await dataSource.readSources('general'), isNull);
      expect(await dataSource.readArticles('bbc-news'), isNull);
    });
  });
}
