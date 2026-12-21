import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahrim_shekan/profile.dart';
import 'package:tahrim_shekan/settings.dart';

const id = '12345678-1234-1234-1234-123456789012';
const link = 'vless://$id@example.org:443?security=tls&type=tcp#demo';
void main() {
  test('reject malformed and unsupported links', () {
    for (final value in [
      '',
      'vless://',
      'https://example.org',
      'vmess://bad',
      'trojan://host',
      'ss://bad',
      'vless://a@host:99999',
      '$link\n$link',
    ]) {
      expect(Profile.parse(value), isNull, reason: value);
    }
  });
  test('parse all four protocols', () {
    final vmess = base64Encode(
      utf8.encode(
        jsonEncode({
          'id': id,
          'add': 'example.org',
          'port': '443',
          'net': 'tcp',
          'ps': 'test',
          'tls': 'tls',
          'aid': '0',
        }),
      ),
    );
    final ss = base64Encode(utf8.encode('aes-256-gcm:test'));
    for (final value in [
      link,
      'vmess://$vmess',
      'ss://$ss@example.org:443',
      'trojan://test@example.org:443',
    ]) {
      final profile = Profile.parse(value)!;
      expect(profile.host, 'example.org');
      expect(jsonDecode(profile.config)['outbounds'][0]['tag'], 'proxy');
    }
  });
  testWidgets('save only valid links, then remove with confirmation', (
    tester,
  ) async {
    Profile? saved;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => Settings(
                    profile: saved,
                    save: (v) async {
                      saved = v;
                    },
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('open');
    await tap('ذخیره کانفیگ');
    expect(find.text('لینک کانفیگ معتبر نیست.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), link);
    await tap('ذخیره کانفیگ');
    expect(saved?.link, link);
    await tap('open');
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tap('حذف');
    expect(saved, isNull);
  });
}
