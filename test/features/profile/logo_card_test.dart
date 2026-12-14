import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/profile/domain/entities/profile.dart';
import 'package:bookslane_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:bookslane_app/features/profile/presentation/providers/profile_provider.dart';
import 'package:bookslane_app/features/profile/presentation/widgets/logo_card.dart';

Profile _profile({String? logo}) => Profile(
  id: '1',
  legacyUserId: '0',
  email: 'a@b.c',
  firstName: 'A',
  lastName: 'B',
  mobile: '',
  address: '',
  roleIds: '5',
  isActive: true,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  logoUrl: logo,
);

class _Repo implements ProfileRepository {
  String? logo;
  ApiFailure? failure;
  final uploaded = <String>[];

  @override
  Future<Profile> fetchProfile() async => _profile(logo: logo);

  @override
  Future<Profile> uploadLogo(XFile file) async {
    if (failure != null) throw failure!;
    uploaded.add(file.name);
    logo = 'http://x/logo.png';
    return _profile(logo: logo);
  }

  @override
  Future<void> removeLogo() async => logo = null;

  @override
  Future<Profile> uploadPaymentQr(XFile file) => throw UnimplementedError();

  @override
  Future<void> removePaymentQr() => throw UnimplementedError();
}

Future<ProfileProvider> _pump(WidgetTester tester, _Repo repo) async {
  final provider = ProfileProvider(repo);
  await provider.load();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        home: Scaffold(
          body: LogoCard(
            picker: () async =>
                XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'logo.png'),
          ),
        ),
      ),
    ),
  );
  return provider;
}

void main() {
  testWidgets('shows an empty state, uploads, then offers replace/remove', (
    tester,
  ) async {
    final repo = _Repo();
    final provider = await _pump(tester, repo);
    expect(find.text('No logo yet'), findsOneWidget);
    expect(find.text('UPLOAD LOGO'), findsOneWidget);

    await tester.tap(find.text('UPLOAD LOGO'));
    await tester.pump();
    await tester.pump();

    expect(repo.uploaded, hasLength(1));
    expect(provider.profile!.logoUrl, 'http://x/logo.png');
    expect(find.text('REPLACE LOGO'), findsOneWidget);
    expect(find.byTooltip('Remove logo'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove logo'));
    await tester.pump();
    await tester.pump();
    expect(provider.profile!.logoUrl, isNull);
    expect(find.text('UPLOAD LOGO'), findsOneWidget);
  });

  testWidgets('a rejected upload shows the server message and keeps state', (
    tester,
  ) async {
    final repo = _Repo()
      ..failure = const ApiFailure('Logo must be 5MB or smaller.');
    final provider = await _pump(tester, repo);

    await tester.tap(find.text('UPLOAD LOGO'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Logo must be 5MB or smaller.'), findsOneWidget);
    expect(provider.profile!.logoUrl, isNull);
  });
}
