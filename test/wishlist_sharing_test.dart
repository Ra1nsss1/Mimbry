import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mimbry/data/wishlist_sharing.dart';
import 'package:mimbry/screens/shared_wishlist_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const token = '12345678-1234-1234-1234-123456789abc';
const link = 'mimbry://wishlist/$token';

void main() {
  test('accepts only complete wishlist links', () {
    expect(parseWishlistLink(' $link '), token);
    for (final invalid in [token, 'https://example.com/$token',
      '$link/extra', '$link?email=private', 'mimbry://wishlist/no']) {
      expect(() => parseWishlistLink(invalid), throwsFormatException);
    }
  });

  test('disabled sharing never exposes an old link', () {
    expect(WishlistSharingState.fromJson({'enabled': false, 'token': token}).link,
        isNull);
    expect(() => WishlistSharingState.fromJson({'enabled': true}),
        throwsFormatException);
  });

  test('sorts priorities and tolerates missing or invalid covers', () {
    final list = SharedWishlist.fromJson({'name': 'Олена', 'books': [
      {'id': '1', 'title': 'Перша', 'priority': 1, 'cover_data': '???'},
      {'id': '2', 'title': 'Друга', 'priority': 3,
        'cover_data': base64Encode([1, 2, 3])},
    ]});
    expect(list.books.first.book.title, 'Друга');
    expect(list.books.first.coverData, [1, 2, 3]);
    expect(list.books.last.coverData, isNull);
  });

  test('read sends the token to the protected RPC', () async {
    final client = SupabaseClient('https://example.supabase.co', 'public-key',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/rest/v1/rpc/read_shared_wishlist');
        expect(jsonDecode(request.body), {'p_token': token});
        return http.Response(jsonEncode({'name': 'Олена', 'books': []}), 200,
          headers: {'content-type': 'application/json'}, request: request);
      }),
      authOptions: const AuthClientOptions(autoRefreshToken: false));
    final list = await WishlistSharingService(client).read(link);
    expect(list.name, 'Олена');
    await client.dispose();
  });

  testWidgets('unavailable link shows an error and retry', (tester) async {
    final client = SupabaseClient('https://example.supabase.co', 'public-key',
      httpClient: MockClient((request) async => http.Response(jsonEncode({
        'code': 'P0002', 'message': 'unavailable',
      }), 404, headers: {'content-type': 'application/json'}, request: request)),
      authOptions: const AuthClientOptions(autoRefreshToken: false));
    await tester.pumpWidget(MaterialApp(home: SharedWishlistPage(
      service: _UnavailableService(client), link: link)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Власник міг вимкнути'), findsOneWidget);
    expect(find.text('спробувати ще раз'), findsOneWidget);
    expect(tester.takeException(), isNull);
    client.dispose();
  });
}



class _UnavailableService extends WishlistSharingService {
  _UnavailableService(super.client);
  @override
  Future<SharedWishlist> read(String link) async {
    throw const PostgrestException(message: 'unavailable', code: 'P0002');
  }
}


