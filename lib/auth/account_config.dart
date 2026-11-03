import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_service.dart';

abstract final class AccountConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publicKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static Future<AccountService?> connect() async {
    // Без конфігурації локальна бібліотека продовжує працювати.
    if (url.isEmpty && publicKey.isEmpty) return null;
    if (url.isEmpty || publicKey.isEmpty) {
      throw const FormatException(
        'Вкажи і SUPABASE_URL, і SUPABASE_PUBLISHABLE_KEY.',
      );
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const FormatException(
        'Перевір SUPABASE_URL: потрібна HTTPS-адреса проєкту.',
      );
    }
    if (!isPublicKey(publicKey)) {
      throw const FormatException(
        'Для застосунку потрібний публічний ключ Supabase.',
      );
    }
    await Supabase.initialize(
      url: url,
      publishableKey: publicKey,
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
    );
    return SupabaseAccounts(Supabase.instance.client);
  }

  static bool isPublicKey(String value) {
    if (value.startsWith('sb_publishable_')) return value.length > 20;
    try {
      final parts = value.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is Map && payload['role'] == 'anon';
    } catch (_) {
      return false;
    }
  }
}
