import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';

/// Lets the signed-in user replace their password.
///
/// [forced] is the first-sign-in case: the password came from the thinkerslane
/// admin, so there is no back button and no way past this screen except
/// changing it (or signing out). Otherwise it is a normal pushed page.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key, this.forced = false});

  final bool forced;

  /// Mirrors the API's rules so most mistakes never cost a round trip.
  static String? validateNewPassword(String? value) {
    final v = value ?? '';
    if (v.length < 8) return 'Use at least 8 characters';
    if (v.length > 72) return 'Use at most 72 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v)) return 'Include at least one letter';
    if (!RegExp(r'\d').hasMatch(v)) return 'Include at least one number';
    return null;
  }

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  final _newFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _obscure = true;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    _newFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final auth = context.read<AuthProvider>();
    if (auth.isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await auth.changePassword(
        currentPassword: _current.text,
        newPassword: _new.text,
      );
      if (!mounted) return;
      AppToast.success(context, 'Password changed.');
      // Forced: AuthGate swaps to the dashboard by itself. Pushed: close.
      if (!widget.forced && navigator.canPop()) navigator.pop();
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      AppToast.error(context, failure.message);
    }
  }

  Widget _visibilityToggle() => IconButton(
    onPressed: () => setState(() => _obscure = !_obscure),
    icon: Icon(
      _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      size: AppSizes.iconMd,
    ),
    tooltip: _obscure ? 'Show passwords' : 'Hide passwords',
  );

  @override
  Widget build(BuildContext context) {
    final submitting = context.select<AuthProvider, bool>(
      (p) => p.isSubmitting,
    );

    return PopScope(
      canPop: !widget.forced,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.forced,
          title: Text(widget.forced ? 'Set a new password' : 'Change password'),
          actions: [
            if (widget.forced)
              TextButton(
                onPressed: submitting
                    ? null
                    : () => context.read<AuthProvider>().logout(),
                child: const Text('Sign out'),
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Form(
              key: _formKey,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.forced) ...[
                      Text(
                        'Choose your own password',
                        style: AppTypography.displayMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'You signed in with a password given to you by '
                        'Thinkerslane. For your security, set a new one '
                        'before you continue.',
                        style: AppTypography.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                    FieldLabel(
                      widget.forced ? 'Temporary password' : 'Current password',
                    ),
                    const SizedBox(height: AppSpacing.labelGap),
                    AppTextField(
                      controller: _current,
                      hintText: '........',
                      prefixIcon: Icons.lock_outline_rounded,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.password],
                      suffixIcon: _visibilityToggle(),
                      validator: (v) => (v ?? '').isEmpty
                          ? 'Please enter your current password'
                          : null,
                      onFieldSubmitted: (_) => _newFocus.requestFocus(),
                    ),
                    const SizedBox(height: AppSpacing.fieldGap),
                    const FieldLabel('New password'),
                    const SizedBox(height: AppSpacing.labelGap),
                    AppTextField(
                      controller: _new,
                      focusNode: _newFocus,
                      hintText: 'At least 8 characters, a letter and a number',
                      prefixIcon: Icons.lock_reset_rounded,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      validator: (v) {
                        final rule = ChangePasswordPage.validateNewPassword(v);
                        if (rule != null) return rule;
                        if (v == _current.text) {
                          return 'Choose a password different from the current one';
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _confirmFocus.requestFocus(),
                    ),
                    const SizedBox(height: AppSpacing.fieldGap),
                    const FieldLabel('Confirm new password'),
                    const SizedBox(height: AppSpacing.labelGap),
                    AppTextField(
                      controller: _confirm,
                      focusNode: _confirmFocus,
                      hintText: 'Repeat the new password',
                      prefixIcon: Icons.lock_outline_rounded,
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      validator: (v) =>
                          v == _new.text ? null : 'Passwords do not match',
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    CtaButton(
                      label: 'CHANGE PASSWORD',
                      icon: Icons.check_rounded,
                      isLoading: submitting,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
