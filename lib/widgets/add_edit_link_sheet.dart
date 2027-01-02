import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';
import '../services/link_intelligence.dart';
import '../services/metadata_service.dart';
import '../theme/app_theme.dart';

class AddEditLinkResult {
  final String title;
  final String url;
  final String note;
  final String categoryId;
  final bool isFavorite;
  final bool isPrivate;
  final DateTime? reminderAt;
  final bool reminderAutoOpen;
  final String reminderRepeat;
  final String openMode;
  final String? thumbnailUrl;
  final bool? showThumbnail;

  const AddEditLinkResult({
    required this.title,
    required this.url,
    required this.note,
    required this.categoryId,
    required this.isFavorite,
    required this.isPrivate,
    this.reminderAt,
    this.reminderAutoOpen = false,
    this.reminderRepeat = 'none',
    this.openMode = 'smart',
    this.thumbnailUrl,
    this.showThumbnail,
  });
}

class AddEditLinkSheet extends StatefulWidget {
  final LinkItem? existing;
  final String? initialUrl;
  final String? initialTitle;
  final List<LinkCategory> categories;
  final String? defaultCategoryId;
  final bool cleanTrackingUrls;
  final bool autoFetchTitle;
  final Future<LinkCategory?> Function()? onCreateCategory;

  const AddEditLinkSheet({
    super.key,
    this.existing,
    this.initialUrl,
    this.initialTitle,
    required this.categories,
    this.defaultCategoryId,
    this.cleanTrackingUrls = true,
    this.autoFetchTitle = true,
    this.onCreateCategory,
  });

  @override
  State<AddEditLinkSheet> createState() => _AddEditLinkSheetState();
}

