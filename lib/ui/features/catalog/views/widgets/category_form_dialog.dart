import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../../domain/models/book_category.dart';
import '../../../../core/app_theme.dart';

/// Result returned when saving a dynamic category from [CategoryFormDialog].
typedef CategoryFormResult = ({String name, String description});

/// Self-contained modal dialog for creating or editing a dynamic [BookCategory]
/// with top SVG illustration, outlined fields, and side-by-side actions.
class CategoryFormDialog extends StatefulWidget {
  /// Creates a [CategoryFormDialog].
  const CategoryFormDialog({super.key, this.existing, this.validateDuplicate});

  final BookCategory? existing;
  final String? Function(String trimmedName)? validateDuplicate;

  @override
  State<CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<CategoryFormDialog> {
  static const String _addIllustrationAsset =
      'assets/add_category_illustration.svg';
  static const String _editIllustrationAsset =
      'assets/category_illustration.svg';
  static const Color _cancelSurface = Color(0xFFEAEFF4);

  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _descController = TextEditingController(
      text: widget.existing?.description ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = 'Category name cannot be empty.');
      return;
    }
    final duplicateError = widget.validateDuplicate?.call(trimmed);
    if (duplicateError != null) {
      setState(() => _error = duplicateError);
      return;
    }
    Navigator.of(context).pop<CategoryFormResult>((
      name: trimmed,
      description: _descController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isEditing = widget.existing != null;
    final isLargeText = MediaQuery.textScalerOf(context).scale(16) >= 24;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: Material(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          elevation: 14,
          shadowColor: Colors.black.withValues(alpha: 0.22),
          child: Stack(
            children: [
              Positioned(
                top: -40,
                left: -40,
                child: IgnorePointer(
                  child: Container(
                    width: 240,
                    height: 190,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.only(
                        bottomRight: Radius.circular(180),
                      ),
                      gradient: RadialGradient(
                        center: Alignment.topLeft,
                        radius: 1.0,
                        colors: [
                          const Color(0xFFD5F1F2).withValues(alpha: 0.9),
                          const Color(0xFFE7F6F6).withValues(alpha: 0.45),
                          const Color(0x00FFFFFF),
                        ],
                        stops: const [0.0, 0.58, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Center(
                        child: SvgPicture.asset(
                          isEditing
                              ? _editIllustrationAsset
                              : _addIllustrationAsset,
                          height: 144,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      header: true,
                      child: isEditing
                          ? Text(
                              'Edit Category',
                              textAlign: TextAlign.center,
                              style: textTheme.headlineSmall?.copyWith(
                                color: AppTheme.inkPrimary,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            )
                          : Text.rich(
                              TextSpan(
                                style: textTheme.headlineSmall?.copyWith(
                                  color: AppTheme.inkPrimary,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                                children: const [
                                  TextSpan(text: 'Add '),
                                  TextSpan(
                                    text: 'Category',
                                    style: TextStyle(
                                      color: AppTheme.accentTeal,
                                    ),
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.center,
                            ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isEditing ? 'Update the category name and notes.' : 'Create a new book category to organize your collection.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppTheme.inkSecondary,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Category Name *',
                      style: textTheme.labelLarge?.copyWith(
                        color: AppTheme.accentTeal,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('category_dialog_name_input'),
                      controller: _nameController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) {
                        if (_error != null) {
                          setState(() => _error = null);
                        }
                      },
                      style: textTheme.bodyLarge?.copyWith(
                        color: AppTheme.inkPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: 'e.g. Old Combined Invested Books',
                        errorText: _error,
                        filled: true,
                        fillColor: const Color(0xFFFAFDFD),
                        prefixIcon: const Icon(
                          Icons.local_offer_outlined,
                          color: AppTheme.accentTeal,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppTheme.accentTeal,
                            width: 1.4,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: AppTheme.accentTeal.withValues(alpha: 0.45),
                            width: 1.3,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppTheme.accentTeal,
                            width: 1.8,
                          ),
                        ),
                        errorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppTheme.dangerRed,
                            width: 1.5,
                          ),
                        ),
                        focusedErrorBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppTheme.dangerRed,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Notes (Optional)',
                      style: textTheme.labelLarge?.copyWith(
                        color: AppTheme.inkPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('category_dialog_desc_input'),
                      controller: _descController,
                      minLines: 2,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppTheme.inkPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Add a short description or note...',
                        filled: true,
                        fillColor: const Color(0xFFFAFDFD),
                        prefixIcon: const Padding(
                          padding: EdgeInsets.only(bottom: 18),
                          child: Icon(
                            Icons.description_outlined,
                            color: AppTheme.inkSecondary,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: Colors.black.withValues(alpha: 0.16),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: Colors.black.withValues(alpha: 0.16),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppTheme.accentTeal,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (isLargeText) ...[
                      _buildSaveButton(isEditing),
                      const SizedBox(height: 10),
                      _buildCancelButton(),
                    ] else
                      Row(
                        children: [
                          Expanded(child: _buildCancelButton()),
                          const SizedBox(width: 12),
                          Expanded(child: _buildSaveButton(isEditing)),
                        ],
                      ),
                  ],
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: IconButton(
                  key: const Key('category_dialog_close_button'),
                  tooltip: 'Close dialog',
                  onPressed: () => Navigator.of(context).pop(),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: _cancelSurface,
                    foregroundColor: AppTheme.inkPrimary,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCancelButton() {
    return FilledButton(
      key: const Key('category_dialog_cancel_button'),
      onPressed: () => Navigator.of(context).pop(),
      style: FilledButton.styleFrom(
        backgroundColor: _cancelSurface,
        foregroundColor: AppTheme.inkPrimary,
        elevation: 0,
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: const Text(
        'Cancel',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildSaveButton(bool isEditing) {
    return FilledButton.icon(
      key: const Key('category_dialog_save_button'),
      onPressed: _submit,
      style: FilledButton.styleFrom(
        backgroundColor: AppTheme.accentTeal,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: Icon(isEditing ? Icons.check_rounded : Icons.add_rounded, size: 19),
      label: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}
