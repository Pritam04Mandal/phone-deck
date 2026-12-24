import 'dart:async';
import 'dart:math';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import '../settings.dart' show Mode;
import 'channel.dart';
import 'config.dart';

enum Section {
  buttons('Buttons', 'window'),
  templates('Templates', 'box'),
  phones('Phones', 'phone'),
  activity('Activity', 'lines'),
  settings('Settings', 'settings');

  const Section(this.label, this.icon);
  final String label;
  final String icon;
}

typedef Phone = ({String id, String name, DateTime paired, bool connected});
typedef Plugged = ({String serial, String name, bool ready, bool paired});
typedef Template = ({String title, String about, List<PageSpec> pages});

/// One press in the activity list.
class Entry {
  Entry(Map<String, dynamic> m)
    : time = DateTime.parse(m['time']).toLocal(),
      phone = m['phone'] ?? '',
      button = m['button'] ?? '',
      id = m['id'] ?? '',
      ok = m['ok'] ?? false,
      ms = m['ms'] ?? 0,
      line = m['line'] ?? '',
      output = m['output'] ?? '';

  final DateTime time;
  final String phone, button, id, line, output;
  final bool ok;
  final int ms;
}

/// What the service last said.
class DeskState {
  DeskState(Map<String, dynamic> m)
    : version = m['version'] ?? '',
      system = System.values.asNameMap()[m['system']] ?? System.windows,
      host = m['host'] ?? '',
      paused = m['paused'] ?? false,
      claude = m['claude'] ?? '',
      shots = m['shots'] ?? '',
      adb = m['adb'] ?? false,
      problem = m['problem'] ?? '',
      phones = [
        for (final p in m['phones'] ?? const [])
          (
            id: p['id'],
            name: p['name'],
            paired: DateTime.parse(p['paired']).toLocal(),
            connected: p['connected'],
          ),
      ],
      plugged = [
        for (final p in m['plugged'] ?? const [])
          (
            serial: p['serial'],
            name: p['name'],
            ready: p['ready'],
            paired: p['paired'],
          ),
      ],
      config = m['config'] == null ? null : Edit.from(m['config']);

  final String version, host, problem;
  final String claude; // on, off, or empty when Claude Code is not here
  final String shots; // the folder for screenshots
  final System system;
  final bool paused, adb;
  final List<Phone> phones;
  final List<Plugged> plugged;
  final Edit? config;

  List<Phone> get connected => [
    for (final p in phones)
      if (p.connected) p,
  ];
}

/// Everything the window shows, and every change it can ask for.
class Desk extends ChangeNotifier {
  Desk(
    this.channel, {
    this.start,
    this.save,
    this.pickFolder,
    this.login,
    Map<String, dynamic> saved = const {},
  }) {
    mode = Mode.values.asNameMap()[saved['mode']] ?? Mode.system;
    keep = saved['keep'] as bool? ?? true;
  }

  final Channel channel;
  final Future<bool> Function()? start; // starts the service, if it was found
  final void Function(Map<String, dynamic>)? save;
  final Future<String?> Function(String now)? pickFolder; // asks the person
  final Login?
  login; // whether Windows starts the app at sign-in, where that can be changed

  late Mode mode; // light or dark, for this window
  late bool keep; // in the tray when the window closes
  bool? atLogin; // null until known, or where it cannot be changed
  Look look = Look.lit; // of the preview

  DeskState? state;
  bool running = true;
  bool starting = false;
  Section section = Section.buttons;

  int page = 0;
  String? chosen; // a button id
  System system = System.all; // whose action is being changed
  final _drafts = <String, Spec>{};
  Spec? fresh; // a new button that was never saved
  int _freshPage = 0;

  List<Template> templates = const [];
  List<Entry> activity = const [];
  bool failedOnly = false;
  Entry? entry;

  String? pairing; // what to do now, while a phone is being paired
  String? pairingWith; // its serial
  ({String text, bool ok})? toast;
  Timer? _timer, _toast;
  Future<void>? _asking;
  bool _gone = false;

