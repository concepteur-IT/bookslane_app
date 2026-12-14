import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:bookslane_app/core/network/api_failure.dart';
import 'package:bookslane_app/features/profile/domain/entities/profile.dart';
import 'package:bookslane_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:bookslane_app/features/profile/presentation/providers/profile_provider.dart';
import 'package:bookslane_app/features/profile/presentation/widgets/payment_qr_card.dart';

Profile _profile({String? qr}) => Profile(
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
  paymentQrUrl: qr,
);

class _Repo implements ProfileRepository {
  String? qr;
  ApiFailure? failure;
  final uploaded = <String>[];

  @override
  Future<Profile> fetchProfile() async => _profile(qr: qr);

  @override
  Future<Profile> uploadPaymentQr(XFile file) async {
    if (failure != null) throw failure!;
    uploaded.add(file.name);
    qr = 'http://x/payment-qr.png';
    return _profile(qr: qr);
  }

  @override
  Future<void> removePaymentQr() async => qr = null;

  @override
  Future<Profile> uploadLogo(XFile file) => throw UnimplementedError();

  @override
  Future<void> removeLogo() => throw UnimplementedError();
}

Future<ProfileProvider> _pump(WidgetTester tester, _Repo repo) async {
  final provider = ProfileProvider(repo);
  await provider.load();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PaymentQrCard(
              picker: () async =>
                  XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'qr.png'),
            ),
          ),
        ),
      ),
    ),
  );
  return provider;
}

void main() {
  testWidgets('empty state, then add, replace and remove', (tester) async {
    final repo = _Repo();
    final provider = await _pump(tester, repo);
    expect(find.text('No QR yet'), findsOneWidget);
    expect(find.text('ADD QR CODE'), findsOneWidget);
    expect(find.byTooltip('Remove QR code'), findsNothing);

    await tester.tap(find.text('ADD QR CODE'));
    await tester.pump();
    await tester.pump();

    expect(repo.uploaded, hasLength(1));
    expect(provider.profile!.paymentQrUrl, 'http://x/payment-qr.png');
    expect(find.text('REPLACE QR CODE'), findsOneWidget);
    expect(find.byTooltip('Remove QR code'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove QR code'));
    await tester.pump();
    await tester.pump();
    expect(provider.profile!.paymentQrUrl, isNull);
    expect(find.text('ADD QR CODE'), findsOneWidget);
  });

  testWidgets('a rejected upload shows the server message and keeps state', (
    tester,
  ) async {
    final repo = _Repo()
      ..failure = const ApiFailure('The QR code image must be 5MB or smaller.');
    final provider = await _pump(tester, repo);

    await tester.tap(find.text('ADD QR CODE'));
    await tester.pump();
    await tester.pump();

    expect(
      find.text('The QR code image must be 5MB or smaller.'),
      findsOneWidget,
    );
    expect(provider.profile!.paymentQrUrl, isNull);
    expect(find.text('ADD QR CODE'), findsOneWidget);
  });
}
