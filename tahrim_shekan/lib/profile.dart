import 'package:flutter_v2ray_client/flutter_v2ray.dart';

class Profile {
  final String link;
  final String host;
  final String name;
  bool get isDemo => host.endsWith('.invalid');
  final String config;
  Profile._(this.link, this.host, this.name, this.config);

  static Profile? parse(String input, {int number = 1}) {
    final link = input.trim();
    if (link.length > 16384 ||
        !RegExp(r'^(vless|vmess|trojan|ss)://').hasMatch(link) ||
        link.contains(RegExp(r'[\r\n]'))) {
      return null;
    }
    try {
      final server = V2ray.parseFromURL(link);
      final settings = server.outbound1['settings'];
      final String? credential = settings['vnext'] != null
          ? settings['vnext'][0]['users'][0]['id']
          : settings['servers'][0]['password'];
      if (credential == null ||
          credential.trim().isEmpty ||
          server.address.isEmpty ||
          server.address.contains(RegExp(r'\s')) ||
          server.port < 1 ||
          server.port > 65535) {
        return null;
      }
      var label = '';
      try {
        label = server.remark.trim();
      } catch (_) {
        // Some share formats omit the display name.
      }
      if (label.isEmpty ||
          label.length > 72 ||
          label.toLowerCase().contains(server.address.toLowerCase()) ||
          RegExp(
            r'[.:@/\x00-\x1f\u202a-\u202e\u2066-\u2069]',
          ).hasMatch(label)) {
        label = 'پروفایل $number';
      }
      return Profile._(
        link,
        server.address,
        label,
        server.getFullConfiguration(),
      );
    } catch (_) {
      return null;
    }
  }
}
