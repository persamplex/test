import 'package:flutter_v2ray_client/flutter_v2ray.dart';

class Profile {
  final String link;
  final String host;
  final String protocol;
  final String config;
  Profile._(this.link, this.host, this.protocol, this.config);

  static Profile? parse(String input) {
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
      return Profile._(
        link,
        server.address,
        link.split(':').first.toUpperCase(),
        server.getFullConfiguration(),
      );
    } catch (_) {
      return null;
    }
  }
}
