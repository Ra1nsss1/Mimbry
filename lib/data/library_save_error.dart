import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

String librarySaveError(Object error) {
  if (error is FormatException) return error.message;
  if (error is StorageException) {
    return 'Не вдалося зберегти файл обкладинки у Storage. Код: ${error.statusCode ?? 'невідомий'}. ${error.message}';
  }
  if (error is TimeoutException) {
    return 'Сервер не підтвердив збереження за 45 секунд. Код: SAVE_TIMEOUT. Результат запису невідомий; повторно відкрий бібліотеку перед наступною спробою.';
  }
  if (error is PostgrestException) {
    final code = error.code ?? 'NO_CODE';
    final message = switch (code) {
      '57014' => 'Сервер перервав запит через обмеження часу виконання.',
      '53200' => 'Серверу бази даних не вистачило пам’яті.',
      '53100' => 'На сервері бази даних закінчилося місце.',
      '42501' => 'Сервер відхилив доступ до збереження бібліотеки.',
      'PGRST301' || 'PGRST303' => 'Сесія входу недійсна або завершилася.',
      '54000' || '413' => 'Перевищено допустимий розмір даних.',
      _ => 'Сервер відхилив збереження бібліотеки.',
    };
    // Report only the server message, never request headers, details or payload.
    var detail = error.message.replaceAll(RegExp(r'https?://\S+'), '[адреса]');
    detail = detail.replaceAll(
      RegExp(r'Bearer\s+\S+', caseSensitive: false),
      '[токен]',
    );
    if (detail.length > 250) detail = '${detail.substring(0, 250)}…';
    return '$message Код: $code.\n$detail';
  }
  return 'Збереження не підтверджено. Тип помилки: ${error.runtimeType}. Перевір доступність Supabase.';
}
