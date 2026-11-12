import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/profile/domain/entities/profile.dart';
import 'package:bookslane_app/features/profile/domain/repositories/profile_repository.dart';

class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._repository);

  final ProfileRepository _repository;

  Profile? _profile;
  String? _error;
  bool _isLoading = false;

  Profile? get profile => _profile;
  String? get error => _error;
  bool get isLoading => _isLoading;

  bool _isSavingLogo = false;
  bool get isSavingLogo => _isSavingLogo;

  /// Uploads [file] as the invoice logo. Returns an error message, or null on
  /// success (the profile then carries the new `logoUrl`).
  Future<String?> uploadLogo(XFile file) => _saveLogo(() async {
    _profile = await _repository.uploadLogo(file);
  });

  Future<String?> removeLogo() => _saveLogo(() async {
    await _repository.removeLogo();
    _profile = await _repository.fetchProfile();
  });

  Future<String?> _saveLogo(Future<void> Function() work) async {
    if (_isSavingLogo) return null;
    _isSavingLogo = true;
    notifyListeners();
    try {
      await work();
      return null;
    } on ApiFailure catch (failure) {
      return failure.message;
    } finally {
      _isSavingLogo = false;
      notifyListeners();
    }
  }

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _profile = await _repository.fetchProfile();
    } on ApiFailure catch (failure) {
      _error = failure.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
