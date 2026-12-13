import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart' show LicenseRegistry, LicenseEntryWithLineBreaks;
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/frames.dart';
import 'state/store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Edge to edge: the content runs under the status bar and the home indicator, as on iOS.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  Frames.bootLog();
  // The font isn't a package, so Flutter's registry doesn't know it: «مجوزها» lists it from here.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['Vazirmatn'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final store = Store()..boot();
  runApp(ShenavarApp(store: store));
}
