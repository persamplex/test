import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'profile.dart';

class Settings extends StatefulWidget {
  const Settings({super.key, required this.profile, required this.save});
  final Profile? profile;
  final Future<void> Function(Profile?) save;
  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> {
  final input = TextEditingController();
  String? error;
  bool busy = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> submit({bool remove = false}) async {
    final value = remove ? null : Profile.parse(input.text);
    if (!remove && value == null) {
      setState(() => error = 'لینک کانفیگ معتبر نیست.');
      return;
    }
    setState(() => busy = true);
    try {
      await widget.save(value);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'ذخیره‌سازی انجام نشد. دوباره تلاش کنید.';
        });
      }
    }
  }

  Future<void> paste() async {
    try {
      final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      if (!mounted) return;
      if (text == null || text.trim().isEmpty) {
        setState(() => error = 'متنی در کلیپ‌بورد نیست.');
        return;
      }
      input.text = text.trim();
      setState(() => error = null);
    } catch (_) {
      if (mounted) setState(() => error = 'لینک را دستی وارد کنید.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (current != null) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.dns_outlined),
              title: Text(current.host, overflow: TextOverflow.ellipsis),
              subtitle: Text(current.protocol),
              trailing: IconButton(
                tooltip: 'حذف کانفیگ',
                icon: const Icon(Icons.delete_outline),
                onPressed: busy
                    ? null
                    : () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('کانفیگ ذخیره‌شده حذف شود؟'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('انصراف'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('حذف'),
                              ),
                            ],
                          ),
                        );
                        if (ok == true && mounted) await submit(remove: true);
                      },
              ),
            ),
            const Divider(height: 40),
          ],
          Text(
            current == null ? 'افزودن کانفیگ' : 'جایگزینی کانفیگ',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text('یک لینک از سرور مورد اعتماد خود وارد کنید.'),
          const Text(
            'VLESS  ·  VMess  ·  Trojan  ·  Shadowsocks',
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.right,
          ),
          const SizedBox(height: 22),
          TextField(
            controller: input,
            textDirection: TextDirection.ltr,
            enabled: !busy,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            keyboardType: TextInputType.url,
            minLines: 4,
            maxLines: 7,
            decoration: InputDecoration(
              hintText: 'vless://…',
              hintTextDirection: TextDirection.ltr,
              errorText: error,
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: busy ? null : paste,
              icon: const Icon(Icons.content_paste_rounded),
              label: const Text('چسباندن از کلیپ‌بورد'),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: busy ? null : () => submit(),
            child: const Text('ذخیره کانفیگ'),
          ),
          const SizedBox(height: 14),
          const Text(
            'لینک روی همین دستگاه رمزگذاری و ذخیره می‌شود.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60),
          ),
        ],
      ),
    );
  }
}
