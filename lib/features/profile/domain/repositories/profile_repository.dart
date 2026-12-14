import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/features/profile/domain/entities/profile.dart';

/// The signed-in owner's own account. Throws [ApiFailure] and nothing else.
abstract interface class ProfileRepository {
  Future<Profile> fetchProfile();

  /// Sets the invoice logo and returns the updated profile. The server fits it
  /// to the 500×100 px (200 KB) invoice slot, so any reasonable image will do.
  Future<Profile> uploadLogo(XFile file);

  Future<void> removeLogo();

  /// Sets the payment QR shown at checkout and returns the updated profile.
  Future<Profile> uploadPaymentQr(XFile file);

  Future<void> removePaymentQr();
}
