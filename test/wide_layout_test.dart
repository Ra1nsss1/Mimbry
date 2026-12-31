import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/widgets/wide_layout.dart';

void main() {
  Future<Rect> content(WidgetTester tester, Size screen) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: WideListView(
          padding: EdgeInsets.all(20),
          children: [SizedBox(key: ValueKey('box'), height: 40)],
        ),
      ),
    );
    return tester.getRect(find.byKey(const ValueKey('box')));
  }

  testWidgets('A wide page is a centred column', (tester) async {
    final box = await content(tester, const Size(1400, 900));
    expect(box.width, widePageWidth - 40);
    expect(box.center.dx, 700);
  });

  testWidgets('A phone page takes the whole width', (tester) async {
    expect((await content(tester, const Size(390, 844))).width, 350);
    expect((await content(tester, const Size(844, 390))).width, 804);
  });
}
