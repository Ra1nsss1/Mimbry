import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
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
  // На телефоні це файл на диску, у браузері — байти з хмари.
  Future<Object>? pending;
  Future<Object> load() {
    final covers = LibraryScope.of(context).covers;
    return kIsWeb
        ? covers.bytes(widget.reference)
        : covers.resolve(widget.reference);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    pending ??= load();
  }

  @override
  void didUpdateWidget(LocalCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reference != widget.reference) {
      pending = load();
    }
  }

  Widget retry() => Tooltip(
    message: 'Не вдалося завантажити обкладинку. Натисни, щоб повторити.',
    child: InkWell(
      onTap: () => setState(() {
        pending = load();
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
  Widget build(BuildContext context) => FutureBuilder<Object>(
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
      final data = snapshot.data!;
      // Обкладинка зберігається до 600×900, а плитка на екрані значно менша.
      // Декодуємо картинку одразу під розмір плитки: менше пам'яті й ривків.
      return LayoutBuilder(
        builder: (context, box) {
          final width = decodeWidth(
            box,
            MediaQuery.devicePixelRatioOf(context),
          );
          return data is Uint8List
              ? Image.memory(
                  data,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  cacheWidth: width,
                  errorBuilder: (_, error, stack) => retry(),
                )
              : Image.file(
                  data as File,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  cacheWidth: width,
                  errorBuilder: (_, error, stack) => retry(),
                );
        },
      );
    },
  );
}

/// Ширина, до якої варто декодувати обкладинку (пропорції 2:3) у цьому місці.
int? decodeWidth(BoxConstraints box, double pixelRatio) {
  if (!box.hasBoundedWidth && !box.hasBoundedHeight) return null;
  final byWidth = box.hasBoundedWidth ? box.maxWidth : 0.0;
  final byHeight = box.hasBoundedHeight ? box.maxHeight / 1.5 : 0.0;
  final width = (max(byWidth, byHeight) * pixelRatio).ceil();
  return width <= 0 || width >= 600 ? null : width;
}
