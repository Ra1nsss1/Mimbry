import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/library_store.dart';
import 'account_service.dart';

typedef AccountLibraryFactory = LibraryStore Function(String key);

class AccountController extends ChangeNotifier {
  AccountController({
    required this.guest,
    this.service,
    AccountLibraryFactory? createLibrary,
  }) : _createLibrary =
           createLibrary ?? ((key) => LibraryStore(storageKey: key)),
       store = guest {
    service?.addListener(_onAuthChanged);
  }
  final LibraryStore guest;
  final AccountService? service;
  final AccountLibraryFactory _createLibrary;
  final Map<String, LibraryStore> _libraries = {};
  LibraryStore store;
  String? _userId;
  int _generation = 0;
  bool _disposed = false;
  bool switching = false;
  String? failure;
  bool get configured => service != null;
  AccountUser? get user => service?.user;
  bool get recovering => service?.recovering == true && user != null;
  String get libraryKey => _userId ?? 'guest';

  Future<void> initialize() => _switchLibrary();
  void _onAuthChanged() => unawaited(_switchLibrary());

  Future<void> _switchLibrary() async {
    if (_disposed) return;
    final id = user?.id;
    if (id == _userId && !switching && failure == null) {
      notifyListeners();
      return;
    }
    final generation = ++_generation;
    switching = true;
    failure = null;
    notifyListeners();
    try {
      final next = id == null
          ? guest
          : _libraries.putIfAbsent(
              id,
              () => _createLibrary('${LibraryStore.key}.account.$id'),
            );
      if (id != null && !next.loaded) await next.load();
      if (_disposed || generation != _generation) return;
      store = next;
      _userId = id;
      switching = false;
      notifyListeners();
    } catch (_) {
      if (_disposed || generation != _generation) return;
      switching = false;
      failure = 'Не вдалося відкрити бібліотеку цього акаунта.';
      notifyListeners();
    }
  }

  Future<void> retry() => _switchLibrary();

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    service?.removeListener(_onAuthChanged);
    // Сховища можуть ще завершувати чергу запису. Власник застосунку
    // зберігає їх протягом сесії; зміна акаунта не скасовує записів.
    super.dispose();
  }
}

class AccountScope extends InheritedNotifier<AccountController> {
  const AccountScope({
    super.key,
    required AccountController controller,
    required super.child,
  }) : super(notifier: controller);

  static AccountController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AccountScope>()?.notifier;
}
