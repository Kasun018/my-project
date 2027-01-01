import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';
import '../services/native_service.dart';
import '../services/storage_service.dart';
import '../widgets/add_edit_link_sheet.dart';
import '../widgets/link_card.dart';
import '../widgets/lock_screen.dart';
import 'categories_sheet.dart';
import 'settings_sheet.dart';

class HomeScreen extends StatefulWidget {
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  const HomeScreen({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  final _storage = StorageService.instance;
  final _native = NativeService.instance;

  List<LinkItem> _links = [];
  List<LinkCategory> _categories = List<LinkCategory>.from(LinkCategory.defaults);
  String _selectedFilter = 'all'; // 'all', 'favorites', 'private', or category.id
  String _searchQuery = '';
  bool _clipboardAutoDetect = true;
  bool _openInChromeByDefault = true;
  bool _cleanTrackingUrls = true;
  bool _autoFetchTitle = true;
  bool _appLockEnabled = false;
  bool _privacyScreenEnabled = false;
  AutoLockTimeout _autoLockTimeout = AutoLockTimeout.immediately;
  LinkSortOrder _sortOrder = LinkSortOrder.favoritesFirst;
  String _lastDismissedClipboardUrl = '';
  String? _detectedClipboardUrl;

  bool _isLoading = true;
  bool _isLocked = false;
  bool _privateVaultUnlocked = false;
  String? _lockError;
  DateTime? _backgroundedAt;
  bool _isCheckingClipboard = false;
  bool _isAuthenticating = false;

  final ValueNotifier<int> _categoriesRevision = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController.addListener(() {
      final q = _searchController.text;
      if (q != _searchQuery) {
        setState(() => _searchQuery = q);
      }
    });
    _native.setIncomingHandler(_handleIncomingPayload);
    _initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _categoriesRevision.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isLoading) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (!_isAuthenticating) {
        _backgroundedAt = DateTime.now();
        if (_appLockEnabled && _autoLockTimeout == AutoLockTimeout.immediately) {
          setState(() {
            _isLocked = true;
            _privateVaultUnlocked = false;
          });
        }
      }
      return;
    }

