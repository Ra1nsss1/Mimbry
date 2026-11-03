import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/auth/account_controller.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/screens/account_page.dart';

import 'account_test.dart' show FakeAccountService;

class RecordingAccountService extends FakeAccountService {
  final requests = <(String, String)>[];
  @override
  Future<void> signUp(String email, String password) async {
    requests.add(('signup', email));
    await super.signUp(email, password);
  }

  @override
  Future<void> resendConfirmation(String email) async {
    requests.add(('resend', email));
    await super.resendConfirmation(email);
  }

  @override
  Future<void> confirmEmail(String email, String code) async {
    requests.add(('confirm', email));
    await super.confirmEmail(email, code);
  }

  @override
  Future<void> sendRecovery(String email) async {
    requests.add(('recovery', email));
    await super.sendRecovery(email);
  }

  @override
  Future<void> confirmRecovery(String email, String code) async {
    requests.add(('recovery-code', email));
    await super.confirmRecovery(email, code);
  }
}

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  Future<AccountController> openPage(
    WidgetTester tester,
    RecordingAccountService service,
  ) async {
    final controller = AccountController(
      guest: LibraryStore(),
      service: service,
    );
    await tester.pumpWidget(
      AccountScope(
        controller: controller,
        child: const MaterialApp(home: AccountPage()),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    tester.testTextInput.hide();
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Existing confirmation retains email for resend and verify requests',
    (tester) async {
      final service = RecordingAccountService();
      final controller = await openPage(tester, service);
      await tester.enterText(
        find.byKey(const ValueKey('account-email')),
        'reader@example.com',
      );
      await tap(tester, find.text('Маю код підтвердження'));
      await tap(tester, find.text('Надіслати код повторно'));
      expect(service.requests, contains(('resend', 'reader@example.com')));
      await tester.enterText(
        find.byKey(const ValueKey('account-code')),
        '123456',
      );
      await tap(tester, find.byKey(const ValueKey('account-submit')));
      expect(service.requests, contains(('confirm', 'reader@example.com')));
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      service.dispose();
    },
  );

  testWidgets(
    'Registration retains recipient after switching to the code form',
    (tester) async {
      final service = RecordingAccountService();
      final controller = await openPage(tester, service);
      await tap(tester, find.text('Створити акаунт'));
      await tester.enterText(
        find.byKey(const ValueKey('account-email')),
        'reader@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-password')),
        'password123',
      );
      await tester.enterText(
        find.byKey(const ValueKey('account-repeat')),
        'password123',
      );
      await tap(tester, find.byKey(const ValueKey('account-submit')));
      await tester.pump(const Duration(seconds: 61));
      await tap(tester, find.text('Надіслати код повторно'));
      expect(service.requests, [
        ('signup', 'reader@example.com'),
        ('resend', 'reader@example.com'),
      ]);
      await tester.enterText(
        find.byKey(const ValueKey('account-code')),
        '123456',
      );
      await tap(tester, find.byKey(const ValueKey('account-submit')));
      expect(service.requests.last, ('confirm', 'reader@example.com'));
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      service.dispose();
    },
  );

  testWidgets(
    'Recovery retains recipient for initial mail, resend and code verification',
    (tester) async {
      final service = RecordingAccountService();
      final controller = await openPage(tester, service);
      await tap(tester, find.text('Забув пароль'));
      await tester.enterText(
        find.byKey(const ValueKey('account-email')),
        'reader@example.com',
      );
      await tap(tester, find.byKey(const ValueKey('account-submit')));
      await tester.pump(const Duration(seconds: 61));
      await tap(tester, find.text('Надіслати код повторно'));
      await tester.enterText(
        find.byKey(const ValueKey('account-code')),
        '654321',
      );
      await tap(tester, find.byKey(const ValueKey('account-submit')));
      expect(service.requests, [
        ('recovery', 'reader@example.com'),
        ('recovery', 'reader@example.com'),
        ('recovery-code', 'reader@example.com'),
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      service.dispose();
    },
  );
}
