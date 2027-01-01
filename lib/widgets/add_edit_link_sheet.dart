import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';

class AddEditLinkResult {
  final String title;
  final String url;
  final String note;
  final String categoryId;
  final bool isFavorite;

  const AddEditLinkResult({
    required this.title,
    required this.url,
    required this.note,
    required this.categoryId,
    required this.isFavorite,
  });
}

class AddEditLinkSheet extends StatefulWidget {
  final LinkItem? existing;
  final String? initialUrl;
  final String? initialTitle;
  final List<LinkCategory> categories;
  final String? defaultCategoryId;
  final Future<LinkCategory?> Function()? onCreateCategory;

  const AddEditLinkSheet({
    super.key,
    this.existing,
    this.initialUrl,
    this.initialTitle,
    required this.categories,
    this.defaultCategoryId,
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

  @override
  void initState() {
    super.initState();
    _categories = List<LinkCategory>.from(widget.categories);
    final existing = widget.existing;
    _urlController = TextEditingController(
      text: existing?.url ?? widget.initialUrl ?? '',
    );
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

    if (existing == null &&
        _titleController.text.trim().isEmpty &&
        _urlController.text.trim().isNotEmpty) {
      final normalized = UrlHelper.normalizeUrl(_urlController.text);
      if (normalized != null) {
        _titleController.text = UrlHelper.suggestTitleFromUrl(normalized);
      }
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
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
    final extracted = UrlHelper.extractFirstUrl(raw) ?? raw;
    setState(() {
      _urlController.text = extracted;
      if (_titleController.text.trim().isEmpty) {
        final normalized = UrlHelper.normalizeUrl(extracted);
        if (normalized != null) {
          _titleController.text = UrlHelper.suggestTitleFromUrl(normalized);
        }
      }
    });
  }

  void _autoFillTitle() {
    final normalized = UrlHelper.normalizeUrl(_urlController.text);
    if (normalized == null) return;
    setState(() {
      _titleController.text = UrlHelper.suggestTitleFromUrl(normalized);
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final extracted = UrlHelper.extractFirstUrl(_urlController.text) ??
        UrlHelper.normalizeUrl(_urlController.text);
    if (extracted == null) return;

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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existing != null;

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
                const SizedBox(height: 14),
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
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Title (optional)',
                    hintText: 'My important website',
                    prefixIcon: const Icon(Icons.title_rounded),
                    suffixIcon: IconButton(
                      tooltip: 'Suggest title from URL',
                      onPressed: _autoFillTitle,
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
                          color: selected
                              ? Colors.white
                              : cat.color,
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
                const SizedBox(height: 22),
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
