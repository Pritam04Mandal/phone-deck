/// Everything in the desktop app that is special to Windows, together with app/windows/runner.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../settings.dart' show Mode;
import 'channel.dart';
import 'desk.dart';
import 'tray_view.dart';
import 'window.dart';

const _window = MethodChannel('phonedeck/window');

/// Where the service keeps its files, and the few choices that belong to the window.
class ServiceFolder {
  ServiceFolder(List<String> args)
    : folder = _after(args, '--config') ?? _standard;

  final String folder;
  static final _standard = '${Platform.environment['APPDATA']}\\phonedeck';

  static String? _after(List<String> args, String name) {
    final i = args.indexOf(name);
    return i < 0 || i + 1 >= args.length ? null : args[i + 1];
  }

  File get _file => File('$folder\\window.json');

  Map<String, dynamic> read() {
    try {
      return jsonDecode(_file.readAsStringSync()) as Map<String, dynamic>;
    } catch (_) {
      return const {}; // not there yet, or damaged
    }
  }

  void save(Map<String, dynamic> m) {
    try {
      Directory(folder).createSync(recursive: true);
      _file.writeAsStringSync(jsonEncode(m));
    } on FileSystemException {
      // The choice still holds until the window is closed.
    }
  }

  Channel get channel => SocketChannel('$folder\\control.sock');

  /// Starts the service without a window of its own. It keeps running when this app stops.
  Future<bool> start() async {
    final service = _near(['phonedeck.exe', r'build\phonedeck.exe']);
    if (service == null) return false;
    final adb = _near([
      r'platform-tools\adb.exe',
      r'tools\platform-tools\adb.exe',
    ]);
    try {
      await Process.start(
        service,
        [
          if (folder != _standard) ...['-config', folder],
          if (adb != null) ...['-adb', adb],
        ],
        workingDirectory: Platform.environment['USERPROFILE'],
        mode: ProcessStartMode.detached,
      );
      return true;
    } on ProcessException {
      return false;
    }
  }

  /// Looks next to this app, then in the folders above it, which is where a build from source has them.
  static String? _near(List<String> names) {
    var d = File(Platform.resolvedExecutable).parent;
    while (true) {
      for (final n in names) {
        final f = File('${d.path}\\$n');
        if (f.existsSync()) return f.path;
      }
      if (d.parent.path == d.path) return null;
      d = d.parent;
    }
  }
}

/// The main window.
Future<void> runWindow(List<String> args) async {
  final home = ServiceFolder(args);
  final desk = Desk(
    home.channel,
    start: home.start,
    pickFolder: (now) => _window.invokeMethod<String>('folder', now),
    login: Login(
      read: () async => await _window.invokeMethod<bool>('login') ?? false,
      write: (on) async =>
          await _window.invokeMethod<bool>('setLogin', on) ?? false,
    ),
    saved: home.read(),
    save: (m) {
      home.save(m);
      _window.invokeMethod('keep', m['keep']);
    },
  );
  _window.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'go':
        desk.go(Section.values.byName(call.arguments));
      case 'quit': // closed, and not meant to stay in the tray
        await desk.quit();
        await _window.invokeMethod('exit');
    }
  });
  AppLifecycleListener(
    onShow: () => desk.follow(true),
    onHide: () => desk.follow(false),
  );
  _window.invokeMethod('keep', desk.keep);
  runApp(
    DeskApp(
      desk,
      onTheme: (dark) => _window.invokeMethod('dark', dark),
      child: DeskView(desk),
    ),
  );
  await desk.refresh();
  if (!desk.running) unawaited(desk.startService());
  unawaited(desk.readLogin());
  // Started by Windows at sign-in, the window stays hidden until it is opened from the tray.
  desk.follow(!args.contains('--hidden'));
}

/// The small window of the tray icon. It runs in a process of its own and asks the service itself.
Future<void> runTray(List<String> args) async {
  final home = ServiceFolder(args);
  final desk = Desk(home.channel, saved: home.read());

  Future<void> show() async {
    desk.setMode(Mode.values.asNameMap()[home.read()['mode']] ?? Mode.system);
    await desk.refresh();
    await _window.invokeMethod('place', TrayView.heightFor(desk));
    desk.follow(true);
  }

  _window.setMethodCallHandler((call) async {
    switch (call.method) {
      case 'show':
        await show();
      case 'hidden':
        desk.follow(false);
    }
  });
  runApp(
    DeskApp(
      desk,
      child: TrayView(
        desk,
        onOpen: ([section]) => _window.invokeMethod('open', section?.name),
        onQuit: () async {
          await desk.quit();
          await _window.invokeMethod('exit');
        },
        onHide: () => _window.invokeMethod('hide'),
      ),
    ),
  );
  await show();
}
