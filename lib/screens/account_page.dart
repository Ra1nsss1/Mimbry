import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth/account_controller.dart';
import '../auth/account_service.dart';
import '../theme/app_theme.dart';

class AccountTile extends StatelessWidget {
  const AccountTile({super.key});
  @override
  Widget build(BuildContext context) {
    final account = AccountScope.maybeOf(context);
    if (account == null) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: const Icon(Icons.account_circle_outlined),
        title: Text(account.user?.email ?? 'Акаунт mimbry'),
        subtitle: Text(
          account.user == null
              ? 'Увійти або зареєструватися'
              : 'Налаштування акаунта',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const AccountPage())),
      ),
    );
  }
}

enum _Mode { login, signup, confirm, recovery, recoveryCode }

class AccountPage extends StatefulWidget {
  const AccountPage({super.key, this.startWithRegistration = false});
  final bool startWithRegistration;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  var _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  final _code = TextEditingController();
  late _Mode _mode = widget.startWithRegistration ? _Mode.signup : _Mode.login;
  bool _busy = false;
  bool _visible = false;
  String? _error;
  String? _notice;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    for (final field in [_email, _password, _repeat, _code]) {
      field.dispose();
    }
    super.dispose();
  }

  bool get _codeMode => _mode == _Mode.confirm || _mode == _Mode.recoveryCode;
  bool get _passwordMode => _mode == _Mode.login || _mode == _Mode.signup;
  String get _title => switch (_mode) {
    _Mode.login => 'Вхід',
    _Mode.signup => 'Реєстрація',
    _Mode.confirm => 'Підтвердження пошти',
    _Mode.recovery => 'Відновлення пароля',
    _Mode.recoveryCode => 'Код відновлення',
  };

  void _changeMode(_Mode mode) {
    setState(() {
      _mode = mode;
      _error = null;
      _notice = null;
      _visible = false;
      _password.clear();
      _repeat.clear();
      _code.clear();
      // Скидаємо перевірки, зберігаючи пошту. FormState.reset() також
      // повертає контролери до початкового (порожнього) тексту.
      _form = GlobalKey<FormState>();
    });
  }

  void _startCooldown() {
    _timer?.cancel();
    _cooldown = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = accountError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _hasRecipient() {
    if (emailError(_email.text) == null) return true;
    setState(
      () => _error = 'Адреса пошти відсутня або некоректна. Повернися до входу та введи її ще раз.',
    );
    return false;
  }

  Future<void> _submit(AccountService service) async {
    if (!_form.currentState!.validate() || !_hasRecipient()) return;
    final email = _email.text.trim();
    await _run(() async {
      switch (_mode) {
        case _Mode.login:
          await service.signIn(email, _password.text);
        case _Mode.signup:
          await service.signUp(email, _password.text);
          if (!mounted) return;
          _changeMode(_Mode.confirm);
          _startCooldown();
          setState(
            () => _notice = 'Якщо реєстрація доступна для цієї адреси, код надійде на пошту.',
          );
        case _Mode.confirm:
          await service.confirmEmail(email, _code.text);
        case _Mode.recovery:
          await service.sendRecovery(email);
          if (!mounted) return;
          _changeMode(_Mode.recoveryCode);
          _startCooldown();
          setState(
            () =>
                _notice = 'Якщо акаунт існує, лист із кодом надійде на пошту.',
          );
        case _Mode.recoveryCode:
          await service.confirmRecovery(email, _code.text);
      }
    });
  }

  Future<void> _resend(AccountService service) async {
    if (_cooldown > 0 || !_hasRecipient()) return;
    await _run(() async {
      if (_mode == _Mode.confirm) {
        await service.resendConfirmation(_email.text.trim());
      } else {
        await service.sendRecovery(_email.text.trim());
      }
      if (!mounted) return;
      _startCooldown();
      setState(
        () => _notice = 'Запит на новий код надіслано. Перевір також спам.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.maybeOf(context);
    final service = account?.service;
    final login =
        account?.user == null && service != null && _mode == _Mode.login;
    final theme = login
        ? libraryTheme('blossom', Brightness.light)
        : Theme.of(context);
    final palette = theme.colorScheme;
    InputDecoration loginField(String label, {Widget? suffix}) {
      final line = UnderlineInputBorder(
        borderSide: BorderSide(color: palette.outline),
      );
      return InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        filled: false,
        enabledBorder: line,
        border: line,
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: palette.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        suffixIcon: suffix,
      );
    }

    return Theme(
      data: theme,
      child: Scaffold(
        appBar: login
            ? AppBar(
                leading: Center(
                  child: IconButton.outlined(
                    tooltip: 'Назад',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
              )
            : AppBar(title: const Text('Акаунт mimbry')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  if (account?.user != null) ...[
                    const Icon(Icons.verified_user_outlined, size: 52),
                    const SizedBox(height: 16),
                    Text(
                      account!.user!.email,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    const Text('Твоя бібліотека зберігається у цьому акаунті.'),
                    const SizedBox(height: 24),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final yes = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text('Вийти з акаунта?'),
                                  content: const Text(
                                    'Після виходу для доступу до бібліотеки потрібно знову увійти.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, false),
                                      child: const Text('Скасувати'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(c, true),
                                      child: const Text('Вийти'),
                                    ),
                                  ],
                                ),
                              );
                              if (yes == true) await _run(service!.signOut);
                            },
                      child: Text(_busy ? 'Виходжу…' : 'Вийти з акаунта'),
                    ),
                  ] else if (service == null) ...[
                    Text(
                      'Акаунти ще не підключені',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Для входу й реєстрації потрібно налаштувати підключення до сервера.',
                    ),
                  ] else ...[
                    Text(
                      login ? 'З поверненням' : _title,
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 5),
                    if (login)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Text(
                              'Увійди, щоб побачити свої полиці.',
                              style: TextStyle(color: palette.onSurfaceVariant),
                            ),
                          ),
                          Image.asset(
                            'assets/images/fox.png',
                            width: 56,
                            height: 47,
                            excludeFromSemantics: true,
                          ),
                        ],
                      )
                    else
                      const Text(
                        'Увійди, щоб відкрити бібліотеку свого акаунта.',
                      ),
                    SizedBox(height: login ? 7 : 24),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        border: Border.all(color: palette.outline),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Form(
                        key: _form,
                        child: AutofillGroup(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_codeMode) ...[
                                Text(
                                  'Введи код із листа для ${_email.text.trim()}',
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  key: const ValueKey('account-code'),
                                  controller: _code,
                                  enabled: !_busy,
                                  keyboardType: TextInputType.number,
                                  autofillHints: const [
                                    AutofillHints.oneTimeCode,
                                  ],
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Код із листа',
                                  ),
                                  validator: (value) =>
                                      RegExp(r'^\d{6,10}$')
                                          .hasMatch(value ?? '')
                                      ? null
                                      : 'Введи код із листа повністю',
                                ),
                              ] else
                                TextFormField(
                                  key: const ValueKey('account-email'),
                                  controller: _email,
                                  enabled: !_busy,
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: false,
                                  textCapitalization: TextCapitalization.none,
                                  autofillHints: const [AutofillHints.email],
                                  decoration: login
                                      ? loginField('ПОШТА')
                                      : const InputDecoration(
                                          labelText: 'Електронна пошта',
                                        ),
                                  validator: emailError,
                                ),
                              if (_passwordMode) ...[
                                const SizedBox(height: 16),
                                TextFormField(
                                  key: const ValueKey('account-password'),
                                  controller: _password,
                                  enabled: !_busy,
                                  obscureText: !_visible,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  autofillHints: [
                                    _mode == _Mode.signup
                                        ? AutofillHints.newPassword
                                        : AutofillHints.password,
                                  ],
                                  decoration: login
                                      ? loginField(
                                          'ПАРОЛЬ',
                                          suffix: TextButton(
                                            onPressed: _busy
                                                ? null
                                                : () => setState(
                                                    () => _visible = !_visible,
                                                  ),
                                            child: Text(
                                              _visible
                                                  ? 'приховати'
                                                  : 'показати',
                                            ),
                                          ),
                                        )
                                      : InputDecoration(
                                          labelText: 'Пароль',
                                          suffixIcon: IconButton(
                                            tooltip: _visible
                                                ? 'Приховати пароль'
                                                : 'Показати пароль',
                                            onPressed: () => setState(
                                              () => _visible = !_visible,
                                            ),
                                            icon: Icon(
                                              _visible
                                                  ? Icons
                                                        .visibility_off_outlined
                                                  : Icons.visibility_outlined,
                                            ),
                                          ),
                                        ),
                                  validator: (value) => _mode == _Mode.signup
                                      ? passwordError(value)
                                      : ((value ?? '').isEmpty
                                            ? 'Введи пароль'
                                            : null),
                                ),
                              ],
                              if (_mode == _Mode.signup) ...[
                                const SizedBox(height: 16),
                                TextFormField(
                                  key: const ValueKey('account-repeat'),
                                  controller: _repeat,
                                  enabled: !_busy,
                                  obscureText: !_visible,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  decoration: const InputDecoration(
                                    labelText: 'Повтори пароль',
                                  ),
                                  validator: (value) => value == _password.text
                                      ? null
                                      : 'Паролі не збігаються',
                                ),
                              ],
                              if (login)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _busy
                                        ? null
                                        : () => _changeMode(_Mode.recovery),
                                    child: const Text('Забув пароль'),
                                  ),
                                )
                              else
                                const SizedBox(height: 24),
                              FilledButton(
                                key: const ValueKey('account-submit'),
                                onPressed: _busy
                                    ? null
                                    : () => _submit(service),
                                child: Text(
                                  _busy
                                      ? 'Зачекай…'
                                      : switch (_mode) {
                                          _Mode.login => 'Увійти',
                                          _Mode.signup => 'Зареєструватися',
                                          _Mode.confirm => 'Підтвердити пошту',
                                          _Mode.recovery => 'Надіслати код',
                                          _Mode.recoveryCode =>
                                            'Перевірити код',
                                        },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_codeMode)
                      TextButton(
                        onPressed: _busy || _cooldown > 0
                            ? null
                            : () => _resend(service),
                        child: Text(
                          _cooldown > 0
                              ? 'Новий код через $_cooldown с'
                              : 'Надіслати код повторно',
                        ),
                      ),
                    if (_mode == _Mode.login) ...[
                      const SizedBox(height: 20),
                      Center(
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text('Ще немає акаунта?'),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _changeMode(_Mode.signup),
                              child: const Text('Створити акаунт'),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () {
                                if (emailError(_email.text) != null) {
                                  setState(
                                    () => _error = 'Введи пошту у полі вище, потім відкрий підтвердження.',
                                  );
                                  return;
                                }
                                _changeMode(_Mode.confirm);
                              },
                        child: const Text('Маю код підтвердження'),
                      ),
                    ] else
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _changeMode(_Mode.login),
                        child: const Text('Повернутися до входу'),
                      ),
                  ],
                  if (_notice != null) ...[
                    const SizedBox(height: 16),
                    Text(_notice!, semanticsLabel: _notice),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PasswordResetPage extends StatefulWidget {
  const PasswordResetPage({super.key});
  @override
  State<PasswordResetPage> createState() => _PasswordResetPageState();
}

class _PasswordResetPageState extends State<PasswordResetPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = accountError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = AccountScope.maybeOf(context)!.service!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Новий пароль'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Пошту підтверджено. Встанови новий пароль.'),
            const SizedBox(height: 24),
            Form(
              key: _form,
              child: Column(
                children: [
                  TextFormField(
                    key: const ValueKey('new-password'),
                    controller: _password,
                    obscureText: true,
                    enabled: !_busy,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: const InputDecoration(
                      labelText: 'Новий пароль',
                    ),
                    validator: passwordError,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('new-password-repeat'),
                    controller: _repeat,
                    obscureText: true,
                    enabled: !_busy,
                    decoration: const InputDecoration(
                      labelText: 'Повтори пароль',
                    ),
                    validator: (value) =>
                        value == _password.text ? null : 'Паролі не збігаються',
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () {
                            if (_form.currentState!.validate()) {
                              _run(
                                () => service.updatePassword(_password.text),
                              );
                            }
                          },
                    child: Text(_busy ? 'Зберігаю…' : 'Зберегти новий пароль'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _run(service.signOut),
                    child: const Text('Скасувати й вийти'),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    );
  }
}
