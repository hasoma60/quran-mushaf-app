import 'package:flutter/material.dart';

import '../../core/theme/mushaf_theme.dart';
import 'adaptive/adaptive_page.dart' show ChromeAction;

/// شريط رأس/تذييل الصفحة (الجزء/السورة أو الحزب/الصفحة) مع أزرار اختيارية.
class PageChromeBar extends StatelessWidget {
  const PageChromeBar({
    super.key,
    required this.theme,
    required this.right,
    required this.left,
    this.onChromeAction,
  });

  final MushafTheme theme;
  final String right;
  final String left;
  final ValueChanged<ChromeAction>? onChromeAction;

  @override
  Widget build(BuildContext context) {
    final actions = onChromeAction == null
        ? null
        : [
            _ChromeIcon(
              icon: Icons.list_alt,
              tooltip: 'الفهرس',
              theme: theme,
              onTap: () => onChromeAction!(ChromeAction.openIndex),
            ),
            _ChromeIcon(
              icon: Icons.search,
              tooltip: 'البحث',
              theme: theme,
              onTap: () => onChromeAction!(ChromeAction.openSearch),
            ),
            _ChromeIcon(
              icon: Icons.bookmarks_outlined,
              tooltip: 'العلامات والملاحظات',
              theme: theme,
              onTap: () => onChromeAction!(ChromeAction.openBookmarks),
            ),
            _ChromeIcon(
              icon: Icons.settings_outlined,
              tooltip: 'الإعدادات',
              theme: theme,
              onTap: () => onChromeAction!(ChromeAction.openSettings),
            ),
          ];

    return Container(
      color: theme.chromeBar,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Text(
            right,
            style: TextStyle(
              color: theme.chromeText,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              left,
              textAlign: actions == null ? TextAlign.left : TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.chromeText,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ...?actions,
        ],
      ),
    );
  }
}

class _ChromeIcon extends StatelessWidget {
  const _ChromeIcon({
    required this.icon,
    required this.tooltip,
    required this.theme,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final MushafTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, size: 20, color: theme.chromeText),
    );
  }
}
