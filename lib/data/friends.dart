import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/library.dart';
import 'cover_cache.dart';
import 'profile_avatar.dart';

final _friendCode = RegExp(r'^[0-9A-F]{8}$');

/// Приймає код із дефісом, пробілами й малими літерами.
String parseFriendCode(String input) {
  final code = input.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  if (!_friendCode.hasMatch(code)) {
    throw const FormatException('Код має 8 символів: цифри та літери A–F');
  }
  return code;
}

/// Так код легше прочитати вголос або переписати: 1A2B-3C4D.
String formatFriendCode(String code) =>
    '${code.substring(0, 4)}-${code.substring(4)}';

enum FriendState { friend, incoming, outgoing }

class Friend {
  Friend.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String? ?? 'читач',
      avatar = decodeProfileAvatar(json['avatar'] as String? ?? ''),
      state = FriendState.values.byName(json['state'] as String);

  final String id, name;
  final Uint8List? avatar;
  final FriendState state;
}

class FriendBook {
  FriendBook.fromJson(Map<String, dynamic> json)
    : book = Book(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        author: json['author'] as String? ?? '',
        status: json['status'] == 'reading'
            ? ReadingStatus.reading
            : ReadingStatus.finished,
        page: (json['page'] as num?)?.toInt() ?? 0,
        pages: (json['pages'] as num?)?.toInt() ?? 0,
        rating: ((json['rating'] as num?)?.toInt() ?? 0).clamp(0, 5),
        review: json['review'] as String? ?? '',
        finished: DateTime.tryParse(json['finished'] as String? ?? ''),
        cover: json['cover'] as String? ?? '',
      ),
      coverPath = json['cover_path'] as String?;

  final Book book;

  /// Шлях до обкладинки в приватному сховищі, якщо вона там є.
  final String? coverPath;
}

class FriendProfile {
  FriendProfile.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String? ?? 'читач',
      avatar = decodeProfileAvatar(json['avatar'] as String? ?? ''),
      hidden = json['hidden'] == true,
      books = [
        for (final item in json['books'] as List? ?? [])
          FriendBook.fromJson(Map<String, dynamic>.from(item as Map)),
      ];

  final String name;
  final Uint8List? avatar;
  final bool hidden;
  final List<FriendBook> books;

  List<FriendBook> get reading =>
      books.where((b) => b.book.status == ReadingStatus.reading).toList();
  List<FriendBook> get finished =>
      books.where((b) => b.book.status == ReadingStatus.finished).toList();
}

class FriendsService {
  const FriendsService(this.client);
  final SupabaseClient client;

  Future<String> myCode() async =>
      parseFriendCode(await client.rpc('get_friend_code') as String);

  Future<List<Friend>> list() async => [
    for (final item in await client.rpc('list_friends') as List)
      Friend.fromJson(Map<String, dynamic>.from(item as Map)),
  ];

  /// Повертає friend, якщо ця людина вже надсилала заявку нам.
  Future<FriendState> request(String code) async => FriendState.values.byName(
    await client.rpc(
      'send_friend_request',
      params: {'p_code': parseFriendCode(code)},
    ) as String,
  );

  Future<void> accept(String id) =>
      client.rpc('accept_friend_request', params: {'p_user': id});

  Future<FriendProfile> profile(String id) async => FriendProfile.fromJson(
    Map<String, dynamic>.from(
      await client.rpc('get_friend_profile', params: {'p_user': id}) as Map,
    ),
  );

  Future<Uint8List> cover(String path) => CoverCache.shared.get(
    path,
    () => client.storage.from('mimbry-covers').download(path),
  );

  /// Відхиляє заявку, скасовує свою або видаляє з друзів.
  Future<void> remove(String id) =>
      client.rpc('remove_friend', params: {'p_user': id});
}

String friendsError(Object error) {
  if (error is FormatException) return error.message;
  if (error is PostgrestException) {
    switch (error.code) {
      case 'P0002':
        return 'Не знайдено. Перевір код або онови список друзів.';
      case '22023':
        return 'Це твій власний код.';
      case '54000':
        return 'Забагато заявок без відповіді. Скасуй частину з них.';
      case '42501' || 'PGRST301' || 'PGRST303':
        return 'Щоб додавати друзів, увійди в зареєстрований акаунт.';
      case 'PGRST202' || '42P01':
        return 'Друзі ще не налаштовані на сервері.';
    }
  }
  return 'Не вдалося підключитися. Перевір інтернет і спробуй ще раз.';
}
