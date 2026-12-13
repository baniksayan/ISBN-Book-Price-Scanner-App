import 'package:flutter/material.dart';

import '../../../../domain/models/book_category.dart';
import '../../../core/app_theme.dart';
import '../../../core/widgets/store_loading_indicator.dart';
import '../view_models/category_manager_view_model.dart';
import 'widgets/category_form_dialog.dart';
import 'widgets/delete_category_dialog.dart';

/// Dynamic book/investment category manager accessible from Hamburger -> Catalog -> Book Categories.
class CategoryManagerView extends StatefulWidget {
  /// Creates a [CategoryManagerView].
  const CategoryManagerView({super.key, required this.viewModel});

  final CategoryManagerViewModel viewModel;

  @override
  State<CategoryManagerView> createState() => _CategoryManagerViewState();
}

class _CategoryManagerViewState extends State<CategoryManagerView> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.loadCategories();
  }

  Future<void> _openEditor({BookCategory? existing}) async {
    final vm = widget.viewModel;
    final result = await showDialog<CategoryFormResult>(
      context: context,
      builder: (_) => CategoryFormDialog(
        existing: existing,
        validateDuplicate: (trimmedName) {
          final normalized = trimmedName.toLowerCase();
          final duplicate = vm.summaries.any(
            (s) =>
                s.category.id != existing?.id &&
                s.category.name.trim().toLowerCase() == normalized,
          );
          return duplicate ? 'Category "$trimmedName" already exists.' : null;
        },
      ),
    );
    if (result == null || !mounted) return;

    final ok = existing == null
        ? await vm.createCategory(
                name: result.name,
                description: result.description,
              ) !=
              null
        : await vm.renameCategory(
            existing,
            newName: result.name,
            newDescription: result.description,
          );

    if (!ok && vm.errorMessage != null && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 4),
            content: Text(vm.errorMessage!),
          ),
        );
    }
  }

  Future<void> _confirmDelete(CategorySummary summary) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => DeleteCategoryDialog(
        categoryName: summary.category.name,
        assignedCountLabel: summary.formattedTitleCount,
      ),
    );
    if (confirmed == true) {
      await widget.viewModel.deleteCategory(summary.category);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final summaries = vm.summaries;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Book Categories'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  key: const Key('category_manager_add_button'),
                  onPressed: () => _openEditor(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accentTeal,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('New Category'),
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: vm.isLoading
                    ? const StoreLoadingState(
                        message: 'Loading book categories...',
                        subtitle: 'Calculating dynamic pool stock counts',
                      )
                    : summaries.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('No categories defined yet.'),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () => _openEditor(),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Create First Category'),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        key: const Key('category_manager_list'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: summaries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = summaries[index];
                          final accent = Color(item.category.colorValue);
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 14,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.category.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: AppTheme.inkPrimary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        if (item
                                            .category
                                            .description
                                            .isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 2,
                                            ),
                                            child: Text(
                                              item.category.description,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        AppTheme.inkSecondary,
                                                  ),
                                            ),
                                          ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          children: [
                                            _CatPill(
                                              label:
                                                  '${item.formattedTitleCount} titles',
                                            ),
                                            _CatPill(
                                              label:
                                                  '${item.formattedRemainingCopies} left',
                                            ),
                                            if (item.totalInvestment > 0)
                                              _CatPill(
                                                label:
                                                    'Invested ${item.formattedInvestment}',
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    key: Key(
                                      'edit_category_${item.category.id}',
                                    ),
                                    tooltip: 'Edit ${item.category.name}',
                                    onPressed: () =>
                                        _openEditor(existing: item.category),
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      color: AppTheme.accentTeal,
                                    ),
                                  ),
                                  IconButton(
                                    key: Key(
                                      'delete_category_${item.category.id}',
                                    ),
                                    tooltip: 'Delete ${item.category.name}',
                                    onPressed: () => _confirmDelete(item),
                                    constraints: const BoxConstraints(
                                      minWidth: 48,
                                      minHeight: 48,
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppTheme.dangerRed,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CatPill extends StatelessWidget {
  const _CatPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWarm,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppTheme.inkPrimary, fontWeight: FontWeight.w600),
      ),
    );
  }
}
