/// «مجوزها» (About): the open-source parts the phone app is made of and their licenses. Flutter's and
/// the Dart packages' from Flutter's license registry, the Rust crates the core is built from
/// (`assets/licenses/rust.json`, `make licenses`), and the Vazirmatn font (registered by `main.dart`).
library;

import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show LicenseRegistry;
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../theme/tokens.dart';
import 'forms.dart';
import 'widgets.dart';

class _Licenses {
  _Licenses(this.packages, this.crates);

  /// Package → its license texts (a package can have several).
  final Map<String, List<String>> packages;
  final List<Map<String, dynamic>> crates;

  static Future<_Licenses> load() async {
    final packages = <String, List<String>>{};
    await for (final e in LicenseRegistry.licenses) {
      final text = e.paragraphs.map((p) => '${'  ' * p.indent.clamp(0, 8)}${p.text}').join('\n\n');
      for (final p in e.packages) {
        (packages[p] ??= []).add(text);
      }
    }
    final crates = (jsonDecode(await rootBundle.loadString('assets/licenses/rust.json')) as List)
        .cast<Map<String, dynamic>>();
    return _Licenses(Map.fromEntries(packages.entries.toList()..sort((a, b) => a.key.compareTo(b.key))), crates);
  }
}

class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key});
  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
  late final Future<_Licenses> _all = _Licenses.load();

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'مجوزها',
    children: [
      const Foot('شناور روی این نرم‌افزارهای متن‌باز ساخته شده. روی هر کدام بزن تا مجوزش را ببینی.'),
      FutureBuilder<_Licenses>(
        future: _all,
        builder: (context, snap) {
          final l = snap.data;
          if (l == null) return const Loading();
          final font = l.packages['Vazirmatn'];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Group(
                children: [
                  GRow(
                    leading: Stacked('برنامه‌ی گوشی', '${fa(l.packages.length)} بسته‌ی Flutter و Dart'),
                    chevron: true,
                    onTap: () => push(context, _Packages(l.packages)),
                  ),
                  GRow(
                    leading: Stacked('هسته‌ی محاسبه', '${fa(l.crates.length)} بسته‌ی Rust، همان هسته‌ی رایانه'),
                    chevron: true,
                    onTap: () => push(context, _Crates(l.crates)),
                  ),
                  if (font != null)
                    GRow(
                      leading: const Stacked('فونت وزیرمتن', 'SIL Open Font License 1.1'),
                      chevron: true,
                      onTap: () => _showText(context, 'Vazirmatn', font),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );
}

class _Packages extends StatelessWidget {
  const _Packages(this.packages);
  final Map<String, List<String>> packages;
  @override
  Widget build(BuildContext context) => SubPage(
    title: 'بسته‌های گوشی',
    children: [
      Group(
        children: [
          for (final e in packages.entries)
            GRow(
              dense: true,
              leading: Text(e.key, textDirection: TextDirection.ltr),
              chevron: true,
              onTap: () => _showText(context, e.key, e.value),
            ),
        ],
      ),
    ],
  );
}

class _Crates extends StatelessWidget {
  const _Crates(this.crates);
  final List<Map<String, dynamic>> crates;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return SubPage(
      title: 'بسته‌های هسته',
      children: [
        const Foot('هر بسته با مجوزی که خودش اعلام کرده. متن کامل هر مجوز در مخزن همان بسته است.'),
        Group(
          children: [
            for (final c in crates)
              GRow(
                dense: true,
                leading: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Row(
                    children: [
                      Expanded(child: Text('${c['name']} ${c['version']}', style: Type.body(t, size: 15))),
                      const SizedBox(width: 10),
                      Text('${c['license']}', style: Type.body(t, size: 13, c: t.label2)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

Future<void> _showText(BuildContext context, String title, List<String> texts) =>
    showSheet<void>(context, (context, controller) {
      final t = Tokens.of(context);
      return SheetFrame(
        title: title,
        controller: controller,
        children: [
          for (final text in texts)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(text, style: Type.body(t, size: 13, c: t.label2).copyWith(height: 1.5)),
              ),
            ),
        ],
      );
    });
