import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mimbry/auth/account_config.dart';
import 'package:mimbry/auth/account_controller.dart';
import 'package:mimbry/auth/account_service.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/main.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/account_page.dart';
import 'package:mimbry/theme/app_theme.dart';

import 'widget_test.dart' show loadFonts;

class FakeAccountService extends AccountService {
  @override
  AccountUser? user;
  @override
  bool recovering = false;
  int registrations = 0;
  int logins = 0;
  int recoveries = 0;
  int confirmations = 0;
  String? savedPassword;
  Object? error;
  Completer<void>? waiting;

  void changeUser(String? id) {
    user = id == null ? null : AccountUser(id, '$id@example.com');
    notifyListeners();
  }

  Future<void> request() async {
    if (waiting != null) await waiting!.future;
    if (error != null) throw error!;
  }

  @override
  Future<void> signUp(String email, String password) async {
    registrations++;
    await request();
  }

  @override
  Future<void> signIn(String email, String password) async {
    logins++;
    await request();
    changeUser('reader');
  }

  @override
  Future<void> confirmEmail(String email, String code) async {
    confirmations++;
    await request();
    changeUser('reader');
  }

  @override
  Future<void> resendConfirmation(String email) => request();
  @override
  Future<void> sendRecovery(String email) async {
    recoveries++;
    await request();
  }

  @override
  Future<void> confirmRecovery(String email, String code) async {
    await request();
    recovering = true;
    changeUser('reader');
  }

  @override
  Future<void> updatePassword(String password) async {
    await request();
    savedPassword = password;
    recovering = false;
    notifyListeners();
  }

  @override
  Future<void> signOut() async {
    await request();
    recovering = false;
    changeUser(null);
  }
}

