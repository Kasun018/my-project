import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';
import '../services/metadata_service.dart';

class AddEditLinkResult {
  final String title;
  final String url;
  final String note;
  final String categoryId;
  final bool isFavorite;
  final bool isPrivate;
  final DateTime? reminderAt;

  const AddEditLinkResult({
    required this.title,
    required this.url,
    required this.note,
    required this.categoryId,
    required this.isFavorite,
    required this.isPrivate,
    this.reminderAt,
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
  late List<LinkCategory> _categories;
  late String _selectedCategoryId;
  late bool _isFavorite;
  late bool _isPrivate;
  DateTime? _reminderAt;

  bool _isFetchingTitle = false;
  bool _userEditedTitle = false;
  String? _lastFetchedUrl;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _categories = List<LinkCategory>.from(widget.categories);
    final existing = widget.existing;
    final rawInitialUrl = existing?.url ?? widget.initialUrl ?? '';
    final cleanedInitial = widget.cleanTrackingUrls && rawInitialUrl.isNotEmpty
        ? UrlHelper.cleanTrackingParams(rawInitialUrl)
        : rawInitialUrl;

    _urlController = TextEditingController(text: cleanedInitial);
    _titleController = TextEditingController(
      text: existing?.title ?? widget.initialTitle ?? '',
    );
    _noteController = TextEditingController(text: existing?.note ?? '');

    final initialCategory =
        existing?.categoryId ?? widget.defaultCategoryId ?? 'general';
    _selectedCategoryId = _categories.any((c) => c.id == initialCategory)
        ? initialCategory
        : _categories.first.id;
    _isFavorite = existing?.isFavorite ?? false;
    _isPrivate = existing?.isPrivate ?? false;
    _reminderAt = existing?.reminderAt;

    if (existing != null) {
      _userEditedTitle = true;
    } else if (_urlController.text.trim().isNotEmpty) {
      final normalized = UrlHelper.normalizeUrl(_urlController.text);
      if (normalized != null) {
        if (_titleController.text.trim().isEmpty) {
          _titleController.text = UrlHelper.suggestTitleFromUrl(normalized);
        }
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
    super.dispose();
  }

  void _onUrlChanged() {
    if (widget.existing != null || !widget.autoFetchTitle) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      final url = UrlHelper.extractFirstUrl(_urlController.text) ??
          UrlHelper.normalizeUrl(_urlController.text);
      if (url != null && url != _lastFetchedUrl && !_userEditedTitle) {
        _fetchTitleForUrl(url);
      }
    });
  }

  Future<void> _fetchTitleForUrl(String url, {bool force = false}) async {
    if (_isFetchingTitle) return;
    if (!force && url == _lastFetchedUrl) return;
    _lastFetchedUrl = url;
    setState(() => _isFetchingTitle = true);
    final fetched = await MetadataService.instance.fetchPageTitle(url);
    if (!mounted) return;
    setState(() {
      _isFetchingTitle = false;
      if (fetched != null && fetched.isNotEmpty && (force || !_userEditedTitle)) {
        _titleController.text = fetched;
      }
    });
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (raw.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty')),
      );
      return;
    }
    var extracted = UrlHelper.extractFirstUrl(raw) ?? raw;
    if (widget.cleanTrackingUrls) {
      extracted = UrlHelper.cleanTrackingParams(extracted);
    }
    setState(() {
      _urlController.text = extracted;
      final normalized = UrlHelper.normalizeUrl(extracted);
      if (normalized != null && !_userEditedTitle) {
        _titleController.text = UrlHelper.suggestTitleFromUrl(normalized);
      }
    });
    final normalized = UrlHelper.normalizeUrl(extracted);
    if (normalized != null && widget.autoFetchTitle) {
      _fetchTitleForUrl(normalized, force: !_userEditedTitle);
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
    setState(() {
      _urlController.text = cleaned;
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
        const SnackBar(content: Text('Please pick a future time')),
      );
      return;
    }
    setState(() => _reminderAt = chosen);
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

  String _formatReminderShort(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.month}/${dt.day} $hour12:$minute $amPm';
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

    Navigator.of(context).pop(
      AddEditLinkResult(
        title: title,
        url: extracted,
        note: _noteController.text.trim(),
        categoryId: _selectedCategoryId,
        isFavorite: _isFavorite,
        isPrivate: _isPrivate,
        reminderAt: _reminderAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existing != null;
    final hasTracking = UrlHelper.hasTrackingParams(_urlController.text);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      isEditing ? 'Edit Link' : 'Save New Link',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: _isPrivate ? 'Private link' : 'Make private',
                      onPressed: () {
                        setState(() => _isPrivate = !_isPrivate);
                      },
                      icon: Icon(
                        _isPrivate
                            ? Icons.lock_rounded
                            : Icons.lock_open_rounded,
                        color: _isPrivate
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Pin to favorites',
                      onPressed: () {
                        setState(() => _isFavorite = !_isFavorite);
                      },
                      icon: Icon(
                        _isFavorite
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: _isFavorite
                            ? const Color(0xFFF59E0B)
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  autofocus: !isEditing && _urlController.text.isEmpty,
                  decoration: InputDecoration(
                    labelText: 'Website URL',
                    hintText: 'https://example.com',
                    prefixIcon: const Icon(Icons.link_rounded),
                    suffixIcon: TextButton.icon(
                      onPressed: _pasteFromClipboard,
                      icon: const Icon(Icons.content_paste_rounded, size: 18),
                      label: const Text('Paste'),
                    ),
                  ),
                  validator: (value) {
                    final raw = value?.trim() ?? '';
                    if (raw.isEmpty) {
                      return 'Please enter or paste a link';
                    }
                    final valid = UrlHelper.extractFirstUrl(raw) ??
                        UrlHelper.normalizeUrl(raw);
                    if (valid == null) {
                      return 'Enter a valid URL (e.g. youtube.com)';
                    }
                    return null;
                  },
                ),
                if (hasTracking) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ActionChip(
                      avatar: const Icon(Icons.cleaning_services_rounded, size: 15),
                      label: const Text('Clean tracking params'),
                      onPressed: _cleanUrlNow,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _userEditedTitle = true,
                  decoration: InputDecoration(
                    labelText: 'Title (auto-fetched when online)',
                    hintText: 'My important website',
                    prefixIcon: const Icon(Icons.title_rounded),
                    suffixIcon: _isFetchingTitle
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : IconButton(
                            tooltip: 'Fetch title from website',
                            onPressed: _refreshTitle,
                            icon: const Icon(Icons.auto_awesome_rounded, size: 20),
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
                    hintText: 'Why this link is important...',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Category',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ..._categories.map((cat) {
                      final selected = cat.id == _selectedCategoryId;
                      return ChoiceChip(
                        avatar: Icon(
                          cat.icon,
                          size: 16,
                          color: selected ? Colors.white : cat.color,
                        ),
                        label: Text(cat.name),
                        selected: selected,
                        selectedColor: cat.color,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : null,
                        ),
                        showCheckmark: false,
                        onSelected: (_) {
                          setState(() => _selectedCategoryId = cat.id);
                        },
                      );
                    }),
                    if (widget.onCreateCategory != null)
                      ActionChip(
                        avatar: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('New'),
                        onPressed: () async {
                          final created = await widget.onCreateCategory!();
                          if (created != null && mounted) {
                            setState(() {
                              _categories.add(created);
                              _selectedCategoryId = created.id;
                            });
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      'Read Later Reminder',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (_reminderAt != null)
                      TextButton(
                        onPressed: () => setState(() => _reminderAt = null),
                        child: const Text('Clear'),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('In 1 hr'),
                      selected: false,
                      onSelected: (_) => setState(
                        () => _reminderAt =
                            DateTime.now().add(const Duration(hours: 1)),
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Tonight 8 PM'),
                      selected: false,
                      onSelected: (_) =>
                          setState(() => _reminderAt = _tonightAt8()),
                    ),
                    ChoiceChip(
                      label: const Text('Tomorrow 9 AM'),
                      selected: false,
                      onSelected: (_) =>
                          setState(() => _reminderAt = _tomorrowAt9()),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.schedule_rounded, size: 16),
                      label: Text(
                        _reminderAt != null
                            ? _formatReminderShort(_reminderAt!)
                            : 'Custom',
                      ),
                      onPressed: _pickCustomReminder,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isPrivate,
                  onChanged: (v) => setState(() => _isPrivate = v),
                  secondary: Icon(
                    _isPrivate ? Icons.lock_rounded : Icons.lock_open_rounded,
                    color: _isPrivate ? theme.colorScheme.primary : null,
                  ),
                  title: const Text(
                    'Private Vault (Biometric Lock)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: const Text(
                    'Hide from main list & require fingerprint/PIN',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      isEditing ? Icons.check_rounded : Icons.bookmark_add_rounded,
                    ),
                    label: Text(
                      isEditing ? 'Update Link' : 'Save Link',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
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
