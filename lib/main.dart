import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:news_app_c19/core/di/service_locator.dart';
// Needed for Hive.registerAdapters(): it is an extension method, so without
// this import the call simply does not resolve, and the error never mentions
// a missing import.
import 'package:news_app_c19/hive/hive_registrar.g.dart';
import 'package:news_app_c19/ui/screens/home_screen.dart';
import 'package:news_app_c19/utils/app_theme.dart';

Future<void> main() async {
  // Hive.initFlutter() reaches for path_provider, which is a plugin, so the
  // bindings have to exist before it runs.
  WidgetsFlutterBinding.ensureInitialized();

  // Picks the app documents directory for us. The argument is a subfolder: on
  // a phone it barely matters, but on desktop the documents directory is the
  // user's own Documents folder, and dropping loose .hive files there is rude.
  await Hive.initFlutter('news_app_c19');
  Hive.registerAdapters(); // teaches Hive about Source, Article and the caches

  // Builds the object graph: boxes, dio, api service, local data source,
  // repository. Everything below main() asks getIt for these.
  await setupServiceLocator();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'News App C19',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      routes: {HomeScreen.routeName: (_) => const HomeScreen()},
      initialRoute: HomeScreen.routeName,
      home: Container(),
    );
  }
}
