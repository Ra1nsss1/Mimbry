import 'dart:typed_data';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mimbry/data/friends.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/friend_profile_page.dart';
import 'package:mimbry/screens/friends_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

SupabaseClient testClient(MockClientHandler handler) => SupabaseClient(
  'https://example.supabase.co',
  'public-key',
  httpClient: MockClient(handler),
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

// Сервіс у пам'яті замість Supabase: екран працює з ним так само.
class FakeFriends extends FriendsService {
  FakeFriends([List<Map<String, dynamic>>? people])
    : people = people ?? [],
      super(testClient((_) async => http.Response('', 500)));

  final List<Map<String, dynamic>> people;
  final calls = <String>[];
  String? failWith;

  @override
  Future<String> myCode() async => '1A2B3C4D';

  @override
  Future<List<Friend>> list() async {
    if (failWith != null) {
      throw PostgrestException(message: 'error', code: failWith);
    }
    return people.map(Friend.fromJson).toList();
  }

  Map<String, dynamic> profileJson = {
    'name': 'Оля',
    'hidden': false,
    'books': [
      {
        'id': '1',
        'title': 'Прочитана',
        'status': 'finished',
        'rating': 4,
        'review': 'Дуже раджу',
        'finished': '2026-12-01T00:00:00.000',
      },
      {
        'id': '2',
        'title': 'Поточна',
        'status': 'reading',
        'page': 50,
        'pages': 200,
      },
    ],
  };

  @override
  Future<FriendProfile> profile(String id) async {
    calls.add('profile $id');
    return FriendProfile.fromJson(profileJson);
  }

  @override
  Future<Uint8List> cover(String path) async {
    calls.add('cover $path');
    // Справжня картинка 1×1, щоб Image.memory її розібрав.
    return base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
    );
  }

  @override
  Future<FriendState> request(String code) async {
    calls.add('request ${parseFriendCode(code)}');
    people.add({'id': 'new', 'name': 'Марко', 'state': 'outgoing'});
    return FriendState.outgoing;
  }

  @override
  Future<void> accept(String id) async {
    calls.add('accept $id');
    people.firstWhere((p) => p['id'] == id)['state'] = 'friend';
  }

  @override
  Future<void> remove(String id) async {
    calls.add('remove $id');
    people.removeWhere((p) => p['id'] == id);
  }
}

Future<void> openFriends(WidgetTester tester, FakeFriends service) async {
  tester.view.physicalSize = const Size(400, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: FriendsPage(service: service)));
  await tester.pumpAndSettle();
}

