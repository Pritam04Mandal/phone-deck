import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

/// Keeps the paired computer between runs.
abstract interface class Vault {
  Future<Computer?> load();
  Future<void> save(Computer c);
  Future<void> clear();
}

/// The real vault: Android secure storage.
class SecureVault implements Vault {
  static const _name = 'computer';
  final _storage = const FlutterSecureStorage();

  @override
  Future<Computer?> load() async {
    try {
      final s = await _storage.read(key: _name);
      return s == null ? null : Computer.decode(s);
    } catch (_) {
      // Unreadable. Pairing again fixes it.
      await clear();
      return null;
    }
  }

  @override
  Future<void> save(Computer c) =>
      _storage.write(key: _name, value: c.encode());

  @override
  Future<void> clear() => _storage.delete(key: _name);
}

/// The few things that need Android code. See MainActivity.kt.
abstract final class AndroidBridge {
  static const _channel = MethodChannel('phonedeck/android');

  /// Calls [onLink] for a link that started the app and for any that arrive later.
  static Future<void> listen(void Function(String) onLink) async {
    Future<void> take() async {
      final s = await _channel.invokeMethod<String>('takeLink');
      if (s != null) onLink(s);
    }

    _channel.setMethodCallHandler((_) => take());
    await take();
  }

  static Future<void> openDeveloperSettings() =>
      _channel.invokeMethod('developerSettings');

  static Future<Map<Object?, Object?>> settings() async =>
      await _channel.invokeMethod<Map<Object?, Object?>>('settings') ??
      const {};

  static void save(String name, Object value) =>
      _channel.invokeMethod('save', {'name': name, 'value': value});

  static void keepAwake(bool on) => _channel.invokeMethod('keepAwake', on);

  static Future<UsbSteps> usbSteps() async {
    try {
      final m = await _channel.invokeMethod<Map<Object?, Object?>>('usbSteps');
      return UsbSteps(
        developer: m?['developer'] == true,
        debugging: m?['debugging'] == true,
        cable: m?['cable'] == true,
      );
    } on MissingPluginException {
      return const UsbSteps();
    }
  }
}

/// Which setup steps are already done on this phone.
class UsbSteps {
  const UsbSteps({
    this.developer = false,
    this.debugging = false,
    this.cable = false,
  });
  final bool developer, debugging, cable;
}
