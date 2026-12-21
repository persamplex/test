import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahrim_shekan/main.dart';

void main() {
  testWidgets(
    'empty profile opens settings and permission denial stays offline',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      FlutterSecureStorage.setMockInitialValues({});
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const methods = MethodChannel('flutter_v2ray_client');
      const events = MethodChannel('flutter_v2ray_client/status');
      final calls = <String>[];
      messenger.setMockMethodCallHandler(events, (call) async => null);
      messenger.setMockMethodCallHandler(methods, (call) async {
        calls.add(call.method);
        return call.method == 'requestPermission' ? false : null;
      });
      await tester.pumpWidget(
        TahrimApp(fetch: () async => 'vless://demo@host.invalid:443#Sample'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'trojan://demo@example.org:443',
      );
      await tester.tap(find.text('ذخیره کانفیگ'));
      await tester.pumpAndSettle();
      expect(find.text('example.org'), findsNothing);
      expect(find.text('پروفایل 1'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.power_settings_new_rounded));
      await tester.pumpAndSettle();
      expect(calls, ['initializeV2Ray', 'requestPermission']);
      expect(find.text('قطع است'), findsOneWidget);
    },
  );
}
