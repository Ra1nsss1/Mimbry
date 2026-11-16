import 'dart:io';

import 'package:flutter/material.dart';

import 'library_scope.dart';

class LocalCover extends StatefulWidget {
  const LocalCover(this.reference, {super.key, required this.fallback});
  final String reference;
  final Widget fallback;
  @override
  State<LocalCover> createState() => LocalCoverState();
}

class LocalCoverState extends State<LocalCover> {
  Future<File>? pending;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    pending ??= LibraryScope.of(context).covers.resolve(widget.reference);
  }

  @override
  void didUpdateWidget(LocalCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reference != widget.reference) {
      pending = LibraryScope.of(context).covers.resolve(widget.reference);
    }
  }

  Widget retry() => Tooltip(
    message: 'Не вдалося завантажити обкладинку. Натисни, щоб повторити.',
    child: InkWell(
      onTap: () => setState(() {
        pending = LibraryScope.of(context).covers.resolve(widget.reference);
      }),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.fallback,
          const Center(child: Icon(Icons.refresh, color: Colors.white)),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<File>(
    future: pending,
    builder: (context, snapshot) {
      if (snapshot.hasError) return retry();
      if (!snapshot.hasData) {
        return Stack(
          fit: StackFit.expand,
          children: [
            widget.fallback,
            const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ],
        );
      }
      return Image.file(
        snapshot.data!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, error, stack) => retry(),
      );
    },
  );
}
