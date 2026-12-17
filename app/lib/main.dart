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

class _PhoneDeckAppState extends State<PhoneDeckApp> {
  final _connection = DeckConnection(SecureVault());
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _connection.visible = true;
    _life = AppLifecycleListener(
      onShow: () => _connection.visible = true,
      onHide: () => _connection.visible = false,
    );
    _connection.load();
    AndroidBridge.listen(_connection.receiveLink);
  }

  @override
  void dispose() {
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