Future<void> settleController() => Future<void>.delayed(Duration.zero);

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('Email, passwords and public keys are validated without accepting admin JWTs', () {
    expect(emailError('читач'), isNotNull);
    expect(emailError(' reader@example.com '), isNull);
    expect(passwordError('коротко'), isNotNull);
    expect(passwordError('Довгий пароль 123'), isNull);
    String jwt(String role) =>
        'header.${base64Url.encode(utf8.encode(jsonEncode({'role': role})))}.signature';
    expect(AccountConfig.isPublicKey(jwt('anon')), isTrue);
    expect(AccountConfig.isPublicKey(jwt('service_role')), isFalse);
    expect(AccountConfig.isPublicKey('sb_secret_do_not_ship_this'), isFalse);
    expect(AccountConfig.isPublicKey('sb_publishable_example_example'), isTrue);
  });

  test('Guest, account A and account B persist separate libraries across login and restart', () async {
    final guest = LibraryStore();
    await guest.load();
    await guest.addBook(Book(id: 'guest-book', title: 'Гостьова книга'));
    final service = FakeAccountService();
    final controller = AccountController(guest: guest, service: service);
    await controller.initialize();
    service.changeUser('a');
    await settleController();
    expect(controller.store.data.books, isEmpty);
    await controller.store.addBook(
      Book(id: 'a-book', title: 'Книга першого акаунта'),
    );
    service.changeUser('b');
    await settleController();
    expect(controller.store.data.books, isEmpty);
    await controller.store.addBook(
      Book(id: 'b-book', title: 'Книга другого акаунта'),
    );
    service.changeUser(null);
    await settleController();
    expect(controller.store.data.books.single.id, 'guest-book');
    service.changeUser('a');
    await settleController();
    expect(controller.store.data.books.single.id, 'a-book');
    final restored = LibraryStore(storageKey: '${LibraryStore.key}.account.a');
    await restored.load();
    expect(restored.data.books.single.id, 'a-book');
    controller.dispose();
    service.dispose();
  });

  test(
    'Restored auth session opens its own library before showing home',
    () async {
      final service = FakeAccountService()..changeUser('reader');
      final own = LibraryStore(
        storageKey: '${LibraryStore.key}.account.reader',
      );
      await own.load();
      await own.addBook(Book(id: 'saved', title: 'Збережена книга'));
      final controller = AccountController(
        guest: LibraryStore(),
        service: service,
      );
      await controller.initialize();
      expect(controller.libraryKey, 'reader');
      expect(controller.store.data.books.single.id, 'saved');
      controller.dispose();
      service.dispose();
    },
  );

  testWidgets(
    'Registration validates matching passwords and waits for email confirmation',
    (tester) async {
      final service = FakeAccountService();
      final controller = AccountController(
        guest: LibraryStore(),
        service: service,
      );
      await controller.initialize();
      await tester.pumpWidget(
        AccountScope(
          controller: controller,
          child: const MaterialApp(home: AccountPage()),
        ),
      );
      await tester.tap(find.text('Створити акаунт'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('account-email')),
        'reader@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-password')),
        'Мій пароль 123',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-repeat')),
        'інший пароль',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('account-submit')));
      await tester.tap(find.byKey(const ValueKey('account-submit')));
      await tester.pumpAndSettle();
      expect(service.registrations, 0);
      expect(find.text('Паролі не збігаються'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('account-repeat')),
        'Мій пароль 123',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('account-submit')));
      await tester.tap(find.byKey(const ValueKey('account-submit')));
      await tester.pumpAndSettle();
      expect(service.registrations, 1);
      expect(service.user, isNull);
      expect(find.byKey(const ValueKey('account-code')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      service.dispose();
    },
  );

  testWidgets(
    'Login prevents duplicate requests and shows an understandable auth error',
    (tester) async {
      final service = FakeAccountService()
        ..waiting = Completer<void>()
        ..error = const AuthException(
          'do not display raw server text',
          code: 'invalid_credentials',
        );
      final controller = AccountController(
        guest: LibraryStore(),
        service: service,
      );
      await controller.initialize();
      await tester.pumpWidget(
        AccountScope(
          controller: controller,
          child: const MaterialApp(home: AccountPage()),
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-email')),
        'reader@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-password')),
        'password123',
      );
      await tester.tap(find.byKey(const ValueKey('account-submit')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('account-submit')));
      expect(service.logins, 1);
      service.waiting!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Перевір пошту та пароль.'), findsOneWidget);
      expect(find.textContaining('raw server'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      service.dispose();
    },
  );

  testWidgets(
    'Recovery code opens password reset and mismatch cannot update password',
    (tester) async {
      final service = FakeAccountService();
      final guest = LibraryStore();
      await guest.load();
      final controller = AccountController(guest: guest, service: service);
      await controller.initialize();
      await tester.pumpWidget(AccountApp(account: controller));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('У мене вже є акаунт'));
      await tester.tap(find.text('У мене вже є акаунт'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Забув пароль'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('account-email')),
        'reader@example.com',
      );
      await tester.tap(find.byKey(const ValueKey('account-submit')));
      await tester.pumpAndSettle();
      expect(service.recoveries, 1);
      await tester.enterText(
        find.byKey(const ValueKey('account-code')),
        '123456',
      );
      await tester.tap(find.byKey(const ValueKey('account-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Новий пароль'), findsWidgets);
      await tester.enterText(
        find.byKey(const ValueKey('new-password')),
        'новий пароль 123',
      );
      await tester.enterText(
        find.byKey(const ValueKey('new-password-repeat')),
        'інший пароль',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.tap(find.text('Зберегти новий пароль'));
      await tester.pumpAndSettle();
      expect(service.savedPassword, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('new-password-repeat')),
        'новий пароль 123',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.tap(find.text('Зберегти новий пароль'));
      await tester.pumpAndSettle();
      expect(service.savedPassword, 'новий пароль 123');
      expect(service.recovering, isFalse);
      expect(find.byType(PasswordResetPage), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      service.dispose();
    },
  );

  // Гостьового режиму більше немає: без налаштованого Supabase застосунок
  // показує вхід і пояснює, що акаунти ще не підключені.
  testWidgets(
    'Without backend configuration sign-in explains accounts are off',
    (tester) async {
      final guest = LibraryStore();
      await guest.load();
      final controller = AccountController(guest: guest);
      await controller.initialize();
      await tester.pumpWidget(AccountApp(account: controller));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('У мене вже є акаунт'));
      await tester.tap(find.text('У мене вже є акаунт'));
      await tester.pumpAndSettle();
      expect(find.text('Акаунти ще не підключені'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets(
    'Account forms fit narrow phones and registration can scroll above the keyboard',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = FakeAccountService();
      final controller = AccountController(
        guest: LibraryStore(),
        service: service,
      );
      await controller.initialize();
      await loadFonts(tester);
      for (final width in [320.0, 390.0]) {
        tester.view.physicalSize = Size(width, 740);
        tester.view.devicePixelRatio = 1;
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          AccountScope(
            controller: controller,
            child: RepaintBoundary(
              key: boundaryKey,
              child: MaterialApp(
                theme: libraryTheme('blossom', Brightness.light),
                home: const AccountPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Створити акаунт'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('account-email')),
          'читач@example.com',
        );
        await tester.enterText(
          find.byKey(const ValueKey('account-password')),
          'Український пароль 123',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('account-repeat')),
        );
        await tester.enterText(
          find.byKey(const ValueKey('account-repeat')),
          'Український пароль 123',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        tester.testTextInput.hide();
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('account-submit')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final directory = Platform.environment['MIMBRY_SCREENSHOTS'];
        if (directory != null && width == 390) {
          await tester.runAsync(() async {
            final boundary =
                boundaryKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('$directory/registration.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
      controller.dispose();
      service.dispose();
    },
  );
}
