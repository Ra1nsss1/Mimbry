import 'package:flutter/material.dart';

import 'centered_form.dart';
import 'wide_layout.dart';

/// Те саме, що WideListView, але для сторінок із CustomScrollView:
/// на широкому екрані тримає [sliver] колонкою посередині.
class WideSliver extends StatelessWidget {
  const WideSliver({
    super.key,
    required this.sliver,
    this.maxWidth = widePageWidth,
  });

  final Widget sliver;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    if (!CenteredForm.isWide(context)) return sliver;
    return SliverLayoutBuilder(
      builder: (_, constraints) => SliverPadding(
        padding: EdgeInsets.symmetric(
          horizontal: wideSide(constraints.crossAxisExtent, maxWidth),
        ),
        sliver: sliver,
      ),
    );
  }
}
