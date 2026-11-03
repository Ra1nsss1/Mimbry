import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mimbry/auth/account_service.dart';

void main() {
  test('Supabase adapter sends signup, login, OTP recovery and password update to the correct endpoints', () async {
    final requests = <http.Request>[];
    final user = {
      'id': 'reader-123',
      'email': 'reader@example.com',
      'aud': 'authenticated',
      'created_at': '2026-01-01T00:00:00Z',
      'app_metadata': <String, dynamic>{},
      'user_metadata': <String, dynamic>{},
    };
    final exp =
        DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
        1000;
    String segment(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final accessToken =
        '${segment({'alg': 'HS256'})}.${segment({'sub': 'reader-123', 'exp': exp, 'aud': 'authenticated'})}.signature';
    final session = {
      'access_token': accessToken,
      'token_type': 'bearer',
      'refresh_token': 'test-refresh',
      'expires_in': 3600,
      'user': user,
    };
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-public-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((request) async {
        requests.add(request);
        final path = request.url.path;
        if (path.endsWith('/logout')) return http.Response('', 204);
        final Object body = switch (path) {
          '/auth/v1/signup' => {'user': user},
          '/auth/v1/token' || '/auth/v1/verify' => session,
          '/auth/v1/user' => user,
          _ => <String, dynamic>{},
        };
        return http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final service = SupabaseAccounts(client);
    try {
      await service.signUp(' reader@example.com ', 'password123');
      expect(service.user, isNull);
      expect(jsonDecode(requests.last.body)['email'], 'reader@example.com');
      await service.confirmEmail('reader@example.com', '123456');
      expect(jsonDecode(requests.last.body)['type'], 'signup');
      expect(service.user?.id, 'reader-123');
      await service.signOut();
      expect(requests.last.url.queryParameters['scope'], 'local');
      expect(service.user, isNull);
      await service.signIn('reader@example.com', 'password123');
      expect(requests.last.url.queryParameters['grant_type'], 'password');
      await service.signOut();
      await service.sendRecovery('reader@example.com');
      expect(requests.last.url.path, '/auth/v1/recover');
      await service.confirmRecovery('reader@example.com', '654321');
      expect(jsonDecode(requests.last.body)['type'], 'recovery');
      expect(service.recovering, isTrue);
      await service.updatePassword('new-password123');
      expect(requests.last.url.path, '/auth/v1/user');
      expect(jsonDecode(requests.last.body)['password'], 'new-password123');
      expect(service.recovering, isFalse);
      await service.resendConfirmation('reader@example.com');
      expect(requests.last.url.path, '/auth/v1/resend');
      expect(jsonDecode(requests.last.body)['type'], 'signup');
    } finally {
      service.dispose();
      await client.dispose();
    }
  });
}
