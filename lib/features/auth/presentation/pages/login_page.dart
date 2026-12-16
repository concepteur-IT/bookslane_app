import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:bookslane_app/features/auth/domain/session_end_message.dart';
import 'package:bookslane_app/features/auth/presentation/widgets/login_form.dart';

/// Sign-in screen: purple brand header with the logo, and a white sheet
/// carrying the form.
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  /// Runs the sign-in.
  ///
  /// On success nothing navigates here — [AuthProvider] flips to
  /// authenticated and `AuthGate` swaps the screen. On failure the message
  /// comes back as an [AuthFailure] and goes straight into a toast.
  Future<void> _signIn(
    BuildContext context,
    String email,
    String password,
  ) async {
    try {
      await context.read<AuthProvider>().login(
        email: email,
        password: password,
      );
    } on AuthFailure catch (failure) {
      if (!context.mounted) return;
      // The full-screen update page already explains this one.
      if (failure.kind == AuthFailureKind.upgradeRequired) return;
      AppToast.error(context, failure.message);
    } catch (_) {
      // Nothing should reach here — the repository maps everything to
      // AuthFailure — but a crash on the sign-in screen would trap the user.
      if (!context.mounted) return;
      AppToast.error(context, 'Something went wrong. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      // Light status bar icons over the purple header.
      value: AppTheme.brandOverlay,
      child: Scaffold(
        backgroundColor: AppColors.brandPrimaryDark,
        body: DecoratedBox(
          decoration: AppDecorations.brandHeader,
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // The sheet fills whatever height is left below the branding,
                // and the whole screen scrolls once the keyboard opens.
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    // IntrinsicHeight lets the sheet below take the leftover
                    // space, so it reaches the bottom edge on tall screens
                    // instead of leaving a purple strip under it.
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const _Branding(),
                          Expanded(
                            child: _FormSheet(
                              notice: context.select<AuthProvider, String?>(
                                (auth) => auth.sessionEnded
                                    ? sessionEndMessage(
                                        auth.sessionEndCode,
                                        isMember: auth.sessionEndWasMember,
                                      )
                                    : null,
                              ),
                              child: LoginForm(
                                initialEmail: context
                                    .read<AuthProvider>()
                                    .rememberedEmail,
                                isSubmitting: context
                                    .select<AuthProvider, bool>(
                                      (auth) => auth.isSubmitting,
                                    ),
                                onSubmit: (email, password) =>
                                    _signIn(context, email, password),
                                onForgotPassword: () => Navigator.of(context)
                                    .push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const ForgotPasswordPage(),
                                      ),
                                    ),
                                // onCreateAccount: () {},
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo tile, app name and tagline on the purple header.
class _Branding extends StatelessWidget {
  const _Branding();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.xxxl + AppSpacing.lg,
        AppSpacing.page,
        AppSpacing.xxxl + AppSpacing.xxl,
      ),
      child: Column(
        children: [
          Container(
            width: AppSizes.logoTile,
            height: AppSizes.logoTile,
            decoration: AppDecorations.logoTile,
            // The artwork runs to the edge of its own canvas, so it fills the
            // tile edge to edge; clipping keeps it inside the tile's shape.
            clipBehavior: Clip.antiAlias,
            child: Image.asset(AppAssets.logo, fit: BoxFit.contain),
          ),

          const SizedBox(height: AppSpacing.lg),

          Text(
            'Bookslane',
            textAlign: TextAlign.center,
            style: AppTypography.displayLarge.copyWith(
              color: AppColors.brandHeaderText,
            ),
          ),

          const SizedBox(height: AppSpacing.sm),

          Text(
            'Sign in to continue to your workspace',
            textAlign: TextAlign.center,
            style: AppTypography.bodyLarge.copyWith(
              color: AppColors.brandHeaderSubtitleText,
            ),
          ),
        ],
      ),
    );
  }
}

/// White sheet that overlaps the brand header and holds the form.
class _FormSheet extends StatelessWidget {
  const _FormSheet({required this.child, this.notice});

  final Widget child;

  /// Why the user is back here ("signed out because …"), or null.
  final String? notice;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: AppDecorations.sheet,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.xl + AppSpacing.xxs,
        AppSpacing.page,
        // Keep the sheet clear of the keyboard when it comes up.
        AppSpacing.xl + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            _SessionNotice(message: notice!),
            const SizedBox(height: AppSpacing.lg),
          ],
          child,
        ],
      ),
    );
  }
}

/// Tells the person why they are looking at the sign-in screen again. Stays
/// until they dismiss it or sign in.
class _SessionNotice extends StatelessWidget {
  const _SessionNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('session-notice'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.warningBackground,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.warningText),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.info_outline_rounded,
                color: AppColors.warningText,
                size: AppSizes.iconMd,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: AppTypography.bodyMedium.copyWith(
                  color: AppColors.headingText,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Dismiss',
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  context.read<AuthProvider>().acknowledgeSessionEnd(),
              icon: const Icon(Icons.close_rounded, size: AppSizes.iconMd),
            ),
          ],
        ),
      ),
    );
  }
}
