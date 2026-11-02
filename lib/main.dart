import 'package:flutter/material.dart';

import 'data/library_store.dart';
import 'theme/app_theme.dart';
import 'widgets/library_scope.dart';
import 'screens/home_shell.dart';
import 'screens/settings_pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = LibraryStore();
  await store.load();
  runApp(MyApp(store: store));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.store});
  final LibraryStore store;
  @override
  Widget build(BuildContext c) => LibraryScope(
    store: store,
    child: ListenableBuilder(
      listenable: store,
      builder: (c, _) => MaterialApp(
        title: 'mimbry',
        debugShowCheckedModeBanner: false,
        theme: libraryTheme(store.data.theme, Brightness.light),
        darkTheme: libraryTheme(store.data.theme, Brightness.dark),
        themeMode: ThemeMode.system,
        home: !store.data.onboarded && store.error != null
            ? const RecoveryPage()
            : store.data.onboarded
            ? const HomeShell()
            : const WelcomePage(),
      ),
    ),
  );
}
