/// «آزمایشی» (asked 1405/09/17: "add experimental features too, just like you did for the desktop
/// app"): switches, all off by default, kept on this phone only and applied at once. Each says what
/// it changes; what one hides is moved, never changed in the data.
library;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../state/prefs.dart';
import 'forms.dart';
import 'widgets.dart';

class ExperimentsPage extends StatelessWidget {
  const ExperimentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = PrefsScope.of(context);
    return SubPage(
      title: 'آزمایشی',
      children: [
        const Foot(
          'چیزهایی که هنوز در حال امتحان‌اند. هر کدام را روشن کنی همین الان اعمال می‌شود و فقط روی همین گوشی می‌ماند.',
        ),
        for (final (i, e) in Exp.values.indexed)
          Entrance(
            index: i,
            child: Group(
              children: [
                SwitchRow(label: e.title, note: e.note, value: prefs.on(e), onChanged: (v) => prefs.set(e, v)),
              ],
            ),
          ),
      ],
    );
  }
}
