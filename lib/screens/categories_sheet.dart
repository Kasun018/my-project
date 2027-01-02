import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';

class CategoryEditorDialog extends StatefulWidget {
  final LinkCategory? existing;

  const CategoryEditorDialog({super.key, this.existing});

  @override
  State<CategoryEditorDialog> createState() => _CategoryEditorDialogState();
}

class _CategoryEditorDialogState extends State<CategoryEditorDialog> {
  late final TextEditingController _nameController;
  late int _selectedColor;
  late String _selectedIconKey;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _selectedColor = widget.existing?.colorValue ?? categoryColorPalette.first;
    _selectedIconKey = widget.existing?.iconKey ?? 'folder';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Give this folder a short name');
      return;
    }
    final id = widget.existing?.id ??
        'cat_${DateTime.now().microsecondsSinceEpoch}';
    Navigator.of(context).pop(
      LinkCategory(
        id: id,
        name: name,
        colorValue: _selectedColor,
        iconKey: _selectedIconKey,
        isDefault: widget.existing?.isDefault ?? false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.existing == null ? 'New folder' : 'Edit folder'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              decoration: InputDecoration(
                labelText: 'Folder name',
                hintText: 'Reading, Receipts, Trips…',
                errorText: _nameError,
              ),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 18),
            Text('Color', style: theme.textTheme.labelMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: categoryColorPalette.map((colorVal) {
                final selected = colorVal == _selectedColor;
                return Semantics(
                  label: selected ? 'Selected color' : 'Choose color',
                  button: true,
                  child: InkWell(
                    onTap: () => setState(() => _selectedColor = colorVal),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Color(colorVal),
                        shape: BoxShape.circle,
                        border: selected
                            ? Border.all(
                                color: theme.colorScheme.onSurface,
                                width: 2.5,
                              )
                            : null,
                      ),
                      child: selected
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 17,
                            )
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Text('Icon', style: theme.textTheme.labelMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categoryIcons.entries.map((entry) {
                final selected = entry.key == _selectedIconKey;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _selectedIconKey = entry.key),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: selected
                          ? Color(_selectedColor).withValues(alpha: 0.16)
                          : theme.colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? Color(_selectedColor)
                            : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      entry.value,
                      size: 20,
                      color: selected
                          ? Color(_selectedColor)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(widget.existing == null ? 'Create' : 'Save'),
        ),
      ],
    );
  }
}

class CategoriesSheet extends StatelessWidget {
  final List<LinkCategory> categories;
  final Map<String, int> linkCounts;
  final Future<void> Function() onAddCategory;
  final Future<void> Function(LinkCategory category) onEditCategory;
  final Future<void> Function(LinkCategory category) onDeleteCategory;

  const CategoriesSheet({
    super.key,
    required this.categories,
    required this.linkCounts,
    required this.onAddCategory,
    required this.onEditCategory,
    required this.onDeleteCategory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (context, controller) {
          return Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outline,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 10),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Folders', style: theme.textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          'Keep similar links together',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const Spacer(),
                    FilledButton.tonalIcon(
                      onPressed: onAddCategory,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('New folder'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: categories.length,
                  itemBuilder: (ctx, index) {
                    final cat = categories[index];
                    final count = linkCounts[cat.id] ?? 0;
                    final canDelete = cat.id != 'general';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        contentPadding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: cat.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(cat.icon, color: cat.color, size: 20),
                        ),
                        title: Text(
                          cat.name,
                          style: theme.textTheme.titleSmall,
                        ),
                        subtitle: Text(
                          count == 0
                              ? 'Empty'
                              : '$count ${count == 1 ? 'link' : 'links'}',
                          style: theme.textTheme.bodySmall,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit ${cat.name}',
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => onEditCategory(cat),
                            ),
                            if (canDelete)
                              IconButton(
                                tooltip: 'Remove ${cat.name}',
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                  color: theme.colorScheme.error,
                                ),
                                onPressed: () => onDeleteCategory(cat),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