void main() {
  test('friend codes tolerate dashes, spaces and lower case', () {
    expect(parseFriendCode(' 1a2b-3c4d '), '1A2B3C4D');
    expect(formatFriendCode('1A2B3C4D'), '1A2B-3C4D');
    for (final invalid in ['', '1A2B3C4', '1A2B3C4D5', 'GGGGGGGG']) {
      expect(() => parseFriendCode(invalid), throwsFormatException);
    }
  });

  test('service calls the protected RPCs', () async {
    final sent = <String, dynamic>{};
    final client = testClient((request) async {
      final name = request.url.pathSegments.last;
      sent[name] = jsonDecode(request.body.isEmpty ? '{}' : request.body);
      final result = switch (name) {
        'get_friend_code' => '1A2B3C4D',
        'send_friend_request' => 'friend',
        'list_friends' => [
          {'id': 'olya', 'name': 'Olya', 'state': 'incoming', 'avatar': ''},
        ],
        _ => null,
      };
      return http.Response(
        jsonEncode(result),
        200,
        headers: {'content-type': 'application/json'},
        request: request,
      );
    });
    final service = FriendsService(client);
    expect(await service.myCode(), '1A2B3C4D');
    expect((await service.list()).single.state, FriendState.incoming);
    expect(await service.request('aaaa-bbbb'), FriendState.friend);
    await service.accept('olya');
    await service.remove('olya');
    expect(sent['send_friend_request'], {'p_code': 'AAAABBBB'});
    expect(sent['accept_friend_request'], {'p_user': 'olya'});
    expect(sent['remove_friend'], {'p_user': 'olya'});
    await client.dispose();
  });

  testWidgets('shows my code and sends a request by code', (tester) async {
    final server = FakeFriends();
    await openFriends(tester, server);
    expect(find.text('1A2B-3C4D'), findsOneWidget);
    expect(find.textContaining('поки нікого'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'коротко');
    await tester.tap(find.text('надіслати заявку'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Код має 8 символів'), findsOneWidget);
    expect(server.calls.any((c) => c.startsWith('request')), isFalse);

    await tester.enterText(find.byType(TextField), 'aaaa-bbbb');
    await tester.tap(find.text('надіслати заявку'));
    await tester.pumpAndSettle();
    expect(server.calls, contains('request AAAABBBB'));
    expect(find.text('Чекають на відповідь'), findsOneWidget);
    expect(find.text('Марко'), findsOneWidget);
  });

  testWidgets('accepts a request and removes a friend after confirmation', (
    tester,
  ) async {
    final server = FakeFriends([
      {'id': 'olya', 'name': 'Оля', 'state': 'incoming', 'avatar': ''},
    ]);
    await openFriends(tester, server);
    expect(find.text('Хочуть дружити'), findsOneWidget);
    await tester.tap(find.byTooltip('Прийняти'));
    await tester.pumpAndSettle();
    expect(find.text('Мої друзі'), findsOneWidget);

    await tester.tap(find.byTooltip('Видалити з друзів'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Скасувати'));
    await tester.pumpAndSettle();
    expect(find.text('Оля'), findsOneWidget);

    await tester.tap(find.byTooltip('Видалити з друзів'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Підтвердити'));
    await tester.pumpAndSettle();
    expect(find.text('Оля'), findsNothing);
    expect(server.calls, contains('remove olya'));
  });

  testWidgets('loading error can be retried', (tester) async {
    final server = FakeFriends()..failWith = 'PGRST202';
    await openFriends(tester, server);
    expect(find.textContaining('ще не налаштовані'), findsOneWidget);
    server.failWith = null;
    await tester.tap(find.text('спробувати ще раз'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ще не налаштовані'), findsNothing);
    expect(find.text('1A2B-3C4D'), findsOneWidget);
  });

  test('friend profile keeps only safe fields and splits the shelves', () {
    final profile = FriendProfile.fromJson({
      'name': 'Оля',
      'books': [
        {'id': '1', 'title': 'А', 'status': 'finished', 'rating': 9},
        {'id': '2', 'title': 'Б', 'status': 'reading'},
      ],
    });
    expect(profile.hidden, isFalse);
    expect(profile.finished.single.book.rating, 5);
    expect(profile.reading.single.book.status, ReadingStatus.reading);
    expect(FriendProfile.fromJson({'hidden': true}).books, isEmpty);
  });

  testWidgets('tapping a friend opens their books and reviews', (tester) async {
    final server = FakeFriends([
      {'id': 'olya', 'name': 'Оля', 'state': 'friend', 'avatar': ''},
    ]);
    await openFriends(tester, server);
    await tester.tap(find.text('Оля'));
    await tester.pumpAndSettle();
    expect(server.calls, contains('profile olya'));
    expect(find.text('Читає зараз'), findsOneWidget);
    expect(find.text('сторінка 50 з 200'), findsOneWidget);
    expect(
      find.text('Прочитана'),
      findsWidgets,
    ); // назва ще й на заглушці обкладинки
    expect(find.text('Дуже раджу'), findsOneWidget); // в останніх відгуках
    expect(find.text('Останні відгуки'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('прочитано'), findsOneWidget); // підпис статистики
  });

  testWidgets('tapping a cover on the shelf shows the review', (tester) async {
    final server = FakeFriends([
      {'id': 'olya', 'name': 'Оля', 'state': 'friend', 'avatar': ''},
    ]);
    await openFriends(tester, server);
    await tester.tap(find.text('Оля'));
    await tester.pumpAndSettle();
    // Значок відгуку є лише на плитці полиці.
    final tile = find.byIcon(Icons.chat_bubble_outline);
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Дуже раджу'),
      ),
      findsOneWidget,
    );
    expect(find.text('прочитано 1.12.2026'), findsWidgets);
  });

  test('big page counts fit into a stat tile', () {
    expect(compactNumber(9800), '9800');
    expect(compactNumber(12345), '12,3 тис');
    expect(compactNumber(20000), '20 тис');
  });

  testWidgets('hidden profile shows only the name', (tester) async {
    final server = FakeFriends([
      {'id': 'olya', 'name': 'Оля', 'state': 'friend', 'avatar': ''},
    ])..profileJson = {'name': 'Оля', 'hidden': true, 'books': []};
    await tester.pumpWidget(
      MaterialApp(
        home: FriendProfilePage(
          service: server,
          friend: Friend.fromJson(server.people.single),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('не показує свої книги'), findsOneWidget);
    expect(find.text('Прочитане'), findsNothing);
  });

  testWidgets('each cover is downloaded once even after rebuilds', (
    tester,
  ) async {
    final server = FakeFriends([
      {'id': 'olya', 'name': 'Оля', 'state': 'friend', 'avatar': ''},
    ]);
    (server.profileJson['books'] as List).first['cover_path'] = 'olya/1.png';
    await openFriends(tester, server);
    await tester.tap(find.text('Оля'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -40));
      await tester.pumpAndSettle();
    }
    expect(server.calls.where((c) => c == 'cover olya/1.png').length, 1);
    expect(find.byType(Image), findsWidgets);
  });
}
