import 'package:flutter/material.dart';

import 'centered_form.dart';
import 'wide_layout.dart';

/// Ставить один блок посередині широкого екрана. Потрібен там, де тло
/// має йти на всю ширину вікна, а текст на ньому ні.
class WideColumn extends StatelessWidget {
  const WideColumn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!CenteredForm.isWide(context)) return child;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: widePageWidth),
        child: child,
      ),
    );
  }
}
