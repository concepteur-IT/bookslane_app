import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';

/// Shows a member's sign-in details **once**. The server never returns a
/// password again, so this is the publisher's only chance to copy it.
Future<void> showCredentialsDialog(
  BuildContext context, {
  required String title,
  required String memberName,
  required String? email,
  required String password,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CredentialsDialog(
      title: title,
      memberName: memberName,
      email: email,
      password: password,
    ),
  );
}

class _CredentialsDialog extends StatelessWidget {
  const _CredentialsDialog({
    required this.title,
    required this.memberName,
    required this.email,
    required this.password,
  });

  final String title;
  final String memberName;
  final String? email;
  final String password;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Share these with $memberName. For your security the password '
              'is shown only now — copy it before you close this.',
              style: AppTypography.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            if (email != null) _Line(label: 'Email (username)', value: email!),
            _Line(label: 'Password', value: password, strong: true),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(
              ClipboardData(
                text: email == null
                    ? password
                    : 'Email: $email\nPassword: $password',
              ),
            );
            if (context.mounted) {
              AppToast.success(context, 'Copied to the clipboard.');
            }
          },
          icon: const Icon(Icons.copy_rounded),
          label: const Text('COPY'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('DONE'),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          SelectableText(
            value,
            style: strong
                ? AppTypography.titleMedium.copyWith(letterSpacing: 1)
                : AppTypography.bodyLarge,
          ),
        ],
      ),
    );
  }
}
