import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import 'package:bookslane_app/core/config/api_endpoints.dart';
import 'package:bookslane_app/core/network/api_client.dart';
import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/core/network/json_coerce.dart';
import 'package:bookslane_app/features/profile/domain/entities/profile.dart';
import 'package:bookslane_app/features/profile/domain/repositories/profile_repository.dart';

/// `GET /v1/profile` — small enough that the wire format, the call and the
/// error mapping live in one file.
class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl({required this.apiClient});

  final ApiClient apiClient;

  @override
  Future<Profile> fetchProfile() => _guard(() async {
    final response = await apiClient.dio.get<dynamic>(ApiEndpoints.profile);
    return _parse(response.data);
  });

  @override
  Future<Profile> uploadLogo(XFile file) => _guard(() async {
    final response = await apiClient.dio.put<dynamic>(
      ApiEndpoints.profileLogo,
      data: FormData.fromMap({
        'logo': MultipartFile.fromBytes(
          await file.readAsBytes(),
          filename: file.name.isNotEmpty ? file.name : 'logo',
          contentType: _mediaTypeFor(file),
        ),
      }),
    );
    return _parse(response.data);
  });

  @override
  Future<void> removeLogo() =>
      _guard(() => apiClient.dio.delete<dynamic>(ApiEndpoints.profileLogo));

  /// image_picker's `mimeType` is not always set; fall back to the extension.
  DioMediaType _mediaTypeFor(XFile file) {
    final mime = file.mimeType;
    if (mime != null && mime.isNotEmpty) return DioMediaType.parse(mime);
    return switch (file.name.split('.').last.toLowerCase()) {
      'png' => DioMediaType('image', 'png'),
      'webp' => DioMediaType('image', 'webp'),
      _ => DioMediaType('image', 'jpeg'),
    };
  }

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw mapDioException(error);
    } on FormatException {
      throw const ApiFailure(
        'The server sent something unexpected. Please try again.',
      );
    }
  }

  Profile _parse(Object? json) {
    if (json is! Map<String, dynamic>) throw const FormatException();

    DateTime date(Object? v) =>
        DateTime.tryParse(jsonString(v))?.toLocal() ?? DateTime.now();
    final logo = jsonString(json['logo_url']).trim();

    return Profile(
      id: jsonString(json['id']),
      legacyUserId: jsonString(json['user_id']),
      email: jsonString(json['email']).trim(),
      firstName: jsonString(json['first_name']).trim(),
      lastName: jsonString(json['last_name']).trim(),
      mobile: jsonString(json['mobile']).trim(),
      address: jsonString(json['address']).trim(),
      roleIds: jsonString(json['role_ids']).trim(),
      isActive: jsonInt(json['status']) == 1,
      createdAt: date(json['created_at']),
      updatedAt: date(json['updated_at']),
      logoUrl: logo.isEmpty ? null : logo,
    );
  }
}
