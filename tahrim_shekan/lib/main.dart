import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_v2ray_client/flutter_v2ray.dart';
import 'profile.dart';
import 'feed.dart';
import 'settings.dart';

const mint = Color(0xff54efc7);
const navy = Color(0xff091322);
const panel = Color(0xff142339);
const title = 'تحریم شکن';

void main() => runApp(const TahrimApp());

class TahrimApp extends StatelessWidget {
  const TahrimApp({super.key, this.fetch = fetchFeed});
  final Future<String> Function() fetch;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: title,
    debugShowCheckedModeBanner: false,
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'Vazir',
      scaffoldBackgroundColor: navy,
      colorScheme: ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
        primary: mint,
        surface: panel,
      ),
      appBarTheme: const AppBarTheme(backgroundColor: navy),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
      ),
    ),
    home: Home(fetch: fetch),
  );
}

class Home extends StatefulWidget {
  const Home({super.key, required this.fetch});
  final Future<String> Function() fetch;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  static const storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  late final vpn = V2ray(onStatusChanged: update);
  V2RayStatus status = V2RayStatus();
  Profile? manual;
  List<Profile> profiles = [];
  String? selected;
  bool refreshing = false;
  List<Profile> get options => [if (manual != null) manual!, ...profiles];
  Profile? get profile =>
      options.where((p) => p.link == selected).firstOrNull ??
      options.firstOrNull;

  Future<void> refresh() async {
    if (refreshing || active || busy) return;
    setState(() => refreshing = true);
    try {
      final text = await widget.fetch().timeout(const Duration(seconds: 10));
      final next = parseFeed(text);
      if (next.isEmpty) throw const FormatException();
      if (!mounted || active || busy) return;
      setState(() => profiles = next);
      await storage.write(key: 'feed', value: text);
    } catch (_) {
      if (mounted) notify('فهرست پروفایل‌ها به‌روز نشد.');
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  Future<void> choose() async {
    if (active || busy) {
      notify('برای تغییر پروفایل ابتدا اتصال را قطع کنید.');
      return;
    }
    final list = options;
    if (list.isEmpty) {
      if (refreshing) return;
      return settings();
    }
    final picked = await showModalBottomSheet<Profile>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'انتخاب پروفایل',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            for (final item in list)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                selected: item.link == profile?.link,
                selectedTileColor: mint.withAlpha(20),
                leading: const Icon(Icons.dns_outlined),
                title: Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: item.link == profile?.link
                    ? const Icon(Icons.check_circle_rounded)
                    : null,
                onTap: () => Navigator.pop(ctx, item),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted || active) return;
    if (!options.any((p) => p.link == picked.link)) {
      notify('فهرست تغییر کرده، دوباره انتخاب کنید.');
      return;
    }
    setState(() => selected = picked.link);
    try {
      await storage.write(key: 'selected', value: selected);
    } catch (_) {
      notify('انتخاب پروفایل ذخیره نشد.');
    }
  }

  bool loading = true, ready = false, busy = false, starting = false;
  Timer? timeout;
  bool get connected => status.state == 'CONNECTED';
  bool get active => connected || starting || status.state == 'CONNECTING';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    timeout?.cancel();
    super.dispose();
  }

  void notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> load() async {
    try {
      manual = Profile.parse(await storage.read(key: 'server') ?? '');
      selected = await storage.read(key: 'selected');
      profiles = parseFeed(await storage.read(key: 'feed') ?? '');
    } catch (_) {
      notify('خواندن کانفیگ ممکن نشد.');
    }
    try {
      await vpn.initialize();
      ready = true;
    } catch (_) {
      notify('سرویس VPN در دسترس نیست.');
    }
    if (mounted) {
      setState(() => loading = false);
      unawaited(refresh());
    }
  }

  void update(V2RayStatus next) {
    if (!mounted) return;
    final failed = starting && next.state == 'DISCONNECTED';
    setState(() {
      status = next;
      if (next.state != 'CONNECTING') {
        timeout?.cancel();
        starting = false;
      }
    });
    if (failed) notify('اتصال برقرار نشد. کانفیگ و اینترنت را بررسی کنید.');
  }

