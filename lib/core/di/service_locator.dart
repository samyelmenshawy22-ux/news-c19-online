import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:news_app_c19/core/dio_client.dart';
import 'package:news_app_c19/data/local/cache_models.dart';
import 'package:news_app_c19/data/local/news_local_data_source.dart';
import 'package:news_app_c19/data/repositories/news_repository.dart';
import 'package:news_app_c19/data/services/news_api_service.dart';

/// The one container the app resolves dependencies from.
///
/// Asking `getIt<NewsRepository>()` returns whatever was registered for that
/// *type*. Nobody names `NewsRepositoryImpl`, so nobody has to know it needs a
/// dio, an api service and two Hive boxes to exist.
final GetIt getIt = GetIt.instance;

/// Builds the whole object graph, once, at startup.
///
/// Ordering contract: `Hive.initFlutter()` and `Hive.registerAdapters()` must
/// already have run — see `main()`. This function opens boxes; it does not
/// initialise Hive itself, because "where the database files live" is a
/// platform question and this file should stay usable from a test.
Future<void> setupServiceLocator() async {
  // --- registerSingleton: an instance we built here and now hand over. ------
  // Opening a box is asynchronous, and a lazy factory is not, so these two
  // cannot be created on first use — they have to exist before registration.
  final sourcesBox = await Hive.openBox<CachedSources>(
    HiveNewsLocalDataSource.sourcesBoxName,
  );
  final articlesBox = await Hive.openBox<CachedArticles>(
    HiveNewsLocalDataSource.articlesBoxName,
  );
  getIt
    ..registerSingleton<Box<CachedSources>>(sourcesBox)
    ..registerSingleton<Box<CachedArticles>>(articlesBox);

  // --- registerLazySingleton: built on first request, then reused forever. --
  // The Dio registration deliberately wraps the hand-rolled singleton in
  // DioClient instead of replacing it: get_it does not forbid a static
  // instance, it gives call sites a type to ask for instead of a class name.
  getIt
    ..registerLazySingleton<Dio>(() => DioClient.instance)
    ..registerLazySingleton<NewsApiService>(() => NewsApiService(getIt<Dio>()))
    ..registerLazySingleton<NewsLocalDataSource>(
      () => HiveNewsLocalDataSource(
        getIt<Box<CachedSources>>(),
        getIt<Box<CachedArticles>>(),
      ),
    )
    ..registerLazySingleton<NewsRepository>(
      () => NewsRepositoryImpl(
        getIt<NewsApiService>(),
        getIt<NewsLocalDataSource>(),
      ),
    );

  // --- registerFactory: a NEW object on every getIt<T>() call. -------------
  // Unused here on purpose. The six state holders are created by the widget
  // tree, which already gives each tab its own and disposes it when the tab
  // goes away. If they came from the container instead, this is what they
  // would need:
  //
  //   getIt.registerFactory<NewsCubit>(() => NewsCubit());
  //
  // registerLazySingleton would be *wrong* for a cubit: every tab would share
  // one instance, and the first close() would kill it for all of them.

  // Housekeeping: drop entries past the retention window so the boxes cannot
  // grow forever. Deliberately not awaited — a slow eviction must not delay
  // runApp(). It therefore runs alongside the first screen's reads, which is
  // safe precisely because it evicts on the *retention* horizon (a week) and
  // not the freshness TTL (an hour): the only entries it can delete out from
  // under a read are ones nothing would have wanted anyway.
  unawaited(getIt<NewsLocalDataSource>().evictExpired());
}
