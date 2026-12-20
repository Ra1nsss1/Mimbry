import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/widgets/centered_form.dart';

void main() {
  Future<Rect> placeForm(
    WidgetTester tester,
    Size screen, {
    double maxWidth = 480,
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CenteredForm(
            maxWidth: maxWidth,
            children: const [SizedBox(key: Key('field'), height: 200)],
          ),
        ),
      ),
    );
    return tester.getRect(find.byKey(const Key('field')));
  }

  testWidgets('On a phone the form stays at the top, as before', (
    tester,
  ) async {
    final field = await placeForm(tester, const Size(390, 844));
    expect(field.top, 24);
    expect(field.width, 390 - 48);
  });

  testWidgets('On a laptop the form is centred and wider', (tester) async {
    final field = await placeForm(tester, const Size(1440, 900));
    expect(field.center.dy, closeTo(450, 1));
    expect(field.center.dx, closeTo(720, 1));
    expect(field.width, CenteredForm.wideMaxWidth - 48);
  });

  testWidgets('An unlimited form (new password) is full width only on phone', (
    tester,
  ) async {
    final phone = await placeForm(
      tester,
      const Size(600, 900),
      maxWidth: double.infinity,
    );
    expect(phone.width, 600 - 48);
    final laptop = await placeForm(
      tester,
      const Size(1900, 950),
      maxWidth: double.infinity,
    );
    expect(laptop.width, CenteredForm.wideMaxWidth - 48);
  });

  testWidgets('A phone on its side keeps the phone layout', (tester) async {
    final field = await placeForm(tester, const Size(844, 390));
    expect(field.top, 24);
  });
}
