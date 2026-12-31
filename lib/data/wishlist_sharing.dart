import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/library.dart';
import 'cover_cache.dart';

final _wishlistToken = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

String parseWishlistLink(String input) {
  final uri = Uri.tryParse(input.trim());
  if (uri == null ||
      uri.scheme != 'mimbry' ||
      uri.host != 'wishlist' ||
      uri.pathSegments.length != 1 ||
      uri.hasQuery ||
      uri.hasFragment ||
      !_wishlistToken.hasMatch(uri.pathSegments.single)) {
    throw const FormatException('Встав повне посилання mimbry://wishlist/…');
  }
  return uri.pathSegments.single.toLowerCase();
}

class WishlistSharingState {
  const WishlistSharingState({required this.enabled, this.token});
  final bool enabled;
  final String? token;

  factory WishlistSharingState.fromJson(Map<String, dynamic> json) {
    final enabled = json['enabled'] == true;
    final token = json['token'] as String?;
    if (enabled && (token == null || !_wishlistToken.hasMatch(token))) {
      throw const FormatException('Сервер повернув некоректне посилання.');
    }
    return WishlistSharingState(
      enabled: enabled,
      token: enabled ? token : null,
    );
  }

  String? get link =>
      enabled && token != null ? 'mimbry://wishlist/$token' : null;
}

class SharedWishlistBook {
  SharedWishlistBook.fromJson(Map<String, dynamic> json)
    : book = Book(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        author: json['author'] as String? ?? '',
        isbn: json['isbn'] as String? ?? '',
        cover: json['cover'] as String? ?? '',
        wishlist: true,
        priority: ((json['priority'] as num?)?.toInt() ?? 1).clamp(1, 3),
        price: (json['price'] as num?)?.toDouble() ?? 0,
        currency: json['currency'] as String? ?? '€',
      ),
      coverData = _decodeCover(json['cover_data']),
      coverPath = json['cover_path'] as String?;

  final Book book;
  final Uint8List? coverData;
  final String? coverPath;

  static Uint8List? _decodeCover(dynamic value) {
    if (value is! String || value.isEmpty) return null;
    try {
      return base64Decode(value);
    } on FormatException {
      return null;
    }
  }
}

class SharedWishlist {
  SharedWishlist.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String? ?? 'читач',
      books =
          (json['books'] as List? ?? [])
              .map(
                (item) => SharedWishlistBook.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
              )
              .toList()
            ..sort((a, b) => b.book.priority.compareTo(a.book.priority));

  final String name;
  final List<SharedWishlistBook> books;
}

class WishlistSharingService {
  const WishlistSharingService(this.client);
  final SupabaseClient client;

  Future<Uint8List> cover(String path) => CoverCache.shared.get(
    path,
    () => client.storage.from('mimbry-covers').download(path),
  );

  Future<WishlistSharingState> state() async => WishlistSharingState.fromJson(
    Map<String, dynamic>.from(await client.rpc('get_wishlist_sharing') as Map),
  );

  Future<WishlistSharingState> setEnabled(bool enabled) async =>
      WishlistSharingState.fromJson(
        Map<String, dynamic>.from(
          await client.rpc(
            'set_wishlist_sharing',
            params: {'p_enabled': enabled},
          ) as Map,
        ),
      );

  Future<SharedWishlist> read(String link) async => SharedWishlist.fromJson(
    Map<String, dynamic>.from(
      await client.rpc(
        'read_shared_wishlist',
        params: {'p_token': parseWishlistLink(link)},
      ) as Map,
    ),
  );
}

String wishlistSharingError(Object error) {
  if (error is FormatException) return error.message;
  if (error is PostgrestException) {
    if (error.code == 'P0002') {
      return 'Список недоступний. Власник міг вимкнути поширення.';
    }
    if (error.code == '42501' ||
        error.code == 'PGRST301' ||
        error.code == 'PGRST303') {
      return 'Для доступу до вішліста увійди в зареєстрований акаунт.';
    }
    if (error.code == 'PGRST202' || error.code == '42P01') {
      return 'Поширення ще не налаштоване на сервері.';
    }
  }
  return 'Не вдалося підключитися. Перевір інтернет і спробуй ще раз.';
}
