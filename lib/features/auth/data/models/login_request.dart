import 'package:bookslane_app/core/device/device_identity.dart';

class LoginRequest {
  final String email;
  final String password;

  /// Who is signing in: the API replaces any other device's session, and
  /// shows this name in its "signed in on …" message. Null in tests only.
  final DeviceIdentity? device;

  LoginRequest({required this.email, required this.password, this.device});

  Map<String, dynamic> toJson() {
    return {'email': email, 'password': password, ...?device?.loginFields};
  }
}
