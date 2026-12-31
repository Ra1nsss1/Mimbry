import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/transfer.dart';
import '../data/wishlist_sharing.dart';
import '../screens/shared_wishlist_page.dart';
import 'common.dart';
import 'library_scope.dart';
import 'centered_form.dart';

class WishlistSharingPanel extends StatefulWidget {
  const WishlistSharingPanel({super.key});

  @override
  State<WishlistSharingPanel> createState() => _WishlistSharingPanelState();
}

class _WishlistSharingPanelState extends State<WishlistSharingPanel> {
  WishlistSharingService? service;
  WishlistSharingState state = const WishlistSharingState(enabled: false);
  bool initialized = false;
  bool busy = false;
  bool loaded = false;
  String? error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    final client = LibraryScope.of(context).cloud;
    if (client != null) {
      service = WishlistSharingService(client);
      load();
    }
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await service!.state();
      if (mounted) {
        setState(() {
          state = result;
          loaded = true;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = wishlistSharingError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> toggle(bool enabled) async {
    if (busy || service == null) return;
    final store = LibraryScope.of(context);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (enabled) {
        await store.save();
        if (store.error != null) throw FormatException(store.error!);
      }
      final result = await service!.setEnabled(enabled);
      if (mounted) {
        setState(() {
          state = result;
          loaded = true;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = wishlistSharingError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openOther() async {
    final api = service;
    if (api == null) return;
    final controller = TextEditingController();
    try {
      final link = await showDialog<String>(
        context: context,
        builder: (dialog) {
          String? validation;
          return StatefulBuilder(
            builder: (c, update) => AlertDialog(
              title: const Text('Відкрити вішліст'),
              content: TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'mimbry://wishlist/…',
                  errorText: validation,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog),
                  child: const Text('Скасувати'),
                ),
                FilledButton(
                  onPressed: () {
                    try {
                      parseWishlistLink(controller.text);
                      Navigator.pop(dialog, controller.text.trim());
                    } on FormatException catch (e) {
                      update(() => validation = e.message);
                    }
                  },
                  child: const Text('відкрити'),
                ),
              ],
            ),
          );
        },
      );
      if (link != null && mounted) {
        await openPage(context, SharedWishlistPage(service: api, link: link));
      }
    } finally {
      // Dialog closing animation still uses the field's controller.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final count = LibraryScope.of(c).data.books
        .where((book) => book.wishlist)
        .length;
    final link = state.link;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading(c, 'Твій вішліст', size: 24),
              muted(c, 'Книг: $count'),
              const SizedBox(height: 6),
              if (service == null)
                const Text('Для поширення увійди в зареєстрований акаунт.')
              else ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Поширення за посиланням'),
                  subtitle: const Text(
                    'Перегляд доступний користувачам, які увійшли в mimbry.',
                  ),
                  value: state.enabled,
                  onChanged: busy || !loaded ? null : toggle,
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null) ...[
                  Text(error!, style: TextStyle(color: p.error)),
                  TextButton(
                    onPressed: busy ? null : load,
                    child: const Text('перевірити знову'),
                  ),
                ],
                if (link != null) ...[
                  const SizedBox(height: 8),
                  SelectableText(
                    link,
                    style: TextStyle(color: p.primary, fontSize: 12),
                  ),
                  Wrap(
                    spacing: 7,
                    children: [
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () async {
                                await Clipboard.setData(
                                  ClipboardData(text: link),
                                );
                                if (c.mounted) {
                                  message(c, 'Посилання скопійовано');
                                }
                              },
                        icon: const Icon(Icons.copy, size: 17),
                        label: const Text('копіювати'),
                      ),
                      FilledButton.icon(
                        onPressed: busy ? null : () => shareText(c, link),
                        icon: const Icon(Icons.ios_share, size: 17),
                        label: const Text('поділитися'),
                      ),
                    ],
                  ),
                  muted(
                    c,
                    'Передай посилання другу. У його mimbry потрібно відкрити «Відкрити чужий вішліст» і вставити його.',
                  ),
                ],
              ],
            ],
          ),
        ),
        if (CenteredForm.isWide(c)) const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: service == null || busy ? null : openOther,
          icon: const Icon(Icons.link),
          label: const Text('Відкрити чужий вішліст'),
        ),
      ],
    );
  }
}
