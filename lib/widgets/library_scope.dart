import 'package:flutter/material.dart';

import '../data/library_store.dart';

class LibraryScope extends InheritedNotifier<LibraryStore> {
  const LibraryScope({
    super.key,
    required LibraryStore store,
    required super.child,
  }) : super(notifier: store);
  static LibraryStore of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<LibraryScope>()!.notifier!;
}
