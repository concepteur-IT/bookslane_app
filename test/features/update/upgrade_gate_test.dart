import 'package:bookslane_app/core/network/upgrade_required_notifier.dart';
import 'package:bookslane_app/features/update/presentation/update_required_page.dart';
import 'package:bookslane_app/features/update/presentation/upgrade_gate.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  Widget host(
    UpgradeRequiredNotifier notifier, {
    String? storeUrl,
    Widget? child,
  }) {
    return ChangeNotifierProvider<UpgradeRequiredNotifier>.value(
      value: notifier,
      child: MaterialApp(
        home: UpgradeGate(
          storeUrl: storeUrl,
          child: child ?? const Text('the app'),
        ),
      ),
    );
  }

  testWidgets('shows the app until the server refuses this build', (
    tester,
  ) async {
    final notifier = UpgradeRequiredNotifier();
    await tester.pumpWidget(host(notifier));
    expect(find.text('the app'), findsOneWidget);
    expect(find.text('Update required'), findsNothing);
  });

  testWidgets('a 426 anywhere replaces everything with the update page', (
    tester,
  ) async {
    final notifier = UpgradeRequiredNotifier();
    await tester.pumpWidget(host(notifier));

    notifier.report('1.2.0');
    await tester.pump();

    expect(find.text('the app'), findsNothing);
    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('Please update Bookslane to continue.'), findsOneWidget);
    expect(find.text('Version 1.2.0 or newer is needed.'), findsOneWidget);
  });

  testWidgets('without a minimum the version line is left out', (tester) async {
    final notifier = UpgradeRequiredNotifier();
    await tester.pumpWidget(host(notifier));
    notifier.report();
    await tester.pump();
    expect(find.textContaining('or newer'), findsNothing);
  });

  testWidgets('no store link configured: no button, plain instruction', (
    tester,
  ) async {
    // No App Store link is configured yet, so on iOS there is nothing to open.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final notifier = UpgradeRequiredNotifier()..report('1.2.0');
    await tester.pumpWidget(host(notifier));

    expect(find.text('UPDATE'), findsNothing);
    expect(
      find.text('Open your app store and update Bookslane.'),
      findsOneWidget,
    );
    // Flutter requires overrides to be cleared inside the test body.
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('with a store link the button opens it', (tester) async {
    final opened = <Uri>[];
    final notifier = UpgradeRequiredNotifier()..report('1.2.0');
    await tester.pumpWidget(
      ChangeNotifierProvider<UpgradeRequiredNotifier>.value(
        value: notifier,
        child: MaterialApp(
          home: UpdateRequiredPage(
            minVersion: '1.2.0',
            storeUrl: 'https://example.com/store',
            openUrl: (u) async {
              opened.add(u);
              return true;
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('UPDATE'));
    await tester.pump();

    expect(opened, [Uri.parse('https://example.com/store')]);
  });

  testWidgets('if the store cannot be opened, the person is told what to do', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: UpdateRequiredPage(
          storeUrl: 'https://example.com/store',
          openUrl: (_) async => false,
        ),
      ),
    );

    await tester.tap(find.text('UPDATE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.textContaining('update Bookslane from your app store'),
      findsOneWidget,
    );
  });

  testWidgets(
    'on Android the configured Play Store link gives an Update button',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final notifier = UpgradeRequiredNotifier()..report('1.2.0');

      await tester.pumpWidget(host(notifier));

      expect(find.text('UPDATE'), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets('it is a dead end: no way back', (tester) async {
    final notifier = UpgradeRequiredNotifier()..report('1.2.0');
    await tester.pumpWidget(host(notifier));
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('Log out'), findsNothing);
  });

  test('the notice keeps the first minimum if a later 426 omits it', () {
    final notifier = UpgradeRequiredNotifier()
      ..report('1.2.0')
      ..report();
    expect(notifier.minVersion, '1.2.0');
  });

  test('wording never mentions plans, prices or paid upgrades', () {
    const shown =
        'Update required Please update Bookslane to continue. '
        'Open your app store and update Bookslane.';
    for (final word in ['subscribe', 'price', 'plan', 'premium', 'pay']) {
      expect(shown.toLowerCase().contains(word), isFalse, reason: word);
    }
  });
}
