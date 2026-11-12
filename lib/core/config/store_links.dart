import 'package:flutter/foundation.dart';

/// Where "Update" sends someone whose build is too old.
///
/// Set per release with `--dart-define=STORE_URL_IOS=…` (and the other
/// platforms). A platform with no link has no Update button; the page then tells
/// the person to update from their app store. Never invent a URL here.
abstract final class StoreLinks {
  // Google Play URLs are fixed by the package name, so this one is known.
  static const String _android = String.fromEnvironment(
    'STORE_URL_ANDROID',
    defaultValue: 'https://play.google.com/store/apps/details?id=com.concepteurtechnologies.bookslane_app',
  );

  // The App Store link needs the numeric app id, known only once the app is
  // created in App Store Connect.
  static const String _ios = String.fromEnvironment('STORE_URL_IOS');
  static const String _macos = String.fromEnvironment('STORE_URL_MACOS');
  static const String _windows = String.fromEnvironment('STORE_URL_WINDOWS');

  /// The link for this build's platform, or null when none is configured.
  static String? forPlatform(TargetPlatform platform, {bool isWeb = false}) {
    if (isWeb) return null; // the web build updates itself
    final url = switch (platform) {
      TargetPlatform.android => _android,
      TargetPlatform.iOS => _ios,
      TargetPlatform.macOS => _macos,
      TargetPlatform.windows => _windows,
      TargetPlatform.linux || TargetPlatform.fuchsia => '',
    };
    return url.isEmpty ? null : url;
  }
}
