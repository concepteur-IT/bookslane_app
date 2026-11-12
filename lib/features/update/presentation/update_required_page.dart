import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:bookslane_app/core/config/config.dart';
import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';

/// Opens [url] outside the app. Injectable so tests need no platform channel.
typedef UrlOpener = Future<bool> Function(Uri url);

Future<bool> _openExternally(Uri url) =>
    launchUrl(url, mode: LaunchMode.externalApplication);

/// Full-screen "Update required": the server refuses this build.
///
/// Deliberately a dead end — no navigation, no retry, no sign-out. Every API
/// call from this build would be refused, so the only way forward is a newer
/// build. Wording is plain: no prices, plans or upgrades (the app is free).
class UpdateRequiredPage extends StatelessWidget {
  const UpdateRequiredPage({
    super.key,
    this.minVersion,
    this.storeUrl,
    this.openUrl = _openExternally,
  });

  /// The oldest version the server accepts, when it said.
  final String? minVersion;

  /// Where Update goes; null when no store link is configured for this platform.
  final String? storeUrl;

  final UrlOpener openUrl;

  @override
  Widget build(BuildContext context) {
    final url = storeUrl;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.brandPrimaryDark,
        body: DecoratedBox(
          decoration: AppDecorations.brandHeader,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.page),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: AppSizes.logoTile,
                        height: AppSizes.logoTile,
                        decoration: AppDecorations.logoTile,
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(AppAssets.logo, fit: BoxFit.contain),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        'Update required',
                        textAlign: TextAlign.center,
                        style: AppTypography.displayLarge.copyWith(
                          color: AppColors.brandHeaderText,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Please update Bookslane to continue.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyLarge.copyWith(
                          color: AppColors.brandHeaderSubtitleText,
                        ),
                      ),
                      if (minVersion != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Version $minVersion or newer is needed.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.brandHeaderSubtitleText,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xxl),
                      if (url != null)
                        CtaButton(
                          label: 'UPDATE',
                          icon: Icons.system_update_alt_rounded,
                          onPressed: () => _open(context, url),
                        )
                      else
                        Text(
                          'Open your app store and update Bookslane.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.brandHeaderSubtitleText,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, String url) async {
    final opened = await openUrl(Uri.parse(url));
    if (!opened && context.mounted) {
      AppToast.error(
        context,
        'Could not open the store. Please update Bookslane from your app store.',
      );
    }
  }
}
