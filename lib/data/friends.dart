import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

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

  /// Відхиляє заявку, скасовує свою або видаляє з друзів.
  Future<void> remove(String id) =>
      client.rpc('remove_friend', params: {'p_user': id});
}

String friendsError(Object error) {
  if (error is FormatException) return error.message;
  if (error is PostgrestException) {
    switch (error.code) {
      case 'P0002':
        return 'Не знайдено. Перевір код або онови список.';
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
