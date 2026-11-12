import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/auth/domain/entities/auth_failure.dart';
import 'package:bookslane_app/features/auth/presentation/pages/change_password_page.dart';
import 'package:bookslane_app/features/auth/presentation/providers/auth_provider.dart';

enum _Step { email, otp, newPassword }

/// Forgot password, in three steps on one page:
/// email → the 6-digit code emailed to it (valid 10 minutes) → new password.
///
/// Pops back to sign-in when done. Nothing here signs anyone in: the API ends
/// every session on reset, so the user signs in with the new password.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  static const _resendSeconds = 60;
  static const _otpLength = 6;

  final _emailKey = GlobalKey<FormState>();
  final _otpKey = GlobalKey<FormState>();
  final _pwKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _otp = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  final _confirmFocus = FocusNode();

  _Step _step = _Step.email;
  bool _busy = false;
  bool _obscure = true;
  String? _resetToken;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _otp.dispose();
    _new.dispose();
    _confirm.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  /// Runs [work] with the busy flag; failures become a toast.
  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await work();
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      AppToast.error(context, failure.message);
      _onFailure(failure);
    } catch (_) {
      if (!mounted) return;
      AppToast.error(context, 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onFailure(AuthFailure failure) {
    switch (failure.code) {
      case 'OTP_EXPIRED' || 'OTP_TOO_MANY_ATTEMPTS':
        // A fresh code is the only way forward.
        _otp.clear();
      case 'RESET_TOKEN_INVALID':
        setState(() {
          _resetToken = null;
          _step = _Step.email;
        });
    }
  }

  Future<void> _sendCode() async {
    if (!(_emailKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthProvider>();
    await _run(() async {
      await auth.requestPasswordReset(_email.text.trim());
      if (!mounted) return;
      _otp.clear();
      setState(() => _step = _Step.otp);
      _startCooldown();
    });
  }

  Future<void> _resend() async {
    if (_cooldown > 0) return;
    final auth = context.read<AuthProvider>();
    await _run(() async {
      await auth.requestPasswordReset(_email.text.trim());
      if (!mounted) return;
      _otp.clear();
      AppToast.info(context, 'A new code is on its way.');
      _startCooldown();
    });
  }

  Future<void> _verify() async {
    if (!(_otpKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthProvider>();
    await _run(() async {
      final token = await auth.verifyResetOtp(
        email: _email.text.trim(),
        otp: _otp.text,
      );
      if (!mounted) return;
      setState(() {
        _resetToken = token;
        _step = _Step.newPassword;
      });
    });
  }

  Future<void> _reset() async {
    if (!(_pwKey.currentState?.validate() ?? false)) return;
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await _run(() async {
      await auth.resetPassword(
        resetToken: _resetToken!,
        newPassword: _new.text,
      );
      navigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Password reset. Sign in with your new password.'),
          ),
        );
    });
  }

  void _back() {
    switch (_step) {
      case _Step.email:
        Navigator.of(context).pop();
      case _Step.otp:
        setState(() => _step = _Step.email);
      case _Step.newPassword:
        // The token is single-use and tied to the verified code — start over.
        setState(() {
          _resetToken = null;
          _step = _Step.email;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == _Step.email,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _busy ? null : _back),
          title: const Text('Forgot password'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: switch (_step) {
              _Step.email => _emailStep(),
              _Step.otp => _otpStep(),
              _Step.newPassword => _passwordStep(),
            },
          ),
        ),
      ),
    );
  }

  Widget _emailStep() => Form(
    key: _emailKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Reset your password', style: AppTypography.displayMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Enter your account email and we will send you a 6-digit code.',
          style: AppTypography.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.xl),
        const FieldLabel('Email'),
        const SizedBox(height: AppSpacing.labelGap),
        AppTextField(
          controller: _email,
          hintText: 'you@example.com',
          prefixIcon: Icons.mail_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          validator: (v) {
            final email = (v ?? '').trim();
            if (email.isEmpty) return 'Please enter your email';
            if (!AppConstants.emailPattern.hasMatch(email)) {
              return 'Please enter a valid email address';
            }
            return null;
          },
          onFieldSubmitted: (_) => _sendCode(),
        ),
        const SizedBox(height: AppSpacing.xl),
        CtaButton(
          label: 'SEND CODE',
          icon: Icons.send_rounded,
          isLoading: _busy,
          onPressed: _sendCode,
        ),
      ],
    ),
  );

  Widget _otpStep() => Form(
    key: _otpKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Enter the code', style: AppTypography.displayMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'If ${_email.text.trim()} is a publisher account, we sent it a '
          '6-digit code. It is valid for 10 minutes.',
          style: AppTypography.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.xl),
        const FieldLabel('Verification code'),
        const SizedBox(height: AppSpacing.labelGap),
        AppTextField(
          controller: _otp,
          hintText: '6-digit code',
          prefixIcon: Icons.pin_outlined,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(_otpLength),
          ],
          validator: (v) => (v ?? '').length == _otpLength
              ? null
              : 'Enter the $_otpLength-digit code',
          onFieldSubmitted: (_) => _verify(),
        ),
        const SizedBox(height: AppSpacing.xl),
        CtaButton(
          label: 'VERIFY',
          icon: Icons.check_rounded,
          isLoading: _busy,
          onPressed: _verify,
        ),
        const SizedBox(height: AppSpacing.sm),
        Center(
          child: TextButton(
            onPressed: (_busy || _cooldown > 0) ? null : _resend,
            child: Text(
              _cooldown > 0 ? 'Resend code in ${_cooldown}s' : 'Resend code',
            ),
          ),
        ),
      ],
    ),
  );

  Widget _passwordStep() => Form(
    key: _pwKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Choose a new password', style: AppTypography.displayMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Code verified. Pick a password you have not used elsewhere.',
          style: AppTypography.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.xl),
        const FieldLabel('New password'),
        const SizedBox(height: AppSpacing.labelGap),
        AppTextField(
          controller: _new,
          hintText: 'At least 8 characters, a letter and a number',
          prefixIcon: Icons.lock_reset_rounded,
          obscureText: _obscure,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          suffixIcon: IconButton(
            onPressed: () => setState(() => _obscure = !_obscure),
            icon: Icon(
              _obscure
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: AppSizes.iconMd,
            ),
            tooltip: _obscure ? 'Show passwords' : 'Hide passwords',
          ),
          validator: ChangePasswordPage.validateNewPassword,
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
          validator: (v) => v == _new.text ? null : 'Passwords do not match',
          onFieldSubmitted: (_) => _reset(),
        ),
        const SizedBox(height: AppSpacing.xl),
        CtaButton(
          label: 'RESET PASSWORD',
          icon: Icons.check_rounded,
          isLoading: _busy,
          onPressed: _reset,
        ),
      ],
    ),
  );
}
