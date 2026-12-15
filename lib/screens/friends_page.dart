import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/friends.dart';
import '../data/transfer.dart';
import '../widgets/common.dart';
import 'friend_profile_page.dart';

class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key, required this.service});
  final FriendsService service;

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final input = TextEditingController();
  String? code, error, inputError;
  List<Friend>? people;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final myCode = code ?? await widget.service.myCode();
      final list = await widget.service.list();
      if (!mounted) return;
      setState(() {
        code = myCode;
        people = list;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = friendsError(e));
    }
  }

  Future<void> refresh() async {
    if (busy) return;
    setState(() => busy = true);
    await _load();
    if (mounted) setState(() => busy = false);
  }

  Future<void> add() async {
    if (busy) return;
    setState(() {
      busy = true;
      inputError = null;
    });
    try {
      final state = await widget.service.request(input.text);
      if (!mounted) return;
      input.clear();
      message(
        context,
        state == FriendState.friend ? 'Тепер ви друзі' : 'Заявку надіслано',
      );
      await _load();
    } catch (e) {
      if (mounted) setState(() => inputError = friendsError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> act(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) message(context, friendsError(e));
    }
    // Навіть після помилки: заявку могли скасувати з іншого боку.
    if (mounted) await _load();
    if (mounted) setState(() => busy = false);
  }

  Future<void> unfriend(Friend person) async {
    final confirmed = await confirm(
      context,
      'Видалити з друзів?',
      '${person.name} теж більше не бачитиме тебе у своєму списку.',
    );
    if (confirmed && mounted) await act(() => widget.service.remove(person.id));
  }

  Widget tile(Friend person) {
    final p = colors(context);
    final flower = Icon(Icons.local_florist, color: p.primary);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ClipOval(
        child: ColoredBox(
          color: p.primaryContainer,
          child: SizedBox.square(
            dimension: 42,
            child: person.avatar == null
                ? flower
                : Image.memory(
                    person.avatar!,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => flower,
                  ),
          ),
        ),
      ),
      title: Text(person.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: person.state == FriendState.friend
          ? const Text('відкрити профіль')
          : null,
      onTap: person.state == FriendState.friend
          ? () => openPage(
              context,
              FriendProfilePage(service: widget.service, friend: person),
            )
          : null,
      trailing: switch (person.state) {
        FriendState.friend => IconButton(
          tooltip: 'Видалити з друзів',
          onPressed: busy ? null : () => unfriend(person),
          icon: const Icon(Icons.person_remove_outlined),
        ),
        FriendState.outgoing => TextButton(
          onPressed: busy
              ? null
              : () => act(() => widget.service.remove(person.id)),
          child: const Text('скасувати'),
        ),
        FriendState.incoming => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Відхилити',
              onPressed: busy
                  ? null
                  : () => act(() => widget.service.remove(person.id)),
              icon: const Icon(Icons.close),
            ),
            IconButton.filled(
              tooltip: 'Прийняти',
              onPressed: busy
                  ? null
                  : () => act(() => widget.service.accept(person.id)),
              icon: const Icon(Icons.check),
            ),
          ],
        ),
      },
    );
  }

  Widget section(String title, List<Friend> list) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(context, title, size: 21),
        const SizedBox(height: 4),
        for (final person in list) tile(person),
      ],
    ),
  );

  @override
  Widget build(BuildContext c) {
    final list = people;
    final myCode = code;
    List<Friend> only(FriendState state) =>
        (list ?? []).where((person) => person.state == state).toList();
    final incoming = only(FriendState.incoming);
    final outgoing = only(FriendState.outgoing);
    final friends = only(FriendState.friend);

    return PageBody(
      title: 'друзі',
      actions: [
        IconButton(
          tooltip: 'Оновити список',
          onPressed: busy ? null : refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
      children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Panel(
            child: Column(
              children: [
                Text(error!, textAlign: TextAlign.center),
                TextButton(
                  onPressed: busy ? null : refresh,
                  child: const Text('спробувати ще раз'),
                ),
              ],
            ),
          ),
        if (myCode != null) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                muted(c, 'Твій код'),
                SelectableText(
                  formatFriendCode(myCode),
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    color: colors(c).primary,
                  ),
                ),
                muted(c, 'Передай його другові, щоб він надіслав тобі заявку.'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 7,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: formatFriendCode(myCode)),
                        );
                        if (c.mounted) message(c, 'Код скопійовано');
                      },
                      icon: const Icon(Icons.copy, size: 17),
                      label: const Text('копіювати'),
                    ),
                    FilledButton.icon(
                      onPressed: () => shareText(
                        c,
                        'Мій код друга в mimbry: ${formatFriendCode(myCode)}',
                      ),
                      icon: const Icon(Icons.ios_share, size: 17),
                      label: const Text('поділитися'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading(c, 'Додати друга', size: 21),
                const SizedBox(height: 8),
                TextField(
                  controller: input,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  decoration: InputDecoration(
                    hintText: 'код друга',
                    errorText: inputError,
                    errorMaxLines: 3,
                  ),
                  onSubmitted: (_) => add(),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: busy ? null : add,
                  child: const Text('надіслати заявку'),
                ),
              ],
            ),
          ),
        ],
        if (incoming.isNotEmpty) section('Хочуть дружити', incoming),
        if (friends.isNotEmpty) section('Мої друзі', friends),
        if (outgoing.isNotEmpty) section('Чекають на відповідь', outgoing),
        if (list != null && list.isEmpty)
          const EmptyState('Тут поки нікого. Обміняйся кодом із другом.'),
      ],
    );
  }
}