  @override
  void dispose() {
    _gone = true;
    _timer?.cancel();
    _toast?.cancel();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_gone) super.notifyListeners();
  }

  /// Keeps the window up to date while it can be seen.
  void follow(bool on) {
    _timer?.cancel();
    if (!on) return;
    refresh();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_asking == null) refresh();
    });
  }

  /// Waits for a question that is already on its way, because its answer may be older than a change.
  Future<void> refresh() async {
    while (_asking != null) {
      await _asking;
    }
    await (_asking = _refresh().whenComplete(() => _asking = null));
  }

  Future<void> _refresh() async {
    try {
      final first = state == null;
      state = DeskState(await channel.ask('state'));
      running = true;
      starting = false;
      if (templates.isEmpty) {
        templates = [
          for (final t in await channel.ask('templates') ?? const [])
            (
              title: t['title'],
              about: t['about'],
              pages: [for (final p in t['pages']) PageSpec.from(p)],
            ),
        ];
      }
      if (section == Section.activity) await _readActivity();
      if (first) {
        if (state!.phones.isEmpty) section = Section.phones;
        choosePage(0);
      }
      _tidy();
    } on NotRunning {
      running = false;
    } on Refusal catch (e) {
      say(e.message, ok: false);
    }
    notifyListeners();
  }

  Future<void> _readActivity() async {
    activity = [
      for (final e in await channel.ask('activity') ?? const []) Entry(e),
    ];
    final was = entry;
    entry =
        activity.where((e) => e.time == was?.time).firstOrNull ??
        shownActivity.firstOrNull;
  }

  Future<void> startService() async {
    starting = true;
    notifyListeners();
    if (!await (start?.call() ?? Future.value(false))) {
      starting = false;
      return say('The service was not found next to this app', ok: false);
    }
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      await refresh();
      if (running) return;
    }
    starting = false;
    say('The service did not start', ok: false);
  }

  void say(String text, {bool ok = true}) {
    toast = (text: text, ok: ok);
    _toast?.cancel();
    _toast = Timer(const Duration(seconds: 5), () {
      toast = null;
      notifyListeners();
    });
    notifyListeners();
  }

  /// Asks for one change. A refusal is shown, and false is returned.
  Future<bool> _do(Future<void> Function() f) async {
    try {
      await f();
      await refresh();
      return true;
    } on Refusal catch (e) {
      say(e.message, ok: false);
    } on NotRunning {
      running = false;
      notifyListeners();
    }
    return false;
  }

  /// Changes the newest config, so a button moved on the phone meanwhile is not lost.
  Future<bool> _change(void Function(Edit c) f) => _do(() async {
    final c = DeskState(await channel.ask('state')).config;
    if (c == null) throw const Refusal('config.json has a mistake in it');
    f(c);
    await channel.ask('save', body: c.toJson());
  });

  void go(Section s) {
    section = s;
    notifyListeners();
    if (s == Section.activity) refresh();
    if (s == Section.settings) readLogin(); // it may have been changed in Task Manager
  }

  // Window settings

  void setMode(Mode v) => _keep(() => mode = v);
  void setKeep(bool v) => _keep(() => keep = v);
  void setLook(Look v) {
    look = v;
    notifyListeners();
  }

  Future<void> readLogin() async {
    try {
      atLogin = await login?.read();
    } on Exception {
      atLogin = null;
    }
    notifyListeners();
  }

  Future<void> setLogin(bool on) async {
    var done = false;
    try {
      done = await login?.write(on) ?? false;
    } on Exception {
      done = false;
    }
    if (!done) say('Windows did not allow this change', ok: false);
    await readLogin();
  }

  void _keep(VoidCallback f) {
    f();
    save?.call({'mode': mode.name, 'keep': keep});
    notifyListeners();
  }

  // Buttons

  List<PageSpec> get pages => state?.config?.pages ?? const [];

  /// The buttons of the open page, with unsaved changes.
  List<Spec> get buttons => [
    if (page < pages.length)
      for (final b in pages[page].buttons) _drafts[b.id] ?? b,
    if (fresh case final f? when _freshPage == page) f,
  ];

  Spec? get button => buttons.where((b) => b.id == chosen).firstOrNull;

  bool get unsaved =>
      chosen != null && (fresh?.id == chosen || _drafts.containsKey(chosen));

  /// The saved button, also for the activity list.
  Spec? find(String id) {
    for (final p in pages) {
      for (final b in p.buttons) {
        if (b.id == id) return b;
      }
    }
    return null;
  }

  void _tidy() {
    _drafts.removeWhere((id, _) => find(id) == null);
    if (page >= pages.length) page = max(0, pages.length - 1);
    if (button == null) choose(buttons.firstOrNull?.id);
  }

  void choosePage(int i) {
    page = i;
    choose(buttons.firstOrNull?.id);
  }

  void choose(String? id) {
    chosen = id;
    final acts = button?.acts ?? const {};
    final here = state?.system ?? System.all;
    system = acts.isEmpty || acts.containsKey(System.all)
        ? System.all
        : acts.containsKey(here)
        ? here
        : acts.keys.first;
    notifyListeners();
  }

  void chooseSystem(System v) {
    system = v;
    notifyListeners();
  }

  /// What the boxes show: the system's own action, or the one for all.
  Act get act =>
      button?.acts[system] ??
      button?.acts[System.all] ??
      const Act(Kind.open, '');

  void change(Spec Function(Spec b) f) {
    final b = button;
    if (b == null) return;
    final next = f(b);
    if (b.id == fresh?.id) {
      fresh = next;
    } else if (find(b.id)!.same(next)) {
      _drafts.remove(b.id);
    } else {
      _drafts[b.id] = next;
    }
    notifyListeners();
  }

  void changeAct(Act a) => change(
    (b) => b.but(
      acts: {...b.acts, system: a},
      // The icon of a new button follows what it does, until another one is chosen.
      icon: b.id == fresh?.id && b.icon == act.kind.icon ? a.kind.icon : null,
    ),
  );

  void changeKind(Kind k) {
    if (k != act.kind) {
      changeAct(Act(k, k.choices?.keys.first ?? ''));
    }
  }

  void addButton() {
    _freshPage = page;
    fresh = Spec(
      id: _newId(),
      label: 'New button',
      icon: Kind.open.icon,
      color: 'blue',
    );
    choose(fresh!.id);
  }

  Future<void> saveButton() async {
    final b = button;
    if (b == null) return;
    if (b.acts.values.every((a) => a.empty)) {
      return say('Say what the button does first', ok: false);
    }
    final isNew = b.id == fresh?.id, at = page;
    final done = await _change((c) {
      if (at >= c.pages.length) throw const Refusal('That page is gone');
      if (isNew) return c.pages[at].buttons.add(b);
      for (final p in c.pages) {
        final i = p.buttons.indexWhere((x) => x.id == b.id);
        if (i >= 0) p.buttons[i] = b;
      }
    });
    if (!done) return;
    if (isNew) fresh = null;
    if (_drafts[b.id] case final d? when d.same(b)) _drafts.remove(b.id);
    say('Saved ${b.label}');
  }

  Future<void> deleteButton() async {
    final b = button;
    if (b == null) return;
    if (b.id == fresh?.id) {
      fresh = null;
      return choose(buttons.firstOrNull?.id);
    }
    final done = await _change((c) {
      for (final p in c.pages) {
        p.buttons.removeWhere((x) => x.id == b.id);
      }
    });
    if (done) say('Deleted ${b.label}');
  }

  /// Puts the buttons of the open page in a new order, straight away.
  Future<void> move(List<String> ids) {
    final at = page;
    return _change((c) {
      if (at >= c.pages.length) throw const Refusal('That page is gone');
      final place = {for (final (i, id) in ids.indexed) id: i};
      c.pages[at].buttons.sort(
        (a, b) => (place[a.id] ?? 99).compareTo(place[b.id] ?? 99),
      );
    });
  }

  /// Runs what the button does now, saved or not.
  Future<void> tryButton() async {
    final a = button?.on(state!.system);
    if (a == null) return;
    await _do(() async {
      final r = await channel.ask('try', body: a.toJson());
      final line = r['line'] as String;
      say(line.isEmpty ? 'It worked' : line, ok: r['ok']);
    });
  }

  // Pages

  Future<void> addPages(List<PageSpec> add) async {
    final at = pages.length;
    final done = await _change(
      (c) => c.pages.addAll([
        for (final p in add)
          PageSpec(p.name, [for (final b in p.buttons) b.but(id: _newId())]),
      ]),
    );
    if (!done) return;
    section = Section.buttons;
    choosePage(at);
    say('Added ${add.map((p) => p.name).join(' and ')}');
  }

  Future<void> renamePage(String name) async {
    final at = page;
    if (at >= pages.length || name.trim() == pages[at].name) return;
    await _change((c) => c.pages[at] = c.pages[at].but(name: name));
  }

  /// One page always stays on the phone, so the last one can be neither hidden nor deleted.
  bool get canLeave =>
      page < pages.length &&
      (pages[page].hidden || pages.where((p) => !p.hidden).length > 1);

  Future<void> hidePage(bool hidden) async {
    final at = page, name = pages[at].name;
    if (await _change((c) => c.pages[at] = c.pages[at].but(hidden: hidden))) {
      say(hidden ? '$name is hidden on the phone' : '$name is on the phone');
    }
  }

  /// What the open page does with containers, or null.
  Boxes? get boxes => Boxes.of(buttons);

  Future<void> changeBoxes({String? engine, String? name}) async {
    final was = boxes, at = page;
    if (was == null) return;
    if (name != null && (name.trim().isEmpty || name.trim() == was.name)) {
      return;
    }
    Spec to(Spec b) => was.change(b, engine: engine, name: name?.trim());
    final ids = {for (final b in buttons) b.id};
    final done = await _change((c) {
      if (at >= c.pages.length) throw const Refusal('That page is gone');
      c.pages[at] = c.pages[at].but(
        buttons: [for (final b in c.pages[at].buttons) to(b)],
      );
    });
    if (!done) return;
    _drafts.updateAll((id, b) => ids.contains(id) ? to(b) : b);
    notifyListeners();
  }

  Future<void> deletePage() async {
    final at = page, name = pages[at].name;
    if (_freshPage == at) fresh = null;
    final done = await _change((c) => c.pages.removeAt(at));
    if (!done) return;
    choosePage(min(at, max(0, pages.length - 1)));
    say('Deleted $name');
  }

  // Phones

  Future<void> pair(String serial) async {
    if (pairing != null) return;
    pairing = 'Getting the phone ready';
    pairingWith = serial;
    notifyListeners();
    try {
      await for (final r in channel.call('pair', arg: serial)) {
        pairing = r['text'] as String? ?? pairing;
        notifyListeners();
      }
      say(pairing!);
    } on Refusal catch (e) {
      say(e.message, ok: false);
    } on NotRunning {
      running = false;
    }
    pairing = pairingWith = null;
    await refresh();
  }

  Future<void> remove(Phone p) async {
    if (await _do(() => channel.ask('remove', arg: p.id))) {
      say('Removed ${p.name}. It can no longer press buttons');
    }
  }

  Future<void> removeAll() async {
    if (await _do(() => channel.ask('remove-all'))) say('No phone is paired');
  }

  Future<void> pause(bool on) =>
      _do(() => channel.ask('pause', arg: on ? 'on' : 'off'));

  // Activity

  List<Entry> get shownActivity => [
    for (final e in activity)
      if (!failedOnly || !e.ok) e,
  ];

  void showFailed(bool v) {
    failedOnly = v;
    if (entry == null || v && entry!.ok) entry = shownActivity.firstOrNull;
    notifyListeners();
  }

  void showEntry(Entry e) {
    entry = e;
    notifyListeners();
  }

  void editEntry() {
    final id = entry?.id;
    final at = pages.indexWhere((p) => p.buttons.any((b) => b.id == id));
    if (at < 0) return;
    section = Section.buttons;
    page = at;
    choose(id);
  }

  Future<void> clearActivity() => _do(() => channel.ask('clear-activity'));

  // Settings

  Future<void> rename(String name) async {
    final n = name.trim();
    if (n == state?.config?.name || n == state?.host) return;
    await _change((c) => c.name = n);
  }

  Future<void> pauseWhenLocked(bool v) => _change((c) => c.workWhenLocked = !v);

  Future<void> setShots(String folder) async {
    final f = folder.trim();
    if (f == state?.shots) return;
    await _change((c) => c.screenshots = f);
  }

  Future<void> chooseShots() async {
    final f = await pickFolder?.call(state?.shots ?? '');
    if (f != null) await setShots(f);
  }

  /// Buttons that take a screenshot by pressing a hotkey, so Windows decides where it goes.
  Iterable<Spec> get hotkeyShots => [
    for (final p in pages)
      for (final b in p.buttons)
        if (_takesShot(b.on(System.windows))) b,
  ];

  static bool _takesShot(Act? a) =>
      a?.kind == Kind.hotkey &&
      (a!.value.toLowerCase().contains('printscreen') ||
          a.value.toLowerCase().replaceAll(' ', '') == 'win+shift+s');

  Future<void> convertShots() async {
    final ids = {for (final b in hotkeyShots) b.id};
    const shot = Act(Kind.screenshot, 'screen');
    Spec to(Spec b) =>
        ids.contains(b.id) ? b.but(acts: {...b.acts, System.windows: shot}) : b;
    final done = await _change(
      (c) => c.pages = [
        for (final p in c.pages)
          p.but(buttons: [for (final b in p.buttons) to(b)]),
      ],
    );
    if (!done) return;
    _drafts.updateAll((_, b) => to(b));
    say('Changed. They now save to your folder and copy');
  }

  Future<void> setClaude(bool on) async {
    if (!await _do(() => channel.ask('claude', arg: on ? 'on' : 'off'))) return;
    say(
      on
          ? 'Your phone shows a popup when Claude Code finishes'
          : 'Claude Code no longer tells your phone',
    );
  }

  Future<void> setContainers(String engine) async {
    if (!await _change((c) => c.containers = engine)) return;
    templates = const []; // the Containers template follows the choice
    await refresh();
  }

  /// Stops the service.
  Future<void> quit() async {
    try {
      await channel.ask('quit');
    } catch (_) {
      // It was not running.
    }
  }

  static final _random = Random.secure();
  static String _newId() =>
      'b${_random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0')}';
}

/// Starting the app when the person signs in to the computer.
class Login {
  const Login({required this.read, required this.write});

  final Future<bool> Function() read;

  /// True when it worked.
  final Future<bool> Function(bool on) write;
}
