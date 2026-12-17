import 'dart:io';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'src/connection.dart';
import 'src/desktop/host_windows.dart';
import 'src/phone.dart';
import 'src/screens.dart';
import 'src/settings.dart';
import 'src/settings_view.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicencesView.addFonts();
  if (Platform.isWindows) return runWindow(args);
  // Read before the first frame, so the wrong theme never flashes.
  final saved = await AndroidBridge.settings();
  runApp(PhoneDeckApp(Settings(saved: saved, save: AndroidBridge.save)));
}

/// Where the small window of the tray icon starts. See app/windows/runner/tray.cpp.
@pragma('vm:entry-point')
Future<void> trayMain(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  await runTray(args);
}

class PhoneDeckApp extends StatefulWidget {
  const PhoneDeckApp(this.settings, {super.key});
  final Settings settings;

  @override
  State<PhoneDeckApp> createState() => _PhoneDeckAppState();
}

class _PhoneDeckAppState extends State<PhoneDeckApp>
    with WidgetsBindingObserver {
  final _connection = DeckConnection(SecureVault());
  late final AppLifecycleListener _life;
  bool _handlesBack = false;
  bool _awake = false;

  Settings get _settings => widget.settings;

  @override
  void initState() {
    super.initState();
    _connection.wantsLive = _settings.tiles;
    _connection.visible = true;
    _life = AppLifecycleListener(
      onShow: () => _connection.visible = true,
      onHide: () => _connection.visible = false,
    );
    WidgetsBinding.instance.addObserver(this);
    _connection.addListener(_tellAndroid);
    _settings.addListener(_tellAndroid);
    _connection.load();
    AndroidBridge.listen(_connection.receiveLink);
  }

  /// The back gesture closes a screen first, and only then leaves the app.
  @override
  Future<bool> didPopRoute() async {
    if (_settings.panel != null) {
      _settings.back();
    } else if (_connection.shown != null) {
      _connection.closeResult();
    } else {
      return false;
    }
    return true;
  }

  void _tellAndroid() {
    final handles = _settings.panel != null || _connection.shown != null;
    if (handles != _handlesBack) {
      _handlesBack = handles;
      SystemNavigator.setFrameworkHandlesBack(handles);
    }
    _connection.wantsLive = _settings.tiles;
    final awake = _settings.awake && _connection.online;
    if (awake != _awake) AndroidBridge.keepAwake(_awake = awake);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _settings.removeListener(_tellAndroid);
    _life.dispose();
    _connection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Phone Deck',
    color: DeckTheme.litDark.background,
    debugShowCheckedModeBanner: false,
    builder: (context, _) => ListenableBuilder(
      listenable: _settings,
      builder: (context, _) {
        final t = _settings.theme(MediaQuery.platformBrightnessOf(context));
        final bars = t.dark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion(
          value: SystemUiOverlayStyle(
            statusBarColor: const Color(0x00000000),
            statusBarIconBrightness: bars,
            systemNavigationBarColor: t.background,
            systemNavigationBarIconBrightness: bars,
          ),
          child: DefaultTextStyle(
            style: t.style(16),
            child: ThemeFade(theme: t, child: Home(_connection, _settings)),
          ),
        );
      },
    ),
  );
}
