import 'package:flutter/material.dart';

import 'centered_form.dart';
import 'wide_layout.dart';

/// Тримає круглу кнопку «+» біля колонки з текстом, а не в далекому
/// кутку широкого вікна. На телефоні кнопка лишається на своєму місці.
class WideFab extends StatelessWidget {
  const WideFab({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!CenteredForm.isWide(context)) return child;
    return Padding(
      padding: EdgeInsets.only(
        right: wideSide(MediaQuery.sizeOf(context).width, widePageWidth),
      ),
      child: child,
    );
  }
}
