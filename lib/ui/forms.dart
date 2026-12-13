/// Form pieces the settings and request screens share: a pushed page with a large title, a
/// Jalali date picker, a stepper row, a one-line text sheet and a segmented row.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/skins.dart' show Backdrop;
import '../theme/tokens.dart';
import 'widgets.dart';

/// A pushed page: the back button, a large title, then sections that come in one by one.
class SubPage extends StatelessWidget {
  const SubPage({super.key, required this.title, required this.children, this.trailing, this.footer});
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  /// Pinned under the list (a sticky save bar).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return CupertinoPageScaffold(
      backgroundColor: t.bg,
      child: Stack(
        children: [
          const Positioned.fill(child: Backdrop()),
          ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.fromLTRB(16, top + 52, 16, bottom + (footer == null ? 40 : 120)),
            children: [
              Entrance(
                index: 0,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(title, style: Type.largeTitle(t)),
                ),
              ),
              for (var i = 0; i < children.length; i++) ...[
                const SizedBox(height: 22),
                Entrance(index: i + 1, child: children[i]),
              ],
            ],
          ),
          Positioned(top: 0, left: 0, right: 0, child: EdgeBlur(top: true, height: top + 30)),
          Positioned(
            top: top + 6,
            right: 16,
            child: GlassButton(
              label: 'برگشت',
              onTap: () => Navigator.of(context).maybePop(),
              child: const Icon(CupertinoIcons.chevron_right, size: 20),
            ),
          ),
          if (trailing != null) Positioned(top: top + 6, left: 16, child: trailing!),
          if (footer != null) Positioned(left: 16, right: 16, bottom: bottom + 16, child: footer!),
        ],
      ),
    );
  }
}

/// Pushes a page the iOS way, with the store above it.
void push(BuildContext context, Widget page) {
  final store = AppScope.read(context);
  Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => AppScope(store: store, child: page),
    ),
  );
}

/// A row with a value between − and + (minutes, days): 44 pt buttons, the value read aloud.
class StepperRow extends StatelessWidget {
  const StepperRow({
    super.key,
    required this.label,
    required this.value,
    required this.text,
    required this.onChanged,
    this.min = 0,
    this.max = 99,
    this.step = 1,
    this.note,
  });
  final String label;
  final String? note;
  final int value, min, max, step;
  final String text;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    Widget b(IconData icon, int to, String name) => Pressable(
      onTap: to < min || to > max
          ? null
          : () {
              HapticFeedback.selectionClick();
              onChanged(to);
            },
      semantics: name,
      builder: (context, p) => AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: to < min || to > max ? .35 : 1,
        child: Container(
          width: 44,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Color.lerp(t.fill2, t.fill, p), borderRadius: BorderRadius.circular(17)),
          child: Icon(icon, size: 16, color: t.label),
        ),
      ),
    );
    return GRow(
      leading: Stacked(label, note),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          b(CupertinoIcons.plus, value + step, 'بیشتر'),
          SizedBox(
            width: 64,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: .8, end: 1.0).animate(a), child: c),
              ),
              child: Text(
                text,
                key: ValueKey(text),
                textAlign: TextAlign.center,
                style: Type.body(t, w: FontWeight.w600),
              ),
            ),
          ),
          b(CupertinoIcons.minus, value - step, 'کمتر'),
        ],
      ),
    );
  }
}

/// A row with a sliding segmented control under its label.
class SegRow<T extends Object> extends StatelessWidget {
  const SegRow({super.key, required this.value, required this.choices, required this.onChanged, this.label});
  final String? label;
  final T value;
  final Map<T, String> choices;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null) Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(label!)),
          CupertinoSlidingSegmentedControl<T>(
            groupValue: value,
            onValueChanged: (v) {
              if (v != null && v != value) {
                HapticFeedback.selectionClick();
                onChanged(v);
              }
            },
            children: {
              for (final e in choices.entries)
                e.key: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                  child: Text(e.value, style: Type.body(t, size: 14, w: FontWeight.w600)),
                ),
            },
          ),
        ],
      ),
    );
  }
}

/// A switch row: the label (and a note), the switch at the end.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.label, required this.value, required this.onChanged, this.note});
  final String label;
  final String? note;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => GRow(
    leading: Stacked(label, note),
    trailing: Toggle(value: value, onChanged: onChanged, label: label),
  );
}

/// One line of text in a sheet (a reason, an address): «ذخیره» answers it, closing drops it.
Future<String?> editText(
  BuildContext context, {
  required String title,
  required String initial,
  String? placeholder,
  String? note,
  int maxLength = 100,
  bool ltr = false,
}) => showSheet<String>(
  context,
  (context, controller) => _TextSheet(
    title: title,
    initial: initial,
    placeholder: placeholder,
    note: note,
    maxLength: maxLength,
    ltr: ltr,
    controller: controller,
  ),
);

