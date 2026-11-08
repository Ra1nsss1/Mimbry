import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/account_config.dart';
import 'auth/account_controller.dart';
import 'auth/account_service.dart';
import 'screens/account_page.dart';

import 'data/library_store.dart';
import 'theme/app_theme.dart';
import 'widgets/library_scope.dart';
import 'screens/home_shell.dart';
import 'screens/settings_pages.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = LibraryStore();

  AccountService? service;
  try {
    service = await AccountConfig.connect();
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Не вдалося підключити акаунти. Перевір адресу та публічний ключ Supabase у файлі запуску й перезапусти застосунок.',
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  final account = AccountController(
    guest: store,
    service: service,
    createLibrary: (key) => LibraryStore(
      storageKey: key,
      cloud: Supabase.instance.client,
      ownerId: service!.user!.id,
    ),
  );
  await account.initialize();
  runApp(AccountApp(account: account));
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
        home: store.data.onboarded
            ? const HomeShell()
            : const WelcomePage(startAtThemes: true),
      ),
    ),
  );
}

// Зміна користувача створює новий Navigator. Екран попереднього акаунта
// не залишається доступним через кнопку «назад».
class AccountApp extends StatelessWidget {
  const AccountApp({super.key, required this.account});
  final AccountController account;
  @override
  Widget build(BuildContext context) => AccountScope(
    controller: account,
    child: ListenableBuilder(
      listenable: account,
      builder: (context, _) {
        if (account.switching || account.failure != null) {
          return MaterialApp(
            home: Scaffold(
              body: Center(
                child: account.failure == null
                    ? const CircularProgressIndicator()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(account.failure!),
                          FilledButton(
                            onPressed: account.retry,
                            child: const Text('Повторити'),
                          ),
                        ],
                      ),
              ),
            ),
          );
        }
        if (account.recovering) {
          return MaterialApp(
            key: const ValueKey('password-recovery'),
            title: 'mimbry',
            debugShowCheckedModeBanner: false,
            theme: libraryTheme(account.store.data.theme, Brightness.light),
            home: const PasswordResetPage(),
          );
        }
        if (account.user == null) {
          return MaterialApp(
            key: const ValueKey('sign-in'),
            title: 'mimbry',
            debugShowCheckedModeBanner: false,
            theme: libraryTheme('blossom', Brightness.light),
            home: const WelcomePage(accountRequired: true),
          );
        }
        return MyApp(key: ValueKey(account.libraryKey), store: account.store);
      },
    ),
  );
}
