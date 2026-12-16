import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/team/domain/password_rules.dart';
import 'package:bookslane_app/features/team/presentation/providers/team_provider.dart';
import 'package:bookslane_app/features/team/presentation/widgets/credentials_dialog.dart';

/// Add a team member: name, email (their username) and a password.
///
/// On success the sign-in details are shown once in a dialog, then this page
/// closes.
class AddMemberPage extends StatefulWidget {
  const AddMemberPage({super.key});

  @override
  State<AddMemberPage> createState() => _AddMemberPageState();
}

class _AddMemberPageState extends State<AddMemberPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure =
      false; // shown by default: the publisher is about to read it out

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final provider = context.read<TeamProvider>();
    final navigator = Navigator.of(context);
    final name = _name.text.trim();
    final email = _email.text.trim().toLowerCase();

    final result = await provider.add(
      name: name,
      email: email,
      password: _password.text,
    );
    if (!mounted) return;
    if (!result.ok) {
      AppToast.error(context, result.error!);
      return;
    }
    await showCredentialsDialog(
      context,
      title: 'Team member added',
      memberName: name,
      email: email,
      password: result.password ?? _password.text,
    );
    if (navigator.canPop()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final adding = context.select<TeamProvider, bool>((p) => p.isAdding);

    return Scaffold(
      appBar: AppBar(title: const Text('Add team member')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FieldLabel('Name', isRequired: true),
                const SizedBox(height: AppSpacing.labelGap),
                AppTextField(
                  controller: _name,
                  hintText: 'e.g. Asha Kumar',
                  prefixIcon: Icons.person_outline_rounded,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  validator: validateTeamName,
                ),
                const SizedBox(height: AppSpacing.fieldGap),
                const FieldLabel('Email (their username)', isRequired: true),
                const SizedBox(height: AppSpacing.labelGap),
                AppTextField(
                  controller: _email,
                  hintText: 'name@example.com',
                  prefixIcon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: validateTeamEmail,
                ),
                const SizedBox(height: AppSpacing.fieldGap),
                const FieldLabel('Password', isRequired: true),
                const SizedBox(height: AppSpacing.labelGap),
                AppTextField(
                  controller: _password,
                  hintText: 'At least 8, with a letter and a number',
                  prefixIcon: Icons.lock_outline_rounded,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  validator: validateTeamPassword,
                  onFieldSubmitted: (_) => _submit(),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        tooltip: _obscure ? 'Show password' : 'Hide password',
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: AppSizes.iconMd,
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          if (_password.text.isEmpty) return;
                          await Clipboard.setData(
                            ClipboardData(text: _password.text),
                          );
                          if (context.mounted) {
                            AppToast.success(context, 'Password copied.');
                          }
                        },
                        tooltip: 'Copy password',
                        icon: const Icon(
                          Icons.copy_rounded,
                          size: AppSizes.iconMd,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      _password.text = generateTeamPassword();
                      _obscure = false;
                    }),
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: const Text('GENERATE A PASSWORD'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'They sign in with this email and password on one phone at a '
                  'time. You can log them out, reset their password or remove '
                  'them from the Team screen.',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                CtaButton(
                  label: 'ADD MEMBER',
                  isLoading: adding,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
