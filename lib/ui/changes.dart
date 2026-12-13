/// «تغییرات»: the phone's own CHANGELOG.md (bundled), and «تازه‌های این نسخه» once after an update
/// (asked 1405/09/17 with the phone's own versioning). The phone is versioned apart from the desktop,
/// so these are the phone's changes; the desktop's list is the desktop's.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../state/prefs.dart';
import '../theme/tokens.dart';
import '../version.dart';
import 'forms.dart';
import 'widgets.dart';

class ChangeSection {
  ChangeSection(this.title);
  final String title;
  final lines = <String>[];
}

class ChangeVersion {
  ChangeVersion(this.title, this.heading);

  /// As shown: «این نسخه» for «نسخه بعد», else the heading («0.1.0 — 1405/09/20») in Persian digits.
  final String title;

  /// The heading as written, to find a version by.
  final String heading;
  final sections = <ChangeSection>[];
}

/// The changelog's `## version`, `### section` and `- line` (a line may run on, indented).
List<ChangeVersion> parseChanges(String text) {
  final out = <ChangeVersion>[];
  var inComment = false;
  for (final raw in text.split('\n')) {
    final l = raw.trimRight();
    if (inComment) {
      if (l.contains('-->')) inComment = false;
      continue;
    }
    if (l.trimLeft().startsWith('<!--')) {
      inComment = !l.contains('-->');
      continue;
    }
    if (l.startsWith('## ')) {
      final h = l.substring(3).trim();
      out.add(ChangeVersion(h == 'نسخه بعد' ? 'این نسخه' : fa(h), h));
    } else if (l.startsWith('### ') && out.isNotEmpty) {
      out.last.sections.add(ChangeSection(l.substring(4).trim()));
    } else if (l.startsWith('- ') && out.isNotEmpty) {
      if (out.last.sections.isEmpty) out.last.sections.add(ChangeSection('تغییرات'));
      out.last.sections.last.lines.add(l.substring(2).trim());
    } else if (l.startsWith('  ') && l.trim().isNotEmpty && out.isNotEmpty && out.last.sections.isNotEmpty) {
      final lines = out.last.sections.last.lines;
      if (lines.isNotEmpty) lines.last = '${lines.last} ${l.trim()}';
    }
  }
  return out;
}

/// The released version `v`'s entry, by its heading (`0.1.0 — …`), if the changelog has one.
ChangeVersion? changesFor(List<ChangeVersion> all, String v) {
  for (final c in all) {
    final h = c.heading.replaceAllMapped(RegExp('[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}');
    if (h == v || h.startsWith('$v ') || h.contains(' $v ') || h.endsWith(' $v')) return c;
  }
  return null;
}

Future<List<ChangeVersion>> loadChanges() async => parseChanges(await rootBundle.loadString('CHANGELOG.md'));

/// The version as the phone shows it: «۰.۱.۰ (۱)».
String get versionLabel => '${fa(appVersion)} (${fa('$appBuild')})';

class ChangesPage extends StatelessWidget {
  const ChangesPage({super.key});

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'تغییرات',
    children: [
      FutureBuilder<List<ChangeVersion>>(
        future: loadChanges(),
        builder: (context, snap) {
          final all = snap.data;
          if (all == null) return const Loading();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final (i, v) in all.indexed) Entrance(index: i, child: _Version(v))],
          );
        },
      ),
    ],
  );
}

class _Version extends StatelessWidget {
  const _Version(this.v, {this.sheet = false});
  final ChangeVersion v;
  final bool sheet;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!sheet)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 2),
            child: Text(v.title, style: Type.body(t, size: 22, w: FontWeight.w800)),
          ),
        for (final s in v.sections)
          Section(
            sheet: sheet,
            cap: s.title,
            child: Group(
              sheet: sheet,
              children: [
                for (final l in s.lines)
                  GRow(dense: true, leading: Text(l, style: Type.body(t, size: 15).copyWith(height: 1.55))),
              ],
            ),
          ),
      ],
    );
  }
}

/// After an update: this version's «تازه‌ها» once. A fresh install (the intro shows instead) and a
/// version with no entry of its own only record the version.
Future<void> showWhatsNew(BuildContext context) async {
  final prefs = Prefs.instance;
  final seen = prefs.seenVersion;
  prefs.seenVersion = appVersion;
  if (seen == null || seen == appVersion || !_older(seen, appVersion)) return;
  final v = changesFor(await loadChanges(), appVersion);
  if (v == null || !context.mounted) return;
  await showSheet<void>(
    context,
    (context, controller) => SheetFrame(
      title: 'تازه‌های نسخه‌ی ${fa(appVersion)}',
      controller: controller,
      footer: Btn('باشه', primary: true, onTap: () => Navigator.of(context).pop()),
      children: [_Version(v, sheet: true)],
    ),
  );
}

/// `a` comes before `b` (dotted numbers).
bool _older(String a, String b) {
  List<int> parts(String s) => [for (final p in s.split('.')) int.tryParse(p) ?? 0];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d < 0;
  }
  return false;
}