class _AddEditLinkSheetState extends State<AddEditLinkSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _urlController;
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late final TextEditingController _thumbController;
  late List<LinkCategory> _categories;
  late String _selectedCategoryId;
  late bool _isFavorite;
  late bool _isPrivate;
  late bool _reminderAutoOpen;
  late String _reminderRepeat;
  late String _openMode;
  bool? _showThumbnail; // null = follow global
  DateTime? _reminderAt;
  String? _selectedReminderPreset; // '1h', '8pm', '9am', 'custom'

  bool _isFetchingTitle = false;
  bool _userEditedTitle = false;
  bool _userEditedThumb = false;
  bool _userPickedCategory = false;
  bool _autoCleanedTracking = false;
  String? _suggestedCategoryId;
  String? _lastFetchedUrl;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _categories = List<LinkCategory>.from(widget.categories);
    final existing = widget.existing;
    final rawInitialUrl = existing?.url ?? widget.initialUrl ?? '';
    final hadTracking =
        rawInitialUrl.isNotEmpty && UrlHelper.hasTrackingParams(rawInitialUrl);
    final cleanedInitial = widget.cleanTrackingUrls && hadTracking
        ? UrlHelper.cleanTrackingParams(rawInitialUrl)
        : rawInitialUrl;
    _autoCleanedTracking =
        widget.cleanTrackingUrls && hadTracking && cleanedInitial != rawInitialUrl;

    _urlController = TextEditingController(text: cleanedInitial);
    _titleController = TextEditingController(
      text: existing?.title ?? widget.initialTitle ?? '',
    );
    _noteController = TextEditingController(text: existing?.note ?? '');
    _thumbController = TextEditingController(
      text: existing?.thumbnailUrl ??
          (cleanedInitial.isNotEmpty
              ? (UrlHelper.instantThumbnailUrl(cleanedInitial) ?? '')
              : ''),
    );

    final initialCategory =
        existing?.categoryId ?? widget.defaultCategoryId ?? 'general';
    _selectedCategoryId = _categories.any((c) => c.id == initialCategory)
        ? initialCategory
        : _categories.first.id;
    _isFavorite = existing?.isFavorite ?? false;
    _isPrivate = existing?.isPrivate ?? false;
    _reminderAutoOpen = existing?.reminderAutoOpen ?? false;
    _reminderRepeat = existing?.reminderRepeat ?? 'none';
    _openMode = existing?.openMode ?? 'smart';
    _showThumbnail = existing?.showThumbnail;
    _reminderAt = existing?.reminderAt;
    if (_reminderAt != null) {
      _selectedReminderPreset = 'custom';
    }

    if (existing != null) {
      _userEditedTitle = true;
      _userEditedThumb = (existing.thumbnailUrl ?? '').isNotEmpty;
      _userPickedCategory = true;
    } else if (_urlController.text.trim().isNotEmpty) {
      final normalized = UrlHelper.normalizeUrl(_urlController.text);
      if (normalized != null) {
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = UrlHelper.suggestTitleFromUrl(normalized);
        }
        _refreshCategorySuggestion(normalized);
        if (widget.autoFetchTitle && (widget.initialTitle ?? '').trim().isEmpty) {
          _fetchTitleForUrl(normalized);
        }
      }
    }

    _urlController.addListener(_onUrlChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _urlController.removeListener(_onUrlChanged);
    _urlController.dispose();
    _titleController.dispose();
    _noteController.dispose();
    _thumbController.dispose();
    super.dispose();
  }

  void _refreshCategorySuggestion(String url) {
    if (widget.existing != null || _userPickedCategory) return;
    final suggestion = LinkIntelligence.suggestCategoryId(
      url,
      title: _titleController.text,
      categories: _categories,
    );
    if (suggestion != null && suggestion != _selectedCategoryId) {
      setState(() => _suggestedCategoryId = suggestion);
    } else if (_suggestedCategoryId != null && suggestion == _selectedCategoryId) {
      setState(() => _suggestedCategoryId = null);
    }
  }

  void _onUrlChanged() {
    if (widget.existing != null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      final url = UrlHelper.extractFirstUrl(_urlController.text) ??
          UrlHelper.normalizeUrl(_urlController.text);
      if (url != null) {
        _refreshCategorySuggestion(url);
        if (!_userEditedThumb) {
          final instant = UrlHelper.instantThumbnailUrl(url);
          if (instant != null && _thumbController.text != instant) {
            setState(() => _thumbController.text = instant);
          }
        }
        if (widget.autoFetchTitle && url != _lastFetchedUrl && !_userEditedTitle) {
          _fetchTitleForUrl(url);
        }
      } else if (_suggestedCategoryId != null) {
        setState(() => _suggestedCategoryId = null);
      }
    });
  }

  Future<void> _fetchTitleForUrl(String url, {bool force = false}) async {
    if (_isFetchingTitle) return;
    if (!force && url == _lastFetchedUrl) return;
    _lastFetchedUrl = url;
    setState(() => _isFetchingTitle = true);
    final meta = await MetadataService.instance.fetchMetadata(url);
    if (!mounted) return;
    setState(() {
      _isFetchingTitle = false;
      if (meta.title != null &&
          meta.title!.isNotEmpty &&
          (force || !_userEditedTitle)) {
        _titleController.text = meta.title!;
      }
      if (meta.thumbnailUrl != null &&
          meta.thumbnailUrl!.isNotEmpty &&
          (force || !_userEditedThumb)) {
        _thumbController.text = meta.thumbnailUrl!;
      }
    });
    _refreshCategorySuggestion(url);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (raw.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your clipboard is empty right now')),
      );
      return;
    }
    var extracted = UrlHelper.extractFirstUrl(raw) ?? raw;
    final hadTracking = UrlHelper.hasTrackingParams(extracted);
    if (widget.cleanTrackingUrls && hadTracking) {
      extracted = UrlHelper.cleanTrackingParams(extracted);
    }
    setState(() {
      _urlController.text = extracted;
      _autoCleanedTracking = widget.cleanTrackingUrls && hadTracking;
      final normalized = UrlHelper.normalizeUrl(extracted);
      if (normalized != null && !_userEditedTitle) {
        _titleController.text = UrlHelper.suggestTitleFromUrl(normalized);
      }
    });
    final normalized = UrlHelper.normalizeUrl(extracted);
    if (normalized != null) {
      _refreshCategorySuggestion(normalized);
      if (widget.autoFetchTitle) {
        _fetchTitleForUrl(normalized, force: !_userEditedTitle);
      }
    }
  }

  Future<void> _refreshTitle() async {
    final normalized = UrlHelper.normalizeUrl(_urlController.text);
    if (normalized == null) return;
    await _fetchTitleForUrl(normalized, force: true);
    if (mounted && _titleController.text.trim().isEmpty) {
      setState(() {
        _titleController.text = UrlHelper.suggestTitleFromUrl(normalized);
      });
    }
  }

  void _cleanUrlNow() {
    final cleaned = UrlHelper.cleanTrackingParams(_urlController.text);
    HapticFeedback.selectionClick();
    setState(() {
      _urlController.text = cleaned;
      _autoCleanedTracking = true;
    });
  }

  Future<void> _pickCustomReminder() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _reminderAt ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _reminderAt ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (time == null || !mounted) return;
    final chosen = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (chosen.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick a time in the future')),
      );
      return;
    }
    setState(() {
      _reminderAt = chosen;
      _selectedReminderPreset = 'custom';
    });
  }

  DateTime _tonightAt8() {
    final now = DateTime.now();
    final tonight = DateTime(now.year, now.month, now.day, 20, 0);
    return tonight.isAfter(now) ? tonight : tonight.add(const Duration(days: 1));
  }

  DateTime _tomorrowAt9() {
    final now = DateTime.now().add(const Duration(days: 1));
    return DateTime(now.year, now.month, now.day, 9, 0);
  }

  void _togglePreset(String key, DateTime target) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedReminderPreset == key) {
        _selectedReminderPreset = null;
        _reminderAt = null;
      } else {
        _selectedReminderPreset = key;
        _reminderAt = target;
      }
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    var extracted = UrlHelper.extractFirstUrl(_urlController.text) ??
        UrlHelper.normalizeUrl(_urlController.text);
    if (extracted == null) return;
    if (widget.cleanTrackingUrls) {
      extracted = UrlHelper.cleanTrackingParams(extracted);
    }

    final title = _titleController.text.trim().isEmpty
        ? UrlHelper.suggestTitleFromUrl(extracted)
        : _titleController.text.trim();

    final thumbText = _thumbController.text.trim();
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      AddEditLinkResult(
        title: title,
        url: extracted,
        note: _noteController.text.trim(),
        categoryId: _selectedCategoryId,
        isFavorite: _isFavorite,
        isPrivate: _isPrivate,
        reminderAt: _reminderAt,
        reminderAutoOpen: _reminderAutoOpen,
        reminderRepeat: _reminderRepeat,
        openMode: _openMode,
        thumbnailUrl: thumbText.isNotEmpty ? thumbText : null,
        showThumbnail: _showThumbnail,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existing != null;
    final hasTracking = UrlHelper.hasTrackingParams(_urlController.text);
    final pinColor = AppTheme.pinColor(context);

    final suggestedCat = _suggestedCategoryId == null
        ? null
        : _categories.where((c) => c.id == _suggestedCategoryId).firstOrNull;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outline,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      isEditing ? 'Edit link' : 'Save a link',
                      style: theme.textTheme.titleLarge,
                    ),
                    const Spacer(),
                    // Single clean pin toggle (no duplicate privacy control in header)
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      tooltip: _isFavorite ? 'Unpin link' : 'Pin to top',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => _isFavorite = !_isFavorite);
                      },
                      icon: Icon(
                        _isFavorite
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: _isFavorite
                            ? pinColor
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  autofocus: !isEditing && _urlController.text.isEmpty,
                  decoration: InputDecoration(
                    labelText: 'Link address',
                    hintText: 'https://example.com',
                    prefixIcon: const Icon(Icons.link_rounded, size: 20),
                    suffixIcon: TextButton(
                      onPressed: _pasteFromClipboard,
                      child: const Text('Paste'),
                    ),
                  ),
                  validator: (value) {
                    final raw = value?.trim() ?? '';
                    if (raw.isEmpty) {
                      return 'Paste or type a website address';
                    }
                    final valid = UrlHelper.extractFirstUrl(raw) ??
                        UrlHelper.normalizeUrl(raw);
                    if (valid == null) {
                      return 'Try a full link like docs.flutter.dev';
                    }
                    return null;
                  },
                ),
                if (hasTracking) ...[
                  const SizedBox(height: 8),
                  ActionChip(
                    avatar: const Icon(Icons.cleaning_services_rounded, size: 15),
                    label: const Text('Clean tracking tags'),
                    onPressed: _cleanUrlNow,
                  ),
                ] else if (_autoCleanedTracking) ...[
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 14,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Cleaned extra tracking tags from this link',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _userEditedTitle = true,
                  decoration: InputDecoration(
                    labelText: 'Title',
                    hintText: _isFetchingTitle
                        ? 'Getting page title…'
                        : 'What should we call this?',
                    prefixIcon: const Icon(Icons.title_rounded, size: 20),
                    suffixIcon: _isFetchingTitle
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : IconButton(
                            tooltip: 'Get title from page',
                            onPressed: _refreshTitle,
                            icon: const Icon(Icons.refresh_rounded, size: 20),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _noteController,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    hintText: 'Why you saved this, or a quick reminder…',
                    prefixIcon: Icon(Icons.notes_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text('Folder', style: theme.textTheme.labelLarge),
                    const Spacer(),
                    if (suggestedCat != null)
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedCategoryId = suggestedCat.id;
                            _userPickedCategory = true;
                            _suggestedCategoryId = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.softAccentSurface(context),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: suggestedCat.color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Suggested: ${suggestedCat.name}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ..._categories.map((cat) {
                      final selected = cat.id == _selectedCategoryId;
                      return ChoiceChip(
                        avatar: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: selected ? theme.colorScheme.surface : cat.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        label: Text(cat.name),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: theme.colorScheme.onSurface,
                        labelStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: selected
                              ? theme.colorScheme.surface
                              : theme.colorScheme.onSurface,
                        ),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedCategoryId = cat.id;
                            _userPickedCategory = true;
                            if (_suggestedCategoryId == cat.id) {
                              _suggestedCategoryId = null;
                            }
                          });
                        },
                      );
                    }),
                    if (widget.onCreateCategory != null)
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('New'),
                        onPressed: () async {
                          final created = await widget.onCreateCategory!();
                          if (created != null && mounted) {
                            setState(() {
                              _categories.add(created);
                              _selectedCategoryId = created.id;
                              _userPickedCategory = true;
                              _suggestedCategoryId = null;
                            });
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Text('Remind me later', style: theme.textTheme.labelLarge),
                    const Spacer(),
                    if (_reminderAt != null)
                      TextButton(
                        onPressed: () => setState(() {
                          _reminderAt = null;
                          _selectedReminderPreset = null;
                        }),
                        child: const Text('Clear'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ReminderChip(
                      label: 'In 1 hour',
                      selected: _selectedReminderPreset == '1h',
                      onTap: () => _togglePreset(
                        '1h',
                        DateTime.now().add(const Duration(hours: 1)),
                      ),
                    ),
                    _ReminderChip(
                      label: 'Tonight, 8 PM',
                      selected: _selectedReminderPreset == '8pm',
                      onTap: () => _togglePreset('8pm', _tonightAt8()),
                    ),
                    _ReminderChip(
                      label: 'Tomorrow, 9 AM',
                      selected: _selectedReminderPreset == '9am',
                      onTap: () => _togglePreset('9am', _tomorrowAt9()),
                    ),
                    _ReminderChip(
                      label: _selectedReminderPreset == 'custom' &&
                              _reminderAt != null
                          ? LinkIntelligence.friendlyReminderLabel(_reminderAt!)
                          : 'Pick time',
                      selected: _selectedReminderPreset == 'custom',
                      icon: Icons.schedule_rounded,
                      onTap: _pickCustomReminder,
                    ),
                  ],
                ),
                if (_reminderAt != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'We’ll nudge you ${LinkIntelligence.friendlyReminderLabel(_reminderAt!)}.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _reminderAutoOpen,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() => _reminderAutoOpen = v);
                    },
                    secondary: Icon(
                      Icons.play_circle_outline_rounded,
                      color: _reminderAutoOpen
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    title: const Text(
                      'Auto-open & play on reminder',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                    subtitle: Text(
                      'Opens app if installed, else Chrome/browser',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final opt in const [
                        ('none', 'Once'),
                        ('daily', 'Daily'),
                        ('weekdays', 'Weekdays'),
                        ('weekly', 'Weekly'),
                      ])
                        ChoiceChip(
                          label: Text(opt.$2),
                          selected: _reminderRepeat == opt.$1,
                          showCheckmark: false,
                          selectedColor: theme.colorScheme.onSurface,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _reminderRepeat == opt.$1
                                ? theme.colorScheme.surface
                                : theme.colorScheme.onSurface,
                          ),
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            setState(() => _reminderRepeat = opt.$1);
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Text('Open with', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final opt in [
                      (
                        'smart',
                        UrlHelper.detectPlatformName(_urlController.text) != null
                            ? '${UrlHelper.detectPlatformName(_urlController.text)} if installed'
                            : 'Smart (app if installed)'
                      ),
                      ('browser', 'Browser / Chrome'),
                      ('app', 'Prefer app'),
                    ])
                      ChoiceChip(
                        label: Text(opt.$2),
                        selected: _openMode == opt.$1,
                        showCheckmark: false,
                        selectedColor: theme.colorScheme.onSurface,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _openMode == opt.$1
                              ? theme.colorScheme.surface
                              : theme.colorScheme.onSurface,
                        ),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _openMode = opt.$1);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text('Thumbnail preview', style: theme.textTheme.labelLarge),
                    const Spacer(),
                    DropdownButton<String>(
                      value: _showThumbnail == null
                          ? 'auto'
                          : (_showThumbnail! ? 'show' : 'hide'),
                      underline: const SizedBox.shrink(),
                      isDense: true,
                      onChanged: (v) {
                        setState(() {
                          _showThumbnail =
                              v == 'auto' ? null : (v == 'show');
                        });
                      },
                      items: const [
                        DropdownMenuItem(value: 'auto', child: Text('Follow global')),
                        DropdownMenuItem(value: 'show', child: Text('Always show')),
                        DropdownMenuItem(value: 'hide', child: Text('Hide')),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (_thumbController.text.trim().isNotEmpty &&
                    _showThumbnail != false) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: 16 / 8,
                      child: Image.network(
                        _thumbController.text.trim(),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: theme.colorScheme.surfaceContainer,
                          alignment: Alignment.center,
                          child: Text(
                            'Preview unavailable',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                TextFormField(
                  controller: _thumbController,
                  keyboardType: TextInputType.url,
                  onChanged: (_) {
                    _userEditedThumb = true;
                    setState(() {});
                  },
                  decoration: InputDecoration(
                    labelText: 'Thumbnail URL (optional)',
                    hintText: 'Auto-filled for YouTube, Spotify & web previews',
                    prefixIcon: const Icon(Icons.image_outlined, size: 20),
                    suffixIcon: _thumbController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear thumbnail',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _userEditedThumb = true;
                              setState(() => _thumbController.clear());
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 14),
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isPrivate,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _isPrivate = v);
                  },
                  secondary: Icon(
                    _isPrivate ? Icons.lock_rounded : Icons.lock_open_rounded,
                    color: _isPrivate
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  title: const Text(
                    'Keep private',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  subtitle: Text(
                    'Hidden behind your fingerprint or screen lock',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.onSurface,
                      foregroundColor: theme.colorScheme.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      isEditing ? 'Save changes' : 'Save link',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReminderChip extends StatelessWidget {
  final String label;
  final bool selected;
  final IconData? icon;
  final VoidCallback onTap;

  const _ReminderChip({
    required this.label,
    required this.selected,
    this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChoiceChip(
      avatar: icon != null
          ? Icon(
              icon,
              size: 15,
              color: selected
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.onSurfaceVariant,
            )
          : null,
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: theme.colorScheme.primary,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onSurface,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
