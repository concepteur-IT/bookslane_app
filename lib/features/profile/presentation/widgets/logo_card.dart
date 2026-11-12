import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/profile/presentation/providers/profile_provider.dart';

/// The publisher's invoice logo: preview, upload/replace, remove.
///
/// The server stores every logo as a PNG of at most 500 × 100 px and 200 KB, so
/// the preview uses that same 5:1 box and what is shown here is what the
/// invoice will print.
class LogoCard extends StatelessWidget {
  const LogoCard({super.key, this.picker});

  /// Injectable for tests.
  final Future<XFile?> Function()? picker;

  Future<XFile?> _pick() => picker != null
      ? picker!()
      : ImagePicker().pickImage(
          source: ImageSource.gallery,
          // Plenty for a 500×100 target; spares a 12 MP photo the upload.
          maxWidth: 1500,
          maxHeight: 300,
        );

  Future<void> _upload(BuildContext context) async {
    final provider = context.read<ProfileProvider>();
    XFile? file;
    try {
      file = await _pick();
    } on Exception {
      if (!context.mounted) return;
      AppToast.error(context, 'Could not open the image picker.');
      return;
    }
    if (file == null) return;

    final error = await provider.uploadLogo(file);
    if (!context.mounted) return;
    error == null
        ? AppToast.success(context, 'Logo updated.')
        : AppToast.error(context, error);
  }

  Future<void> _remove(BuildContext context) async {
    final provider = context.read<ProfileProvider>();
    final error = await provider.removeLogo();
    if (!context.mounted) return;
    error == null
        ? AppToast.success(context, 'Logo removed.')
        : AppToast.error(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    final logoUrl = provider.profile?.logoUrl;
    final saving = provider.isSavingLogo;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceBackground,
        borderRadius: AppRadius.lgAll,
        boxShadow: AppShadows.card,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Invoice logo', style: AppTypography.titleMedium),
          const Divider(height: AppSpacing.lg),
          AspectRatio(
            aspectRatio: 5, // 500 × 100 px, the largest the invoice slot allows
            child: Container(
              key: const Key('logo-preview'),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppRadius.mdAll,
                border: Border.all(color: AppColors.inputBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: saving
                  ? const Center(child: CircularProgressIndicator())
                  : logoUrl == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            size: AppSizes.logoTile / 2,
                            color: AppColors.disabledText,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text('No logo yet', style: AppTypography.caption),
                        ],
                      ),
                    )
                  : Image.network(
                      // The server keeps one logo per account; a new upload has
                      // a new file name, so the URL itself busts the cache.
                      logoUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(
                          'Could not load the logo',
                          style: AppTypography.caption,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Printed at the top of your A4 invoices. Any image works — we shrink it '
            'to fit 500 × 100 px (under 200 KB). A wide logo on a transparent '
            'PNG looks best.',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: saving ? null : () => _upload(context),
                  icon: const Icon(Icons.upload_rounded),
                  label: Text(logoUrl == null ? 'UPLOAD LOGO' : 'REPLACE LOGO'),
                ),
              ),
              if (logoUrl != null) ...[
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  tooltip: 'Remove logo',
                  onPressed: saving ? null : () => _remove(context),
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: AppColors.errorText,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
