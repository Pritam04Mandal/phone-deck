import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

enum Mode {
  system('System'),
  light('Light'),
  dark('Dark');

  const Mode(this.label);
  final String label;
}

/// Screens opened from the deck.
enum Panel { settings, theme, licences }

/// Choices kept on this phone, and which settings screen is open.
class Settings extends ChangeNotifier {
  Settings({Map<Object?, Object?> saved = const {}, this._save}) {
    look = Look.values.asNameMap()[saved['look']] ?? Look.lit;
    mode = Mode.values.asNameMap()[saved['mode']] ?? Mode.system;
    awake = saved['awake'] as bool? ?? true;
    Buzz.on = vibrate = saved['vibrate'] as bool? ?? true;
    tiles = saved['tiles'] as bool? ?? true;
  }

  final void Function(String name, Object value)? _save;

  late Look look;
  late Mode mode;
  late bool awake;
  late bool vibrate;
  late bool tiles;
  final _open = <Panel>[];

  Panel? get panel => _open.lastOrNull;

  DeckTheme theme(Brightness phone) => DeckTheme.pick(look, switch (mode) {
    Mode.system => phone,
    Mode.light => Brightness.light,
    Mode.dark => Brightness.dark,
  });

  void setLook(Look v) => _set('look', (look = v).name);
  void setMode(Mode v) => _set('mode', (mode = v).name);
  void setAwake(bool v) => _set('awake', awake = v);
  void setVibrate(bool v) {
    Buzz.on = v;
    _set('vibrate', vibrate = v);
  }

  void setTiles(bool v) => _set('tiles', tiles = v);

  void _set(String name, Object value) {
    _save?.call(name, value);
    notifyListeners();
  }

  void open(Panel p) {
    _open.add(p);
    notifyListeners();
  }

  void back() {
    if (_open.isEmpty) return;
    _open.removeLast();
    notifyListeners();
  }
}