    if (state == AppLifecycleState.resumed) {
      if (_appLockEnabled && !_isLocked && _backgroundedAt != null) {
        final elapsed = DateTime.now().difference(_backgroundedAt!);
        if (elapsed >= _autoLockTimeout.duration) {
          setState(() {
            _isLocked = true;
            _privateVaultUnlocked = false;
          });
        }
      }
      _backgroundedAt = null;
      if (!_isLocked) {
        Future.delayed(const Duration(milliseconds: 280), () {
          if (mounted) _checkClipboardForLink();
        });
      }
    }
  }

  Future<void> _initialize() async {
    final data = await _storage.loadAll();
    if (!mounted) return;
    setState(() {
      _links = data.links;
      _categories = data.categories;
      _clipboardAutoDetect = data.clipboardAutoDetect;
      _openInChromeByDefault = data.openInChromeByDefault;
      _cleanTrackingUrls = data.cleanTrackingUrls;
      _autoFetchTitle = data.autoFetchTitle;
      _appLockEnabled = data.appLockEnabled;
      _privacyScreenEnabled = data.privacyScreenEnabled;
      _autoLockTimeout = data.autoLockTimeout;
      _sortOrder = data.sortOrder;
      _lastDismissedClipboardUrl = data.lastDismissedClipboardUrl;
      _isLocked = data.appLockEnabled;
      _isLoading = false;
    });
    _categoriesRevision.value++;

    await _native.setPrivacyScreen(data.privacyScreenEnabled);

    final initial = await _native.getInitialIncoming();
    if (!mounted) return;
    if (initial != null) {
      if (!_isLocked) {
        _handleIncomingPayload(initial);
      }
    } else if (!_isLocked) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _checkClipboardForLink();
      });
    }
  }

  Future<void> _unlockApp() async {
    if (_isAuthenticating) return;
    _isAuthenticating = true;
    final res = await _native.authenticate(
      title: 'Unlock LinkVault',
      subtitle: 'Verify with fingerprint, face, or PIN',
    );
    _isAuthenticating = false;
    if (!mounted) return;
    if (res.success) {
      setState(() {
        _isLocked = false;
        _privateVaultUnlocked = true;
        _lockError = null;
      });
      _checkClipboardForLink();
    } else {
      setState(() => _lockError = res.error ?? 'Authentication cancelled');
    }
  }

  Future<bool> _ensurePrivateAccess({String reason = 'Verify to access Private Vault'}) async {
    if (_privateVaultUnlocked) return true;
    if (_isAuthenticating) return false;
    _isAuthenticating = true;
    final res = await _native.authenticate(
      title: 'Private Vault',
      subtitle: reason,
    );
    _isAuthenticating = false;
    if (!mounted) return false;
    if (res.success) {
      setState(() => _privateVaultUnlocked = true);
      return true;
    }
    _showSnack(res.error ?? 'Authentication required');
    return false;
  }

  void _handleIncomingPayload(IncomingPayload payload) {
    if (!mounted) return;
    if (payload.type == 'quick_save_clipboard') {
      _quickSaveFromClipboard();
      return;
    }
    if (payload.type == 'open_reminder') {
      _handleReminderOpen(payload);
      return;
    }
    if (payload.type == 'shared_text') {
      var extracted = UrlHelper.extractFirstUrl(payload.text) ?? payload.text;
      if (_cleanTrackingUrls) {
        extracted = UrlHelper.cleanTrackingParams(extracted);
      }
      final cleanTitle = payload.title.trim().isNotEmpty
          ? payload.title.trim()
          : (UrlHelper.normalizeUrl(extracted) != null
              ? UrlHelper.suggestTitleFromUrl(extracted)
              : '');
      _openAddEditSheet(
        initialUrl: extracted,
        initialTitle: cleanTitle,
      );
    }
  }

  Future<void> _handleReminderOpen(IncomingPayload payload) async {
    if (payload.isPrivate) {
      final ok = await _ensurePrivateAccess(
        reason: 'Verify to open private reminder link',
      );
      if (!ok || !mounted) return;
    }
    final url = payload.text;
    if (url.isNotEmpty) {
      await _openRawUrlInChrome(url);
    }
  }

  Future<void> _checkClipboardForLink({bool forceShow = false}) async {
    if ((!_clipboardAutoDetect && !forceShow) || _isCheckingClipboard || _isLocked) {
      return;
    }
    _isCheckingClipboard = true;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final raw = data?.text;
      var url = UrlHelper.extractFirstUrl(raw);
      if (!mounted) return;

      if (url == null) {
        if (_detectedClipboardUrl != null) {
          setState(() => _detectedClipboardUrl = null);
        }
        return;
      }

      if (_cleanTrackingUrls) {
        url = UrlHelper.cleanTrackingParams(url);
      }

      final alreadySaved = _links.any((l) => l.url == url);
      if (!forceShow && (alreadySaved || url == _lastDismissedClipboardUrl)) {
        if (_detectedClipboardUrl != null) {
          setState(() => _detectedClipboardUrl = null);
        }
        return;
      }

      setState(() => _detectedClipboardUrl = url);
    } catch (_) {
      // Clipboard may be unavailable before window focus.
    } finally {
      _isCheckingClipboard = false;
    }
  }

  Future<void> _quickSaveFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      var url = UrlHelper.extractFirstUrl(data?.text);
      if (!mounted) return;
      if (url == null) {
        _showSnack('No valid link found in clipboard');
        return;
      }
      if (_cleanTrackingUrls) {
        url = UrlHelper.cleanTrackingParams(url);
      }
      await _openAddEditSheet(
        initialUrl: url,
        initialTitle: UrlHelper.suggestTitleFromUrl(url),
      );
    } catch (_) {
      if (mounted) _showSnack('Could not read clipboard');
    }
  }

  Future<void> _dismissDetectedClipboard() async {
    final dismissed = _detectedClipboardUrl;
    if (dismissed == null) return;
    setState(() {
      _lastDismissedClipboardUrl = dismissed;
      _detectedClipboardUrl = null;
    });
    await _storage.saveLastDismissedClipboardUrl(dismissed);
  }

  void _showSnack(String message, {SnackBarAction? action}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        action: action,
      ),
    );
  }

  LinkCategory _categoryForId(String id) {
    return _categories.firstWhere(
      (c) => c.id == id,
      orElse: () => _categories.firstWhere(
        (c) => c.id == 'general',
        orElse: () => LinkCategory.defaults.first,
      ),
    );
  }

  List<LinkItem> get _filteredLinks {
    final query = _searchQuery.trim().toLowerCase();
    final filtered = _links.where((item) {
      if (_selectedFilter == 'private') {
        if (!item.isPrivate) return false;
      } else {
        // Keep private links hidden from public/all/category tabs until unlocked and selected.
        if (item.isPrivate) return false;
        if (_selectedFilter == 'favorites' && !item.isFavorite) return false;
        if (_selectedFilter != 'all' &&
            _selectedFilter != 'favorites' &&
            item.categoryId != _selectedFilter) {
          return false;
        }
      }

      if (query.isNotEmpty) {
        final catName = _categoryForId(item.categoryId).name.toLowerCase();
        return item.title.toLowerCase().contains(query) ||
            item.url.toLowerCase().contains(query) ||
            item.note.toLowerCase().contains(query) ||
            catName.contains(query);
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (_sortOrder) {
        case LinkSortOrder.favoritesFirst:
          if (a.isFavorite != b.isFavorite) {
            return a.isFavorite ? -1 : 1;
          }
          return b.createdAt.compareTo(a.createdAt);
        case LinkSortOrder.newest:
          return b.createdAt.compareTo(a.createdAt);
        case LinkSortOrder.oldest:
          return a.createdAt.compareTo(b.createdAt);
        case LinkSortOrder.alphabetical:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case LinkSortOrder.mostOpened:
          if (a.openCount != b.openCount) {
            return b.openCount.compareTo(a.openCount);
          }
          return b.createdAt.compareTo(a.createdAt);
      }
    });

    return filtered;
  }

  Map<String, int> get _categoryCounts {
    final counts = <String, int>{};
    for (final link in _links) {
      if (!link.isPrivate) {
        counts[link.categoryId] = (counts[link.categoryId] ?? 0) + 1;
      }
    }
    return counts;
  }

  Future<void> _openLink(LinkItem item, {required bool preferChrome}) async {
    final result = await _native.openUrl(item.url, preferChrome: preferChrome);
    if (!mounted) return;
    if (result.opened) {
      final idx = _links.indexWhere((l) => l.id == item.id);
      if (idx != -1) {
        final updated = item.copyWith(openCount: item.openCount + 1);
        setState(() => _links[idx] = updated);
        await _storage.saveLinks(_links);
      }
      if (preferChrome && !result.usedChrome) {
        _showSnack('Chrome not found — opened in default browser');
      }
    } else {
      _showSnack(result.error ?? 'Could not open this link');
    }
  }

  Future<void> _openRawUrlInChrome(String url) async {
    final result = await _native.openUrl(
      url,
      preferChrome: _openInChromeByDefault,
    );
    if (!mounted) return;
    if (!result.opened) {
      _showSnack(result.error ?? 'Could not open link');
    } else if (_openInChromeByDefault && !result.usedChrome) {
      _showSnack('Chrome not found — opened in default browser');
    }
  }

  Future<void> _toggleFavorite(LinkItem item) async {
    final idx = _links.indexWhere((l) => l.id == item.id);
    if (idx == -1) return;
    setState(() {
      _links[idx] = item.copyWith(
        isFavorite: !item.isFavorite,
        updatedAt: DateTime.now(),
      );
    });
    await _storage.saveLinks(_links);
  }

  Future<void> _togglePrivate(LinkItem item) async {
    final ok = await _ensurePrivateAccess(
      reason: 'Verify to change link privacy',
    );
    if (!ok || !mounted) return;
    final idx = _links.indexWhere((l) => l.id == item.id);
    if (idx == -1) return;
    final updated = item.copyWith(
      isPrivate: !item.isPrivate,
      updatedAt: DateTime.now(),
    );
    setState(() {
      _links[idx] = updated;
    });
    await _storage.saveLinks(_links);
    if (updated.hasActiveReminder) {
      await _native.scheduleReminder(
        id: updated.id,
        title: updated.title,
        url: updated.url,
        triggerAt: updated.reminderAt!,
        isPrivate: updated.isPrivate,
      );
    }
    if (mounted) {
      _showSnack(
        updated.isPrivate
            ? 'Moved to Private Vault'
            : 'Moved to ${_categoryForId(updated.categoryId).name}',
      );
    }
  }

  Future<void> _syncReminderForItem(LinkItem item) async {
    if (item.hasActiveReminder) {
      await _native.requestNotificationPermission();
      await _native.scheduleReminder(
        id: item.id,
        title: item.title,
        url: item.url,
        triggerAt: item.reminderAt!,
        isPrivate: item.isPrivate,
      );
    } else {
      await _native.cancelReminder(item.id);
    }
  }

  Future<void> _quickSetReminder(LinkItem item) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.schedule_rounded),
              title: const Text('In 1 hour'),
              onTap: () => Navigator.of(ctx).pop('1h'),
            ),
            ListTile(
              leading: const Icon(Icons.nightlight_round),
              title: const Text('Tonight at 8:00 PM'),
              onTap: () => Navigator.of(ctx).pop('8pm'),
            ),
            ListTile(
              leading: const Icon(Icons.wb_sunny_outlined),
              title: const Text('Tomorrow at 9:00 AM'),
              onTap: () => Navigator.of(ctx).pop('9am'),
            ),
            if (item.hasActiveReminder)
              ListTile(
                leading: Icon(
                  Icons.notifications_off_outlined,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: Text(
                  'Clear reminder',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                onTap: () => Navigator.of(ctx).pop('clear'),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final now = DateTime.now();
    DateTime? target;
    bool clear = false;
    switch (choice) {
      case '1h':
        target = now.add(const Duration(hours: 1));
      case '8pm':
        final t = DateTime(now.year, now.month, now.day, 20, 0);
        target = t.isAfter(now) ? t : t.add(const Duration(days: 1));
      case '9am':
        final tom = now.add(const Duration(days: 1));
        target = DateTime(tom.year, tom.month, tom.day, 9, 0);
      case 'clear':
        clear = true;
    }

    final idx = _links.indexWhere((l) => l.id == item.id);
    if (idx == -1) return;
    final updated = item.copyWith(
      reminderAt: target,
      clearReminder: clear,
      updatedAt: DateTime.now(),
    );
    setState(() => _links[idx] = updated);
    await _storage.saveLinks(_links);
    await _syncReminderForItem(updated);
    if (mounted) {
      _showSnack(clear ? 'Reminder cleared' : 'Reminder scheduled');
    }
  }

  Future<void> _copyLink(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    _showSnack('Link copied to clipboard');
  }

  Future<void> _deleteLink(LinkItem item) async {
    final index = _links.indexWhere((l) => l.id == item.id);
    if (index == -1) return;
    setState(() {
      _links.removeAt(index);
    });
    await _native.cancelReminder(item.id);
    await _storage.saveLinks(_links);
    if (!mounted) return;
    _showSnack(
      'Deleted "${item.title}"',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          setState(() {
            final safeIndex = index.clamp(0, _links.length);
            _links.insert(safeIndex, item);
          });
          await _syncReminderForItem(item);
          await _storage.saveLinks(_links);
        },
      ),
    );
  }

  Future<LinkCategory?> _createCategoryViaDialog() async {
    final created = await showDialog<LinkCategory>(
      context: context,
      builder: (_) => const CategoryEditorDialog(),
    );
    if (created == null) return null;
    setState(() {
      _categories.add(created);
    });
    _categoriesRevision.value++;
    await _storage.saveCategories(_categories);
    return created;
  }

  Future<void> _openAddEditSheet({
    LinkItem? existing,
    String? initialUrl,
    String? initialTitle,
  }) async {
    final defaultCategory = (_selectedFilter != 'all' &&
            _selectedFilter != 'favorites' &&
            _selectedFilter != 'private' &&
            _categories.any((c) => c.id == _selectedFilter))
        ? _selectedFilter
        : 'general';

    final result = await showModalBottomSheet<AddEditLinkResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddEditLinkSheet(
        existing: existing,
        initialUrl: initialUrl,
        initialTitle: initialTitle,
        categories: _categories,
        defaultCategoryId: defaultCategory,
        cleanTrackingUrls: _cleanTrackingUrls,
        autoFetchTitle: _autoFetchTitle,
        onCreateCategory: _createCategoryViaDialog,
      ),
    );

    if (result == null) return;
    final now = DateTime.now();

    if (existing != null) {
      final idx = _links.indexWhere((l) => l.id == existing.id);
      if (idx != -1) {
        final updated = existing.copyWith(
          title: result.title,
          url: result.url,
          note: result.note,
          categoryId: result.categoryId,
          isFavorite: result.isFavorite,
          isPrivate: result.isPrivate,
          reminderAt: result.reminderAt,
          clearReminder: result.reminderAt == null,
          updatedAt: now,
        );
        setState(() => _links[idx] = updated);
        await _syncReminderForItem(updated);
        await _storage.saveLinks(_links);
        if (mounted) _showSnack('Link updated');
      }
      return;
    }

    // Duplicate check
    final existingDupIndex = _links.indexWhere((l) => l.url == result.url);
    if (existingDupIndex != -1 && mounted) {
      final dup = _links[existingDupIndex];
      final dupLocation = dup.isPrivate
          ? 'Private Vault'
          : _categoryForId(dup.categoryId).name;
      final action = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Duplicate Link Found'),
          content: Text(
            'This URL is already saved as "${dup.title}" in $dupLocation.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('cancel'),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('save_new'),
              child: const Text('Save Anyway'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('update'),
              child: const Text('Update Existing'),
            ),
          ],
        ),
      );
      if (action == null || action == 'cancel') return;
      if (action == 'update') {
        final updated = dup.copyWith(
          title: result.title,
          note: result.note,
          categoryId: result.categoryId,
          isFavorite: result.isFavorite,
          isPrivate: result.isPrivate,
          reminderAt: result.reminderAt,
          clearReminder: result.reminderAt == null,
          updatedAt: now,
        );
        setState(() {
          _links[existingDupIndex] = updated;
          if (_detectedClipboardUrl == result.url) {
            _detectedClipboardUrl = null;
          }
        });
        await _syncReminderForItem(updated);
        await _storage.saveLinks(_links);
        if (mounted) _showSnack('Updated existing link');
        return;
      }
    }

    final newItem = LinkItem(
      id: '${now.microsecondsSinceEpoch}',
      title: result.title,
      url: result.url,
      note: result.note,
      categoryId: result.categoryId,
      isFavorite: result.isFavorite,
      isPrivate: result.isPrivate,
      reminderAt: result.reminderAt,
      createdAt: now,
      updatedAt: now,
    );

    setState(() {
      _links.insert(0, newItem);
      if (_detectedClipboardUrl == result.url) {
        _detectedClipboardUrl = null;
      }
    });
    await _syncReminderForItem(newItem);
    await _storage.saveLinks(_links);

    if (mounted) {
      final dest = newItem.isPrivate
          ? 'Private Vault'
          : _categoryForId(result.categoryId).name;
      _showSnack(
        'Saved to $dest',
        action: SnackBarAction(
          label: 'Open',
          onPressed: () =>
              _openLink(newItem, preferChrome: _openInChromeByDefault),
        ),
      );
    }
  }

  Future<void> _openCategoriesSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ValueListenableBuilder<int>(
        valueListenable: _categoriesRevision,
        builder: (context, _, _) {
          return CategoriesSheet(
            categories: _categories,
            linkCounts: _categoryCounts,
            onAddCategory: () async {
              await _createCategoryViaDialog();
            },
            onEditCategory: (category) async {
              final updated = await showDialog<LinkCategory>(
                context: context,
                builder: (_) => CategoryEditorDialog(existing: category),
              );
              if (updated == null) return;
              final idx = _categories.indexWhere((c) => c.id == category.id);
              if (idx == -1) return;
              setState(() {
                _categories[idx] = updated;
              });
              _categoriesRevision.value++;
              await _storage.saveCategories(_categories);
            },
            onDeleteCategory: (category) async {
              final count = _categoryCounts[category.id] ?? 0;
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text('Delete "${category.name}"?'),
                  content: Text(
                    count > 0
                        ? '$count saved ${count == 1 ? 'link' : 'links'} will be moved to General.'
                        : 'This category has no links and will be removed.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (confirmed != true) return;
              setState(() {
                _categories.removeWhere((c) => c.id == category.id);
                _links = _links
                    .map((l) => l.categoryId == category.id
                        ? l.copyWith(categoryId: 'general')
                        : l)
                    .toList();
                if (_selectedFilter == category.id) {
                  _selectedFilter = 'all';
                }
              });
              _categoriesRevision.value++;
              await _storage.saveCategories(_categories);
              await _storage.saveLinks(_links);
            },
          );
        },
      ),
    );
  }

  String _buildBackupJson() {
    return BackupPayload(
      exportedAt: DateTime.now(),
      categories: _categories,
      links: _links,
    ).toPrettyJson();
  }

  Future<String?> _promptPassphrase({
    required String title,
    required String confirmLabel,
    bool requireConfirm = false,
  }) async {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? errorText;

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: passCtrl,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Backup passphrase',
                  hintText: 'Minimum 4 characters',
                ),
              ),
              if (requireConfirm) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirm passphrase',
                  ),
                ),
              ],
              if (errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorText!,
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final pass = passCtrl.text;
                if (pass.length < 4) {
                  setDialogState(
                    () => errorText = 'Passphrase must be at least 4 characters',
                  );
                  return;
                }
                if (requireConfirm && pass != confirmCtrl.text) {
                  setDialogState(() => errorText = 'Passphrases do not match');
                  return;
                }
                Navigator.of(ctx).pop(pass);
              },
              child: Text(confirmLabel),
            ),
          ],
        ),
      ),
    );
    passCtrl.dispose();
    confirmCtrl.dispose();
    return result;
  }

  Future<void> _exportEncryptedBackup() async {
    if (_links.any((l) => l.isPrivate)) {
      final ok = await _ensurePrivateAccess(
        reason: 'Verify identity to export private links',
      );
      if (!ok || !mounted) return;
    }
    final passphrase = await _promptPassphrase(
      title: 'Encrypt Backup (.lvault)',
      confirmLabel: 'Export',
      requireConfirm: true,
    );
    if (passphrase == null || !mounted) return;

    try {
      final encrypted = await _native.encryptBackup(
        _buildBackupJson(),
        passphrase,
      );
      final now = DateTime.now();
      final dateStamp =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final saved = await _native.exportJsonFile(
        fileName: 'linkvault_backup_$dateStamp.lvault.json',
        content: encrypted,
      );
      if (!mounted) return;
      if (saved) _showSnack('Encrypted backup saved');
    } catch (e) {
      if (mounted) _showSnack('Encrypted export failed: $e');
    }
  }

  Future<void> _exportBackupFile() async {
    if (_links.any((l) => l.isPrivate)) {
      final ok = await _ensurePrivateAccess(
        reason: 'Verify identity to export private links',
      );
      if (!ok || !mounted) return;
    }
    try {
      final now = DateTime.now();
      final dateStamp =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final saved = await _native.exportJsonFile(
        fileName: 'linkvault_backup_$dateStamp.json',
        content: _buildBackupJson(),
      );
      if (!mounted) return;
      if (saved) {
        _showSnack('Backup saved successfully');
      }
    } catch (e) {
      if (!mounted) return;
      _showSnack('Export failed: $e');
    }
  }

  Future<void> _copyBackupJson() async {
    if (_links.any((l) => l.isPrivate)) {
      final ok = await _ensurePrivateAccess(
        reason: 'Verify identity to copy backup with private links',
      );
      if (!ok || !mounted) return;
    }
    await Clipboard.setData(ClipboardData(text: _buildBackupJson()));
    if (!mounted) return;
    _showSnack('Backup JSON copied to clipboard');
  }

  Future<void> _importBackupFile() async {
    try {
      final content = await _native.importJsonFile();
      if (content == null || content.trim().isEmpty) return;
      await _applyBackupJson(content);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Import failed: $e');
    }
  }

  Future<void> _pasteBackupJsonDialog() async {
    final controller = TextEditingController();
    final submitted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import JSON Backup'),
        content: TextField(
          controller: controller,
          maxLines: 8,
          minLines: 4,
          decoration: const InputDecoration(
            hintText: 'Paste LinkVault JSON backup here...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final data = await Clipboard.getData(Clipboard.kTextPlain);
              if (data?.text != null) {
                controller.text = data!.text!;
              }
            },
            child: const Text('Paste'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (submitted == null || submitted.trim().isEmpty) return;
    await _applyBackupJson(submitted);
  }

  Future<void> _applyBackupJson(String rawInput) async {
    var rawJson = rawInput;
    if (BackupPayload.isEncryptedEnvelope(rawInput)) {
      final passphrase = await _promptPassphrase(
        title: 'Decrypt Backup',
        confirmLabel: 'Decrypt',
      );
      if (passphrase == null || !mounted) return;
      try {
        rawJson = await _native.decryptBackup(rawInput, passphrase);
      } catch (e) {
        if (mounted) _showSnack('Wrong passphrase or invalid encrypted backup');
        return;
      }
    }

    try {
      final payload = BackupPayload.parse(rawJson);
      int addedCategories = 0;
      final existingCategoryIds = _categories.map((c) => c.id).toSet();
      final mergedCategories = List<LinkCategory>.from(_categories);

      for (final cat in payload.categories) {
        if (!existingCategoryIds.contains(cat.id)) {
          mergedCategories.add(cat);
          existingCategoryIds.add(cat.id);
          addedCategories++;
        }
      }

      int addedLinks = 0;
      final existingUrls = _links.map((l) => l.url).toSet();
      final mergedLinks = List<LinkItem>.from(_links);

      for (final link in payload.links) {
        if (!existingUrls.contains(link.url)) {
          final safeCategory = existingCategoryIds.contains(link.categoryId)
              ? link.categoryId
              : 'general';
          mergedLinks.add(link.copyWith(categoryId: safeCategory));
          existingUrls.add(link.url);
          addedLinks++;
        }
      }

      setState(() {
        _categories = mergedCategories;
        _links = mergedLinks;
      });
      _categoriesRevision.value++;
      await _storage.saveCategories(_categories);
      await _storage.saveLinks(_links);

      if (!mounted) return;
      _showSnack(
        addedLinks == 0 && addedCategories == 0
            ? 'Backup imported — all links already exist'
            : 'Imported $addedLinks links and $addedCategories categories',
      );
    } catch (_) {
      if (!mounted) return;
      _showSnack('Invalid JSON backup file');
    }
  }

  Future<void> _confirmClearAllLinks() async {
    if (_links.any((l) => l.isPrivate)) {
      final ok = await _ensurePrivateAccess(
        reason: 'Verify identity before clearing links',
      );
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all links?'),
        content: Text(
          'This will remove all ${_links.length} saved links. Consider exporting an encrypted backup first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    for (final link in _links) {
      if (link.hasActiveReminder) {
        await _native.cancelReminder(link.id);
      }
    }
    setState(() {
      _links.clear();
      _selectedFilter = 'all';
    });
    await _storage.saveLinks(_links);
    if (mounted) _showSnack('All links cleared');
  }

  Future<void> _handleAppLockToggle(bool enable) async {
    if (enable) {
      final canAuth = await _native.canAuthenticate();
      if (!canAuth) {
        if (mounted) {
          _showSnack('Set a fingerprint or screen lock in Android Settings first');
        }
        return;
      }
    }
    _isAuthenticating = true;
    final res = await _native.authenticate(
      title: enable ? 'Enable App Lock' : 'Disable App Lock',
      subtitle: 'Verify your identity',
    );
    _isAuthenticating = false;
    if (!mounted || !res.success) return;

    setState(() {
      _appLockEnabled = enable;
      if (enable && !_privacyScreenEnabled) {
        _privacyScreenEnabled = true;
      }
    });
    await _storage.saveAppLockEnabled(enable);
    if (enable) {
      await _storage.savePrivacyScreenEnabled(true);
      await _native.setPrivacyScreen(true);
    }
    if (mounted) {
      _showSnack(enable ? 'App Lock enabled' : 'App Lock disabled');
    }
  }

  Future<void> _selectFilter(String filterId) async {
    if (filterId == 'private') {
      final ok = await _ensurePrivateAccess(
        reason: 'Verify to open Private Vault',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _selectedFilter = filterId);
  }

  void _openSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SettingsSheet(
        themeMode: widget.themeMode,
        clipboardAutoDetect: _clipboardAutoDetect,
        openInChromeByDefault: _openInChromeByDefault,
        cleanTrackingUrls: _cleanTrackingUrls,
        autoFetchTitle: _autoFetchTitle,
        appLockEnabled: _appLockEnabled,
        privacyScreenEnabled: _privacyScreenEnabled,
        autoLockTimeout: _autoLockTimeout,
        totalLinks: _links.length,
        privateLinks: _links.where((l) => l.isPrivate).length,
        totalCategories: _categories.length,
        onThemeModeChanged: (mode) {
          widget.onThemeModeChanged(mode);
          Navigator.of(context).pop();
        },
        onClipboardAutoDetectChanged: (enabled) async {
          setState(() => _clipboardAutoDetect = enabled);
          await _storage.saveClipboardAutoDetect(enabled);
          if (enabled) {
            _checkClipboardForLink();
          } else {
            setState(() => _detectedClipboardUrl = null);
          }
          if (mounted) Navigator.of(context).pop();
        },
        onOpenInChromeChanged: (enabled) async {
          setState(() => _openInChromeByDefault = enabled);
          await _storage.saveOpenInChromeByDefault(enabled);
          if (mounted) Navigator.of(context).pop();
        },
        onCleanTrackingChanged: (enabled) async {
          setState(() => _cleanTrackingUrls = enabled);
          await _storage.saveCleanTrackingUrls(enabled);
          if (mounted) Navigator.of(context).pop();
        },
        onAutoFetchTitleChanged: (enabled) async {
          setState(() => _autoFetchTitle = enabled);
          await _storage.saveAutoFetchTitle(enabled);
          if (mounted) Navigator.of(context).pop();
        },
        onAppLockChanged: (enabled) async {
          Navigator.of(context).pop();
          await _handleAppLockToggle(enabled);
        },
        onPrivacyScreenChanged: (enabled) async {
          setState(() => _privacyScreenEnabled = enabled);
          await _storage.savePrivacyScreenEnabled(enabled);
          await _native.setPrivacyScreen(enabled);
          if (mounted) Navigator.of(context).pop();
        },
        onAutoLockTimeoutChanged: (timeout) async {
          setState(() => _autoLockTimeout = timeout);
          await _storage.saveAutoLockTimeout(timeout);
          if (mounted) Navigator.of(context).pop();
        },
        onExportEncryptedBackup: _exportEncryptedBackup,
        onExportJsonFile: _exportBackupFile,
        onCopyBackupJson: _copyBackupJson,
        onImportJsonFile: _importBackupFile,
        onPasteBackupJson: _pasteBackupJsonDialog,
        onManageCategories: _openCategoriesSheet,
        onClearAllLinks: _confirmClearAllLinks,
      ),
    );
  }

  void _cycleThemeModeQuick() {
    final isDarkNow = Theme.of(context).brightness == Brightness.dark;
    widget.onThemeModeChanged(isDarkNow ? ThemeMode.light : ThemeMode.dark);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_isLocked) {
      return LockScreen(
        onUnlockPressed: _unlockApp,
        errorMessage: _lockError,
      );
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final filtered = _filteredLinks;
    final counts = _categoryCounts;
    final publicCount = _links.where((l) => !l.isPrivate).length;
    final favoriteCount =
        _links.where((l) => !l.isPrivate && l.isFavorite).length;
    final privateCount = _links.where((l) => l.isPrivate).length;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4F46E5), Color(0xFF0D9488)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF4F46E5).withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.link_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'LinkVault',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              if (_appLockEnabled || _privacyScreenEnabled) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.verified_user_rounded,
                                  size: 17,
                                  color: theme.colorScheme.secondary,
                                ),
                              ],
                            ],
                          ),
                          Text(
                            '$publicCount ${publicCount == 1 ? 'link' : 'links'} · $favoriteCount pinned',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Paste copied link',
                      onPressed: _quickSaveFromClipboard,
                      icon: const Icon(Icons.content_paste_go_rounded),
                    ),
                    IconButton(
                      tooltip: isDark ? 'Light mode' : 'Dark mode',
                      onPressed: _cycleThemeModeQuick,
                      icon: Icon(
                        isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Settings & Security',
                      onPressed: _openSettingsSheet,
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  ],
                ),
              ),
            ),

            // Search & Sort row
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search links, notes, or folders...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 20),
                                  onPressed: () {
                                    _searchController.clear();
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF18223A) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF2B3957)
                              : const Color(0xFFDDE3EE),
                        ),
                      ),
                      child: PopupMenuButton<LinkSortOrder>(
                        tooltip: 'Sort links',
                        icon: const Icon(Icons.sort_rounded),
                        initialValue: _sortOrder,
                        onSelected: (order) async {
                          setState(() => _sortOrder = order);
                          await _storage.saveSortOrder(order);
                        },
                        itemBuilder: (_) => LinkSortOrder.values
                            .map(
                              (o) => PopupMenuItem(
                                value: o,
                                child: Row(
                                  children: [
                                    Icon(
                                      o == _sortOrder
                                          ? Icons.check_rounded
                                          : Icons.circle_outlined,
                                      size: 16,
                                      color: o == _sortOrder
                                          ? theme.colorScheme.primary
                                          : Colors.transparent,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(o.label),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Copied clipboard link banner
            if (_detectedClipboardUrl != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: _ClipboardBanner(
                    url: _detectedClipboardUrl!,
                    onSave: () {
                      final url = _detectedClipboardUrl!;
                      _openAddEditSheet(
                        initialUrl: url,
                        initialTitle: UrlHelper.suggestTitleFromUrl(url),
                      );
                    },
                    onOpen: () => _openRawUrlInChrome(_detectedClipboardUrl!),
                    onDismiss: _dismissDetectedClipboard,
                  ),
                ),
              ),

            // Filter Chips
            SliverToBoxAdapter(
              child: SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _FilterChipItem(
                      label: 'All ($publicCount)',
                      icon: Icons.bookmarks_rounded,
                      selected: _selectedFilter == 'all',
                      color: theme.colorScheme.primary,
                      onTap: () => _selectFilter('all'),
                    ),
                    const SizedBox(width: 8),
                    _FilterChipItem(
                      label: 'Favorites ($favoriteCount)',
                      icon: Icons.star_rounded,
                      selected: _selectedFilter == 'favorites',
                      color: const Color(0xFFF59E0B),
                      onTap: () => _selectFilter('favorites'),
                    ),
                    const SizedBox(width: 8),
                    _FilterChipItem(
                      label: privateCount > 0 ? 'Private ($privateCount)' : 'Private',
                      icon: _privateVaultUnlocked
                          ? Icons.lock_open_rounded
                          : Icons.lock_rounded,
                      selected: _selectedFilter == 'private',
                      color: const Color(0xFF0F766E),
                      onTap: () => _selectFilter('private'),
                    ),
                    const SizedBox(width: 8),
                    ..._categories.map((cat) {
                      final count = counts[cat.id] ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _FilterChipItem(
                          label: count > 0 ? '${cat.name} ($count)' : cat.name,
                          icon: cat.icon,
                          selected: _selectedFilter == cat.id,
                          color: cat.color,
                          onTap: () => _selectFilter(cat.id),
                        ),
                      );
                    }),
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Folders'),
                      onPressed: _openCategoriesSheet,
                    ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 12)),

            // Main list or empty state
            if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyState(
                  hasAnyLinks: _selectedFilter == 'private'
                      ? privateCount > 0
                      : publicCount > 0,
                  isSearching: _searchQuery.trim().isNotEmpty,
                  filterName: _selectedFilter == 'favorites'
                      ? 'Favorites'
                      : _selectedFilter == 'private'
                          ? 'Private Vault'
                          : _selectedFilter == 'all'
                              ? 'LinkVault'
                              : _categoryForId(_selectedFilter).name,
                  onAddLink: () => _openAddEditSheet(),
                  onPasteClipboard: _quickSaveFromClipboard,
                  onResetFilters: () {
                    _searchController.clear();
                    setState(() => _selectedFilter = 'all');
                  },
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                sliver: SliverList.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    final category = _categoryForId(item.categoryId);
                    return Dismissible(
                      key: ValueKey(item.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.only(right: 20),
                        alignment: Alignment.centerRight,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                      onDismissed: (_) => _deleteLink(item),
                      child: LinkCard(
                        item: item,
                        category: category,
                        openInChromeDefault: _openInChromeByDefault,
                        onOpenPrimary: () => _openLink(
                          item,
                          preferChrome: _openInChromeByDefault,
                        ),
                        onOpenChrome: () => _openLink(item, preferChrome: true),
                        onOpenDefaultBrowser: () =>
                            _openLink(item, preferChrome: false),
                        onToggleFavorite: () => _toggleFavorite(item),
                        onTogglePrivate: () => _togglePrivate(item),
                        onSetReminder: () => _quickSetReminder(item),
                        onCopyUrl: () => _copyLink(item.url),
                        onShare: () => _native.shareText(
                          '${item.title}\n${item.url}',
                          subject: item.title,
                        ),
                        onEdit: () => _openAddEditSheet(existing: item),
                        onDelete: () => _deleteLink(item),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddEditSheet(),
        icon: const Icon(Icons.add_link_rounded),
        label: const Text(
          'Add Link',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? Colors.white : color,
      ),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: color,
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : null,
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _ClipboardBanner extends StatelessWidget {
  final String url;
  final VoidCallback onSave;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  const _ClipboardBanner({
    required this.url,
    required this.onSave,
    required this.onOpen,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2949) : const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.content_paste_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Copied link detected',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: onDismiss,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            UrlHelper.compactDisplayUrl(url),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton.icon(
                onPressed: onSave,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: const Icon(Icons.bookmark_add_rounded, size: 17),
                label: const Text('Save Link'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onOpen,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Chrome'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool hasAnyLinks;
  final bool isSearching;
  final String filterName;
  final VoidCallback onAddLink;
  final VoidCallback onPasteClipboard;
  final VoidCallback onResetFilters;

  const _EmptyState({
    required this.hasAnyLinks,
    required this.isSearching,
    required this.filterName,
    required this.onAddLink,
    required this.onPasteClipboard,
    required this.onResetFilters,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isSearching
                  ? Icons.search_off_rounded
                  : Icons.bookmarks_outlined,
              size: 36,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            hasAnyLinks
                ? 'No matching links'
                : 'Save your first important link',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasAnyLinks
                ? 'Nothing found in $filterName. Try clearing your search or switching folders.'
                : 'Organize websites, study notes, and handy links in one place and open them directly in Chrome anytime.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),
          if (hasAnyLinks)
            FilledButton.tonalIcon(
              onPressed: onResetFilters,
              icon: const Icon(Icons.filter_alt_off_rounded),
              label: const Text('Show all links'),
            )
          else
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: onAddLink,
                  icon: const Icon(Icons.add_link_rounded),
                  label: const Text('Add Link'),
                ),
                OutlinedButton.icon(
                  onPressed: onPasteClipboard,
                  icon: const Icon(Icons.content_paste_rounded),
                  label: const Text('Paste Copied'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
