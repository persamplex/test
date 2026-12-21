import 'dart:convert';
import 'dart:io';
import 'profile.dart';

List<Profile> parseFeed(String text) {
  final result = <Profile>[];
  final seen = <String>{};
  for (final row in const LineSplitter().convert(text)) {
    final link = row.trim();
    if (!link.startsWith('vless://') || !seen.add(link)) continue;
    final item = Profile.parse(link, number: result.length + 1);
    if (item != null) result.add(item);
    if (result.length == 100) break;
  }
  return result;
}

Future<String> fetchFeed() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(
      Uri.https(
        'raw.githubusercontent.com',
        '/persamplex/test/main/profiles.txt',
        {'v': DateTime.now().millisecondsSinceEpoch.toString()},
      ),
    );
    request.followRedirects = false;
    final response = await request.close().timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw const HttpException('Unavailable');
    final bytes = <int>[];
    await for (final block in response.timeout(const Duration(seconds: 8))) {
      if (bytes.length + block.length > 512 * 1024) {
        throw const FormatException();
      }
      bytes.addAll(block);
    }
    return utf8.decode(bytes);
  } finally {
    client.close(force: true);
  }
}
