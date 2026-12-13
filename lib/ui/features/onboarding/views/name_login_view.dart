import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/app_constants.dart';
import '../../../core/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../view_models/name_login_view_model.dart';

/// One-time onboarding screen asking for the user's name and saving it locally.
class NameLoginView extends StatefulWidget {
  /// Creates a [NameLoginView].
  const NameLoginView({
    super.key,
    required this.viewModel,
    required this.onNameSaved,
  });

  final NameLoginViewModel viewModel;
  final void Function(String savedUserName) onNameSaved;

  @override
  State<NameLoginView> createState() => _NameLoginViewState();
}

class _NameLoginViewState extends State<NameLoginView> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final savedName = await widget.viewModel.submitName(_nameController.text);
    if (savedName != null && mounted) {
      widget.onNameSaved(savedName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: AppTheme.surfaceWarm,
        systemNavigationBarDividerColor: AppTheme.surfaceWarm,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          final vm = widget.viewModel;

          return Scaffold(
            backgroundColor: AppTheme.surfaceWarm,
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: AppLogo(size: 84)),
                        const SizedBox(height: 24),
                        Semantics(
                          header: true,
                          child: Text(
                            'Welcome to ${AppConstants.appName}',
                            textAlign: TextAlign.center,
                            style: textTheme.headlineSmall?.copyWith(
                              color: AppTheme.inkPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Enter your name once to personalize your quick bookstore scanner.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppTheme.inkSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ExcludeSemantics(
                                  child: Text(
                                    'Your Name',
                                    style: textTheme.labelLarge?.copyWith(
                                      color: AppTheme.inkPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Semantics(
                                  label: 'Your Name',
                                  child: TextField(
                                    key: const Key('name_input_field'),
                                    controller: _nameController,
                                    enabled: !vm.isSaving,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.done,
                                    onChanged: (_) => vm.clearValidationError(),
                                    onSubmitted: (_) => _submit(),
                                    decoration: InputDecoration(
                                      hintText: 'e.g. Sayan',
                                      prefixIcon: const Icon(
                                        Icons.person_outline_rounded,
                                      ),
                                      errorText: vm.validationError,
                                      filled: true,
                                      fillColor: AppTheme.surfaceWarm,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: Colors.black.withValues(
                                            alpha: 0.1,
                                          ),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide(
                                          color: Colors.black.withValues(
                                            alpha: 0.1,
                                          ),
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
                                ),
                                const SizedBox(height: 20),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: 52,
                                  ),
                                  child: FilledButton(
                                    key: const Key('name_continue_button'),
                                    onPressed: vm.isSaving ? null : _submit,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.accentTeal,
                                    ),
                                    child: vm.isSaving
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              color: Colors.white,
                                              semanticsLabel: 'Saving name',
                                            ),
                                          )
                                        : const Text(
                                            'Continue',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
