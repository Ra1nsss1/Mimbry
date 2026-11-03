import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AccountUser {
  const AccountUser(this.id, this.email);
  final String id;
  final String email;
}

// Екрани залежать від цього контракту, а не від мережевого клієнта.
// У тестах його замінює FakeAccountService.
abstract class AccountService extends ChangeNotifier {
  AccountUser? get user;
  bool get recovering;
  Future<void> signUp(String email, String password);
  Future<void> signIn(String email, String password);
  Future<void> confirmEmail(String email, String code);
  Future<void> resendConfirmation(String email);
  Future<void> sendRecovery(String email);
  Future<void> confirmRecovery(String email, String code);
  Future<void> updatePassword(String password);
  Future<void> signOut();
}

class SupabaseAccounts extends AccountService {
  SupabaseAccounts(this.client) {
    _subscription = client.auth.onAuthStateChange.listen(
      (state) {
        if (state.event == AuthChangeEvent.passwordRecovery) {
          _recovering = true;
        }
        if (state.event == AuthChangeEvent.signedOut) _recovering = false;
        notifyListeners();
      },
      // Мережевий збій під час фонового оновлення сесії не повинен
      // завершувати застосунок. Наступна дія покаже помилку користувачу.
      onError: (Object error) {},
    );
  }
  final SupabaseClient client;
  late final StreamSubscription<AuthState> _subscription;
  bool _recovering = false;

  @override
  AccountUser? get user {
    final value = client.auth.currentUser;
    return value == null ? null : AccountUser(value.id, value.email ?? '');
  }

  @override
  bool get recovering => _recovering;

  @override
  Future<void> signUp(String email, String password) async {
    await client.auth.signUp(email: email.trim(), password: password);
  }

  @override
  Future<void> signIn(String email, String password) async {
    await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<void> confirmEmail(String email, String code) async {
    await client.auth.verifyOTP(
      email: email.trim(),
      token: code.trim(),
      type: OtpType.signup,
    );
  }

  @override
  Future<void> resendConfirmation(String email) async {
    await client.auth.resend(type: OtpType.signup, email: email.trim());
  }

  @override
  Future<void> sendRecovery(String email) async {
    await client.auth.resetPasswordForEmail(email.trim());
  }

  @override
  Future<void> confirmRecovery(String email, String code) async {
    // onAuthStateChange може прийти до завершення verifyOTP. Відразу
    // позначаємо очікувану сесію відновлення, щоб не відкрити бібліотеку.
    _recovering = true;
    try {
      await client.auth.verifyOTP(
        email: email.trim(),
        token: code.trim(),
        type: OtpType.recovery,
      );
      notifyListeners();
    } catch (_) {
      _recovering = false;
      notifyListeners();
      rethrow;
    }
  }

  @override
  Future<void> updatePassword(String password) async {
    await client.auth.updateUser(UserAttributes(password: password));
    _recovering = false;
    notifyListeners();
  }

  @override
  Future<void> signOut() async {
    // Вихід із цього пристрою не завершує сесії на інших телефонах.
    await client.auth.signOut(scope: SignOutScope.local);
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

String? emailError(String? value) {
  final email = (value ?? '').trim();
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
    return 'Введи коректну адресу пошти';
  }
  return null;
}

String? passwordError(String? value) {
  if ((value ?? '').length < 8) return 'Потрібно щонайменше 8 символів';
  return null;
}

String accountError(Object error) {
  if (error is AuthException) {
    return switch (error.code) {
      'invalid_credentials' => 'Перевір пошту та пароль.',
      'email_not_confirmed' => 'Спочатку підтвердь пошту кодом із листа.',
      'otp_expired' => 'Код неправильний або вже прострочений. Запроси новий.',
      'over_email_send_rate_limit' || 'over_request_rate_limit' =>
        'Забагато спроб. Зачекай перед наступним запитом.',
      'email_address_not_authorized' =>
        'Надсилання листів на цю адресу ще не налаштоване.',
      'weak_password' => 'Обери довший і складніший пароль.',
      'same_password' => 'Новий пароль має відрізнятися від попереднього.',
      'signup_disabled' => 'Реєстрація зараз вимкнена.',
      _ => 'Не вдалося виконати дію. Перевір введення та спробуй ще раз.',
    };
  }
  return 'Не вдалося з’єднатися із сервером. Перевір інтернет і спробуй знову.';
}
