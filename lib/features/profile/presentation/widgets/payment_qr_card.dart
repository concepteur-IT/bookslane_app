import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/profile/presentation/providers/profile_provider.dart';

/// The owner's payment QR: preview, add/replace, remove.
///
/// This is the code customers scan on the checkout "Scan to pay" screen, so
/// what is shown here is exactly what they will see. It is cropped square
/// before upload (a screenshot of a UPI app usually has a border and a name
/// around the code), and the server stores it as a PNG so it stays scannable.
class PaymentQrCard extends StatelessWidget {
  const PaymentQrCard({super.key, this.picker});

  /// Injectable for tests. A picker given here also skips the native crop
  /// screen, which cannot run in a widget test.
  final Future<XFile?> Function()? picker;

  Future<XFile?> _pick() async {
    if (picker != null) return picker!();

    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2000,
      maxHeight: 2000,
    );
    if (picked == null) return null;

    final cropped = await ImageCropper().cropImage(
      sourcePath: picked.path,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      compressFormat: ImageCompressFormat.png,
      maxWidth: 1000,
      maxHeight: 1000,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop the QR code',
          toolbarColor: AppColors.ctaBackground,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: AppColors.ctaBackground,
          lockAspectRatio: true,
        ),
        IOSUiSettings(
          title: 'Crop the QR code',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
        ),
      ],
    );
    return cropped == null ? null : XFile(cropped.path);
  }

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

    final error = await provider.uploadPaymentQr(file);
    if (!context.mounted) return;
    error == null
        ? AppToast.success(context, 'Payment QR updated.')
        : AppToast.error(context, error);
  }

  Future<void> _remove(BuildContext context) async {
    final provider = context.read<ProfileProvider>();
    final error = await provider.removePaymentQr();
    if (!context.mounted) return;
    error == null
        ? AppToast.success(context, 'Payment QR removed.')
        : AppToast.error(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    final qrUrl = provider.profile?.paymentQrUrl;
    final saving = provider.isSavingQr;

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
          Text('Payment QR code', style: AppTypography.titleMedium),
          const Divider(height: AppSpacing.lg),
          Center(
            child: SizedBox(
              width: 200,
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  key: const Key('qr-preview'),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: AppRadius.mdAll,
                    border: Border.all(color: AppColors.inputBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: saving
                      ? const Center(child: CircularProgressIndicator())
                      : qrUrl == null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.qr_code_2_rounded,
                                size: AppSizes.logoTile / 2,
                                color: AppColors.disabledText,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text('No QR yet', style: AppTypography.caption),
                            ],
                          ),
                        )
                      : Image.network(
                          // A new upload has a new file name, so the URL
                          // itself busts the cache.
                          qrUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Center(
                            child: Text(
                              'Could not load the QR',
                              style: AppTypography.caption,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Customers scan this on the "Scan to pay" screen at checkout. '
            'Crop it tight around the code and check it scans with a UPI app.',
            style: AppTypography.caption,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: saving ? null : () => _upload(context),
                  icon: const Icon(Icons.upload_rounded),
                  label: Text(qrUrl == null ? 'ADD QR CODE' : 'REPLACE QR CODE'),
                ),
              ),
              if (qrUrl != null) ...[
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  tooltip: 'Remove QR code',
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