class _TextSheet extends StatefulWidget {
  const _TextSheet({
    required this.title,
    required this.initial,
    required this.placeholder,
    required this.note,
    required this.maxLength,
    required this.ltr,
    required this.controller,
  });
  final String title, initial;
  final String? placeholder, note;
  final int maxLength;
  final bool ltr;
  final ScrollController controller;
  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return SheetFrame(
      title: widget.title,
      controller: widget.controller,
      footer: Btn('ذخیره', primary: true, onTap: () => Navigator.of(context).pop(_text.text.trim())),
      children: [
        Group(
          sheet: true,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: CupertinoTextField(
                controller: _text,
                autofocus: true,
                maxLength: widget.maxLength,
                placeholder: widget.placeholder,
                textDirection: widget.ltr ? TextDirection.ltr : null,
                keyboardType: widget.ltr ? TextInputType.url : TextInputType.text,
                autocorrect: !widget.ltr,
                decoration: null,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                style: Type.body(t),
                placeholderStyle: Type.body(t, c: t.label3),
                clearButtonMode: OverlayVisibilityMode.editing,
                onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
              ),
            ),
          ],
        ),
        if (widget.note != null) Foot(widget.note!),
      ],
    );
  }
}

/// A Jalali date from three wheels (day, month, year), the month's length from the core.
Future<JDate?> pickDate(
  BuildContext context, {
  required String title,
  required JDate initial,
  String done = 'انتخاب',
  String? note,
}) => showSheet<JDate>(
  context,
  (context, controller) => _DateSheet(title: title, initial: initial, done: done, note: note, controller: controller),
);

class _DateSheet extends StatefulWidget {
  const _DateSheet({
    required this.title,
    required this.initial,
    required this.done,
    required this.note,
    required this.controller,
  });
  final String title, done;
  final String? note;
  final JDate initial;
  final ScrollController controller;
  @override
  State<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends State<_DateSheet> {
  late int _y = widget.initial.year, _m = widget.initial.month, _d = widget.initial.day;
  int _len = 31;
  late final _years = [for (var y = widget.initial.year - 1; y <= widget.initial.year + 1; y++) y];
  late final _day = FixedExtentScrollController(initialItem: _d - 1);

  @override
  void initState() {
    super.initState();
    _length();
  }

  @override
  void dispose() {
    _day.dispose();
    super.dispose();
  }

  Future<void> _length() async {
    try {
      final n = (await AppScope.read(context).api.call('month_len', {'year': _y, 'month': _m}) as num).toInt();
      if (!mounted) return;
      setState(() {
        _len = n;
        if (_d > n) _d = n;
      });
    } on ApiError {
      // Keep the wheel as it is.
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final picked = JDate(_y, _m, _d);
    Widget wheel(
      int count,
      int initial,
      String Function(int) label,
      ValueChanged<int> on, {
      FixedExtentScrollController? c,
    }) => Expanded(
      child: CupertinoPicker(
        itemExtent: 40,
        scrollController: c ?? FixedExtentScrollController(initialItem: initial),
        onSelectedItemChanged: (i) {
          HapticFeedback.selectionClick();
          on(i);
        },
        children: [
          for (var i = 0; i < count; i++)
            Center(
              child: Text(label(i), style: Type.body(t, size: 20, w: FontWeight.w600)),
            ),
        ],
      ),
    );
    return SheetFrame(
      title: widget.title,
      controller: widget.controller,
      footer: Btn(
        '${widget.done} · ${fa(picked.day)} ${monthName(picked.month)}',
        primary: true,
        onTap: () => Navigator.of(context).pop(picked),
      ),
      children: [
        Group(
          sheet: true,
          children: [
            SizedBox(
              height: 216,
              child: Row(
                children: [
                  wheel(_len, _d - 1, (i) => fa(i + 1), (i) => setState(() => _d = i + 1), c: _day),
                  wheel(12, _m - 1, (i) => monthName(i + 1), (i) {
                    setState(() => _m = i + 1);
                    _length();
                  }),
                  wheel(_years.length, _years.indexOf(_y), (i) => fa(_years[i]), (i) {
                    setState(() => _y = _years[i]);
                    _length();
                  }),
                ],
              ),
            ),
          ],
        ),
        if (widget.note != null) Foot(widget.note!),
      ],
    );
  }
}

/// A question with a destructive answer, as an iOS action sheet: the action, then «انصراف».
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  String? message,
  required String action,
  bool destructive = true,
}) async {
  final ok = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      title: Text(title),
      message: message == null ? null : Text(message),
      actions: [
        CupertinoActionSheetAction(
          isDestructiveAction: destructive,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(action),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('انصراف'),
      ),
    ),
  );
  return ok == true;
}

/// A short line at the foot of the screen, then gone (the shell shows `Store.toast`).
void say(BuildContext context, String text) => AppScope.read(context).toast.value = text;

/// Minutes as «۷:۳۰» or «+۳:۳۰» for an offset.
String offsetText(int minutes) => '${minutes < 0 ? '−' : '+'}${span(minutes)}';
