import 'package:flutter/material.dart';

import 'common.dart';

/// Один пункт бічного меню.
class SideMenuItem {
  const SideMenuItem(
    this.icon,
    this.label,
    this.onTap, {
    this.selected = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
}

/// Бічне меню для широкого екрана. Замінює нижню панель телефона.
///
/// Меню саме нічого не відкриває: воно отримує готові пункти з діями,
/// тому не залежить від екранів і його легко перевірити тестом.
class SideMenu extends StatelessWidget {
  const SideMenu({
    super.key,
    required this.tabs,
    required this.links,
    required this.onAdd,
  });

  /// Чотири головні вкладки.
  final List<SideMenuItem> tabs;

  /// Додаткові сторінки під кнопкою «додати книгу».
  final List<SideMenuItem> links;
  final VoidCallback onAdd;

  static const width = 232.0;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.outline)),
      ),
      // Material потрібен, щоб підсвітка пунктів малювалася поверх тла.
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          right: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 20),
            children: [
              Row(
                children: [
                  const SizedBox(width: 6),
                  Image.asset(
                    'assets/images/fox.png',
                    width: 46,
                    height: 46,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'mimbry',
                    style: TextStyle(
                      fontFamily: 'Fraunces',
                      fontStyle: FontStyle.italic,
                      fontSize: 28,
                      color: p.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              for (final item in tabs) _SideMenuTile(item),
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 20),
                label: const Text('додати книгу'),
              ),
              const SizedBox(height: 14),
              Divider(color: p.outline),
              const SizedBox(height: 6),
              for (final item in links) _SideMenuTile(item),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideMenuTile extends StatelessWidget {
  const _SideMenuTile(this.item);
  final SideMenuItem item;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final color = item.selected ? p.primary : p.onSurfaceVariant;
    return Semantics(
      selected: item.selected,
      button: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Material(
          color: item.selected ? p.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: item.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  Icon(item.icon, size: 21, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: item.selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
