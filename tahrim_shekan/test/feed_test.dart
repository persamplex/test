import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahrim_shekan/feed.dart';
import 'package:tahrim_shekan/main.dart';

const base =
    'vless://00000000-0000-4000-8000-000000000001@192.0.2.45:443?security=tls';
const feed = '$base#London%201\n$base#Paris';

void main() {
  test('ignores duplicates, comments and invalid lines and masks addresses', () {
    final list = parseFeed(
      '# note\r\ninvalid\r\n$feed\n$feed\n$base#192.0.2.45\n$base#2001:db8::1\n$base',
    );
    expect(list.map((p) => p.name), [
      'London 1',
      'Paris',
      'پروفایل 3',
      'پروفایل 4',
      'پروفایل 5',
    ]);
    expect(
      parseFeed('vless://demo@example.invalid:443#Demo').single.isDemo,
      isTrue,
    );
  });
  testWidgets(
    'load, choose, refresh and restore without showing the endpoint',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      for (final name in [
        'flutter_v2ray_client',
        'flutter_v2ray_client/status',
      ]) {
        messenger.setMockMethodCallHandler(
          MethodChannel(name),
          (call) async => null,
        );
      }
      var calls = 0;
      Future<String> fetch() async {
        calls++;
        if (calls == 1) return feed;
        if (calls == 2) return '$base#Rome\n$base#Paris';
        throw StateError('offline');
      }

      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(TahrimApp(fetch: fetch));
      await tester.pumpAndSettle();
      expect(find.textContaining('192.0.2.45'), findsNothing);
      await tap(find.text('London 1'));
      expect(find.textContaining('192.0.2.45'), findsNothing);
      await tap(find.text('Paris'));
      await tap(find.byIcon(Icons.refresh_rounded));
      expect(find.text('Paris'), findsOneWidget);
      await tap(find.text('Paris'));
      await tap(find.text('Rome'));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(TahrimApp(fetch: fetch));
      await tester.pumpAndSettle();
      expect(find.text('Rome'), findsOneWidget);
      expect(calls, 3);
    },
  );
}
