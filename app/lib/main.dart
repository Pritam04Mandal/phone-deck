import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'src/connection.dart';
import 'src/phone.dart';
import 'src/screens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Lit.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const PhoneDeckApp());
}

class PhoneDeckApp extends StatefulWidget {
  const PhoneDeckApp({super.key});

  @override
  State<PhoneDeckApp> createState() => _PhoneDeckAppState();
}

class _PhoneDeckAppState extends State<PhoneDeckApp>
    with WidgetsBindingObserver {
  final _connection = DeckConnection(SecureVault());
  late final AppLifecycleListener _life;
  bool _handlesBack = false;

  @override
  void initState() {
    super.initState();
    _connection.visible = true;
    _life = AppLifecycleListener(
      onShow: () => _connection.visible = true,
      onHide: () => _connection.visible = false,
    );
    WidgetsBinding.instance.addObserver(this);
    _connection.addListener(_tellAndroidAboutBack);
    _connection.load();
    AndroidBridge.listen(_connection.receiveLink);
  }

  /// The back gesture closes a result first, and only then leaves the app.
  @override
  Future<bool> didPopRoute() async {
    if (_connection.shown == null) return false;
    _connection.closeResult();
    return true;
  }

  void _tellAndroidAboutBack() {
    final handles = _connection.shown != null;
    if (handles == _handlesBack) return;
    _handlesBack = handles;
    SystemNavigator.setFrameworkHandlesBack(handles);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _life.dispose();
    _connection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Phone Deck',
    color: Lit.background,
    debugShowCheckedModeBanner: false,
    textStyle: Lit.style(16),
    builder: (_, _) => Home(_connection),
  );
}
