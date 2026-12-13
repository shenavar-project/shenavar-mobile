/// Picking a time of day: the iOS wheel in a glass sheet, 24-hour, five-minute steps optional.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// Minutes since midnight, or null if the sheet was closed.
Future<int?> pickTime(
  BuildContext context, {
  required String title,
  required int initial,
  String? note,
  String done = 'ثبت',
}) {
  return showSheet<int>(
    context,
    (context, controller) => _TimeSheet(title: title, initial: initial, note: note, done: done, controller: controller),
  );
}

class _TimeSheet extends StatefulWidget {
  const _TimeSheet({
    required this.title,
    required this.initial,
    required this.note,
    required this.done,
    required this.controller,
  });
  final String title;
  final int initial;
  final String? note;
  final String done;
  final ScrollController controller;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late int _value = widget.initial.clamp(0, 24 * 60 - 1);

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return SheetFrame(
      title: widget.title,
      controller: widget.controller,
      footer: Btn('${widget.done} · ${clock(_value)}', primary: true, onTap: () => Navigator.of(context).pop(_value)),
      children: [
        Group(
          sheet: true,
          children: [
            SizedBox(
              height: 216,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: CupertinoTheme(
                  data: CupertinoTheme.of(context).copyWith(
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: Type.body(t, size: 22, w: FontWeight.w600),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: true,
                    initialDateTime: DateTime(2000, 1, 1, _value ~/ 60, _value % 60),
                    onDateTimeChanged: (d) {
                      HapticFeedback.selectionClick();
                      setState(() => _value = d.hour * 60 + d.minute);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        if (widget.note != null) Foot(widget.note!),
      ],
    );
  }
}
