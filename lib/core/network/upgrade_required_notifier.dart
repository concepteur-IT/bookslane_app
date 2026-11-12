import 'package:flutter/foundation.dart';

/// Whether the server has told this build to update (HTTP 426
/// `UPGRADE_REQUIRED`). The network layer reports it from any request; the
/// update screen listens.
///
/// Once set it stays set for the life of the process: a build that is too old
/// stays too old until the app itself is replaced.
class UpgradeRequiredNotifier extends ChangeNotifier {
  bool _required = false;
  String? _minVersion;

  bool get isRequired => _required;

  /// The oldest version the server still accepts, when it said.
  String? get minVersion => _minVersion;

  void report([String? minVersion]) {
    if (_required && _minVersion == minVersion) return;
    _required = true;
    _minVersion = minVersion ?? _minVersion;
    notifyListeners();
  }
}
