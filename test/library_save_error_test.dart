import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mimbry/data/library_save_error.dart';

void main() {
  test('preserves actionable server error code and message', () {
    final text = librarySaveError(const PostgrestException(code: '57014', message: 'canceling statement due to statement timeout'));
    expect(text, contains('57014'));
    expect(text, contains('statement timeout'));
  });
  test('timeout does not claim the server rejected or completed a write', () {
    expect(librarySaveError(TimeoutException('timeout')), contains('Результат запису невідомий'));
  });
  test('request URL and bearer token are not displayed', () {
    final text = librarySaveError(const PostgrestException(code: 'x', message: 'GET https://example.com?key=secret Bearer token123'));
    expect(text, isNot(contains('secret')));
    expect(text, isNot(contains('token123')));
  });
}
