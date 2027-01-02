import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/link_item.dart';
import 'native_service.dart';

class AppStateData {
  final List<LinkItem> links;
  final List<LinkCategory> categories;
  final ThemeMode themeMode;
  final bool clipboardAutoDetect;
  final bool openInChromeByDefault;
  final bool preferNativeApps;
  final bool showThumbnails;
  final bool cleanTrackingUrls;
  final bool autoFetchTitle;
  final bool appLockEnabled;
  final bool privacyScreenEnabled;
  final AutoLockTimeout autoLockTimeout;
  final LinkSortOrder sortOrder;
  final String lastDismissedClipboardUrl;

  const AppStateData({
    required this.links,
    required this.categories,
    required this.themeMode,
    required this.clipboardAutoDetect,
    required this.openInChromeByDefault,
    required this.preferNativeApps,
    required this.showThumbnails,
    required this.cleanTrackingUrls,
    required this.autoFetchTitle,
    required this.appLockEnabled,
    required this.privacyScreenEnabled,
    required this.autoLockTimeout,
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
  static const String _preferNativeAppsKey = 'lv_prefer_native_apps_v1';
  static const String _showThumbnailsKey = 'lv_show_thumbnails_v1';
  static const String _cleanTrackingKey = 'lv_clean_tracking_v1';
  static const String _autoFetchTitleKey = 'lv_auto_fetch_title_v1';
  static const String _appLockKey = 'lv_app_lock_v1';
  static const String _privacyScreenKey = 'lv_privacy_screen_v1';
  static const String _autoLockTimeoutKey = 'lv_auto_lock_timeout_v1';
  static const String _sortOrderKey = 'lv_sort_order_v1';
  static const String _dismissedClipboardKey = 'lv_dismissed_clip_v1';

  Future<String?> _decryptIfNeeded(String? raw) async {
    if (raw == null || raw.isEmpty) return raw;
    if (raw.startsWith('v1:')) {
      return await NativeService.instance.decryptLocal(raw);
    }
    return raw;
  }

  Future<String> _encryptIfSupported(String plainJson) async {
    final encrypted = await NativeService.instance.encryptLocal(plainJson);
    return encrypted ?? plainJson;
  }

  Future<AppStateData> loadAll() async {
    final prefs = await SharedPreferences.getInstance();

    final rawCategories = await _decryptIfNeeded(prefs.getString(_categoriesKey));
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

    final rawLinksStored = prefs.getString(_linksKey);
    final rawLinks = await _decryptIfNeeded(rawLinksStored);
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

    // Transparently migrate v1 plaintext storage to Android Keystore encrypted storage.
    if (rawLinksStored != null &&
        rawLinksStored.isNotEmpty &&
        !rawLinksStored.startsWith('v1:') &&
        links.isNotEmpty) {
      await saveLinks(links);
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

    final timeoutName = prefs.getString(_autoLockTimeoutKey) ?? 'immediately';
    final autoLockTimeout = AutoLockTimeout.values.firstWhere(
      (e) => e.name == timeoutName,
      orElse: () => AutoLockTimeout.immediately,
    );

    return AppStateData(
      links: links,
      categories: categories,
      themeMode: themeMode,
      clipboardAutoDetect: prefs.getBool(_clipboardAutoDetectKey) ?? true,
      openInChromeByDefault: prefs.getBool(_openInChromeKey) ?? true,
      preferNativeApps: prefs.getBool(_preferNativeAppsKey) ?? true,
      showThumbnails: prefs.getBool(_showThumbnailsKey) ?? true,
      cleanTrackingUrls: prefs.getBool(_cleanTrackingKey) ?? true,
      autoFetchTitle: prefs.getBool(_autoFetchTitleKey) ?? true,
      appLockEnabled: prefs.getBool(_appLockKey) ?? false,
      privacyScreenEnabled: prefs.getBool(_privacyScreenKey) ?? false,
      autoLockTimeout: autoLockTimeout,
      sortOrder: sortOrder,
      lastDismissedClipboardUrl: prefs.getString(_dismissedClipboardKey) ?? '',
    );
  }

  Future<void> saveLinks(List<LinkItem> links) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(links.map((e) => e.toJson()).toList());
    final payload = await _encryptIfSupported(encoded);
    await prefs.setString(_linksKey, payload);
  }

  Future<void> saveCategories(List<LinkCategory> categories) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(categories.map((e) => e.toJson()).toList());
    final payload = await _encryptIfSupported(encoded);
    await prefs.setString(_categoriesKey, payload);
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

  Future<void> savePreferNativeApps(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_preferNativeAppsKey, enabled);
  }

  Future<void> saveShowThumbnails(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showThumbnailsKey, enabled);
  }

  Future<void> saveCleanTrackingUrls(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_cleanTrackingKey, enabled);
  }

  Future<void> saveAutoFetchTitle(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoFetchTitleKey, enabled);
  }

  Future<void> saveAppLockEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_appLockKey, enabled);
  }

  Future<void> savePrivacyScreenEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_privacyScreenKey, enabled);
  }

  Future<void> saveAutoLockTimeout(AutoLockTimeout timeout) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_autoLockTimeoutKey, timeout.name);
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
