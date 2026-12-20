import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/screens/settings_pages.dart';

void main() {
  testWidgets('Welcome dots and swipe switch between three slides', (
    tester,
  ) async {
    // Екран телефона, щоб кружечки помістилися без прокручування.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: WelcomePage(accountRequired: true)),
    );
    expect(find.text('Дім для кожної книжки'), findsOneWidget);

    // Натискання на третій кружечок відкриває третій слайд.
    await tester.tap(find.bySemanticsLabel('Слайд 3 з 3'));
    await tester.pumpAndSettle();
    expect(find.text('Цілі та підсумки'), findsOneWidget);

    // Свайп праворуч повертає на попередній слайд.
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Щоденник читання'), findsOneWidget);

    // Кнопки залишаються на місці на будь-якому слайді.
    expect(find.text('Почати'), findsOneWidget);
    expect(find.text('У мене вже є акаунт'), findsOneWidget);
  });
}