  Future<void> settings() async {
    if (active || busy) {
      notify('برای تغییر کانفیگ ابتدا اتصال را قطع کنید.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Settings(
          profile: manual,
          save: (value) async {
            if (active) throw StateError('VPN active');
            await storage.write(key: 'server', value: value?.link);
            await storage.write(key: 'selected', value: value?.link);
            if (mounted) {
              setState(() {
                manual = value;
                selected = value?.link;
              });
            }
          },
        ),
      ),
    );
  }

  Future<void> toggle() async {
    if (busy || loading) return;
    final server = profile;
    if (!active && server == null) {
      if (refreshing) return;
      return settings();
    }
    if (!active && server!.isDemo) {
      notify('این پروفایل نمونه است و به سرور واقعی وصل نمی‌شود.');
      return;
    }
    setState(() => busy = true);
    try {
      if (!ready) {
        await vpn.initialize();
        ready = true;
      }
      if (active) {
        timeout?.cancel();
        await vpn.stopV2Ray();
        if (mounted) setState(() => starting = false);
      } else if (await vpn.requestPermission()) {
        if (!mounted) return;
        setState(() => starting = true);
        timeout = Timer(const Duration(seconds: 25), () {
          if (starting) {
            notify('اتصال طول کشید. دوباره تلاش کنید.');
            toggle();
          }
        });
        await vpn.startV2Ray(
          remark: title,
          config: server!.config,
          proxyOnly: false,
          notificationDisconnectButtonName: 'قطع اتصال',
        );
      } else {
        notify('برای اتصال باید مجوز VPN را تأیید کنید.');
      }
    } catch (_) {
      timeout?.cancel();
      starting = false;
      notify('درخواست انجام نشد. سرویس VPN را بررسی کنید.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = connected ? mint : const Color(0xff88aaff);
    final action = active
        ? 'قطع اتصال'
        : profile == null
        ? 'افزودن کانفیگ'
        : 'اتصال';
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 22,
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: mint, size: 29),
            SizedBox(width: 10),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تازه‌سازی پروفایل‌ها',
            onPressed: loading || busy || active || refreshing ? null : refresh,
            icon: refreshing
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          IconButton.filledTonal(
            tooltip: 'تنظیمات',
            onPressed: loading ? null : settings,
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => SingleChildScrollView(
            child: Center(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: 510,
                  minHeight: bounds.maxHeight,
                ),
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Column(
                      children: [
                        Text(
                          loading
                              ? 'در حال آماده‌سازی'
                              : connected
                              ? 'متصل'
                              : active
                              ? 'در حال اتصال…'
                              : 'قطع است',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          connected ? status.duration : '00:00:00',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            letterSpacing: 3,
                            fontSize: 19,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Column(
                        children: [
                          Container(
                            width: 218,
                            height: 218,
                            padding: const EdgeInsets.all(17),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: color.withAlpha(45)),
                              gradient: RadialGradient(
                                colors: [
                                  color.withAlpha(90),
                                  color.withAlpha(5),
                                ],
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(13),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: color.withAlpha(110)),
                              ),
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: color,
                                  foregroundColor: navy,
                                  shape: const CircleBorder(),
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: busy || loading ? null : toggle,
                                child: busy
                                    ? const CircularProgressIndicator()
                                    : Icon(
                                        Icons.power_settings_new_rounded,
                                        size: 78,
                                        semanticLabel: action,
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(action, style: const TextStyle(fontSize: 17)),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        Material(
                          color: panel,
                          borderRadius: BorderRadius.circular(22),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            onTap: loading ? null : choose,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 7,
                            ),
                            leading: const CircleAvatar(
                              backgroundColor: Color(0xff233957),
                              child: Icon(Icons.dns_outlined, color: mint),
                            ),
                            title: Text(
                              profile?.name ??
                                  (refreshing
                                      ? 'دریافت پروفایل‌ها…'
                                      : 'انتخاب پروفایل'),
                              overflow: TextOverflow.ellipsis,
                            ),

                            trailing: const Icon(Icons.chevron_left),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            speed(
                              'دریافت',
                              Icons.south_west_rounded,
                              status.downloadSpeed,
                              mint,
                            ),
                            const SizedBox(width: 12),
                            speed(
                              'ارسال',
                              Icons.north_east_rounded,
                              status.uploadSpeed,
                              const Color(0xff97afff),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget speed(String name, IconData icon, int rate, Color color) {
    final kb = connected ? rate / 1024 : 0.0;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(name),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              child: Text(
                kb >= 1024
                    ? '${(kb / 1024).toStringAsFixed(2)} MB/s'
                    : '${kb.toStringAsFixed(1)} KB/s',
                textDirection: TextDirection.ltr,
                style: TextStyle(color: color, fontSize: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
