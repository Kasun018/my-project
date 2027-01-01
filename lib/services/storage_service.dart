import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/link_item.dart';

class AppStateData {
  final List<LinkItem> links;
  final List<LinkCategory> categories;
  final ThemeMode themeMode;
  final bool clipboardAutoDetect;
  final bool openInChromeByDefault;
  final LinkSortOrder sortOrder;
  final String lastDismissedClipboardUrl;

  const AppStateData({
    required this.links,
    required this.categories,
    required this.themeMode,
    required this.clipboardAutoDetect,
    required this.openInChromeByDefault,
    required this.sortOrder,
    required this.lastDismissedClipboardUrl,
  });
}

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  static const String _linksKey = 'lv_links_v1';
  static const String _categoriesKey = 'lv_categories_v1';
  static const String _themeModeKey = 'lv_theme_mode_v1';
  static const String _clipboardAutoDetectKey = 'lv_clipboard_detect_v1';
  static const String _openInChromeKey = 'lv_open_in_chrome_v1';
  static const String _sortOrderKey = 'lv_sort_order_v1';
  static const String _dismissedClipboardKey = 'lv_dismissed_clip_v1';

  Future<AppStateData> loadAll() async {
    final prefs = await SharedPreferences.getInstance();

    final rawCategories = prefs.getString(_categoriesKey);
    List<LinkCategory> categories = List<LinkCategory>.from(LinkCategory.defaults);
    if (rawCategories != null && rawCategories.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCategories);
        if (decoded is List) {
          final parsed = decoded
              .whereType<Map<String, dynamic>>()
              .map(LinkCategory.fromJson)
              .toList();
          if (parsed.isNotEmpty) {
            categories = parsed;
            if (!categories.any((c) => c.id == 'general')) {
              categories.insert(0, LinkCategory.defaults.first);
            }
          }
        }
      } catch (_) {
        categories = List<LinkCategory>.from(LinkCategory.defaults);
      }
    }

    final rawLinks = prefs.getString(_linksKey);
    List<LinkItem> links = [];
    if (rawLinks != null && rawLinks.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawLinks);
        if (decoded is List) {
          links = decoded
              .whereType<Map<String, dynamic>>()
              .map(LinkItem.fromJson)
              .toList();
        }
      } catch (_) {
        links = [];
      }
    }

    final themeName = prefs.getString(_themeModeKey) ?? 'system';
    final themeMode = switch (themeName) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    final sortName = prefs.getString(_sortOrderKey) ?? 'favoritesFirst';
    final sortOrder = LinkSortOrder.values.firstWhere(
      (e) => e.name == sortName,
      orElse: () => LinkSortOrder.favoritesFirst,
    );

    return AppStateData(
      links: links,
      categories: categories,
      themeMode: themeMode,
      clipboardAutoDetect: prefs.getBool(_clipboardAutoDetectKey) ?? true,
      openInChromeByDefault: prefs.getBool(_openInChromeKey) ?? true,
      sortOrder: sortOrder,
      lastDismissedClipboardUrl: prefs.getString(_dismissedClipboardKey) ?? '',
    );
  }

  Future<void> saveLinks(List<LinkItem> links) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(links.map((e) => e.toJson()).toList());
    await prefs.setString(_linksKey, encoded);
  }

  Future<void> saveCategories(List<LinkCategory> categories) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(categories.map((e) => e.toJson()).toList());
    await prefs.setString(_categoriesKey, encoded);
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await prefs.setString(_themeModeKey, value);
  }

  Future<void> saveClipboardAutoDetect(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_clipboardAutoDetectKey, enabled);
  }

  Future<void> saveOpenInChromeByDefault(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_openInChromeKey, enabled);
  }

  Future<void> saveSortOrder(LinkSortOrder order) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sortOrderKey, order.name);
  }

  Future<void> saveLastDismissedClipboardUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dismissedClipboardKey, url);
  }
}
