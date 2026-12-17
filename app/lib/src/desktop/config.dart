/// The buttons as config.json holds them, with what each one does.
library;

enum Kind {
  open('Open an app', 'App', 'window', 'chrome'),
  url('Open a website', 'Address', 'globe', 'https://www.google.com'),
  hotkey('Press a hotkey', 'Hotkey', 'square', 'ctrl+shift+s'),
  run('Run a command', 'Command', 'terminal', 'git pull'),
  media('Control media', 'Control', 'play', ''),
  screenshot('Take a screenshot', 'Picture of', 'screenshot', '');

  const Kind(this.label, this.field, this.icon, this.example);
  final String label;
  final String field; // the name of the box below
  final String icon; // what a new button starts with
  final String example;

  /// For the kinds where the value is chosen from a list.
  Map<String, String>? get choices => switch (this) {
    media => mediaControls,
    screenshot => screenshots,
    _ => null,
  };
}

const mediaControls = {
  'playpause': 'Play or pause',
  'next': 'Next',
  'previous': 'Previous',
  'volumeup': 'Volume up',
  'volumedown': 'Volume down',
  'mute': 'Mute sound',
  'micmute': 'Mute microphone',
};

const screenshots = {
  'screen': 'The screen in use',
  'all': 'Every screen',
  'window': 'The window in front',
};

/// The programs that run containers. Both understand the same commands.
const engines = {'podman': 'Podman', 'docker': 'Docker'};

enum System {
  all('All', 'action'),
  windows('Windows', 'windows'),
  mac('Mac', 'mac'),
  linux('Linux', 'linux');

  const System(this.label, this.key);
  final String label;
  final String key; // in config.json
}

/// One thing a button does.
class Act {
  const Act(this.kind, this.value, [this.dir = '']);
  final Kind kind;
  final String value; // as it is typed in the window
  final String dir;

  bool get empty => value.trim().isEmpty;

  /// A short description, for the activity list.
  String get summary => switch (kind) {
    Kind.open => 'Opened $value',
    Kind.media => mediaControls[value] ?? value,
    Kind.screenshot => screenshots[value] ?? value,
    _ => value,
  };

  Act but({Kind? kind, String? value, String? dir}) =>
      Act(kind ?? this.kind, value ?? this.value, dir ?? this.dir);

  static Act? from(Map<String, dynamic>? m) {
    if (m == null) return null;
    final dir = m['dir'] as String? ?? '';
    for (final k in Kind.values) {
      final v = m[k.name];
      if (v is List) return Act(k, joinWords(v.cast<String>()), dir);
      if (v is String) return Act(k, v, dir);
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    final v = value.trim();
    final runs = kind == Kind.open || kind == Kind.run;
    return {
      kind.name: switch (kind) {
        Kind.open || Kind.run => splitWords(v),
        Kind.url when !v.contains('://') => 'https://$v',
        _ => v,
      },
      if (runs && dir.trim().isNotEmpty) 'dir': dir.trim(),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is Act &&
      other.kind == kind &&
      other.value == value &&
      other.dir == dir;
  @override
  int get hashCode => Object.hash(kind, value, dir);
}

/// A button, with a separate action for each system that needs one.
class Spec {
  const Spec({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    this.confirm = false,
    this.acts = const {},
  });

  final String id, label, icon, color;
  final bool confirm;
  final Map<System, Act> acts;

  /// What it does on [here], or null if it is not meant for it.
  Act? on(System here) {
    final own = acts[here];
    if (own != null && !own.empty) return own;
    final all = acts[System.all];
    return all == null || all.empty ? null : all;
  }

  Spec but({
    String? id,
    String? label,
    String? icon,
    String? color,
    bool? confirm,
    Map<System, Act>? acts,
  }) => Spec(
    id: id ?? this.id,
    label: label ?? this.label,
    icon: icon ?? this.icon,
    color: color ?? this.color,
    confirm: confirm ?? this.confirm,
    acts: acts ?? this.acts,
  );

  static Spec from(Map<String, dynamic> m) => Spec(
    id: m['id'],
    label: m['label'] ?? '',
    icon: m['icon'] ?? '',
    color: m['color'] ?? '',
    confirm: m['confirm'] ?? false,
    acts: {for (final s in System.values) s: ?Act.from(m[s.key])},
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label.trim(),
    'icon': icon,
    'color': color,
    if (confirm) 'confirm': true,
    for (final MapEntry(key: s, value: a) in acts.entries)
      if (!a.empty) s.key: a.toJson(),
  };

  bool same(Spec o) =>
      o.label == label &&
      o.icon == icon &&
      o.color == color &&
      o.confirm == confirm &&
      System.values.every((s) => o.acts[s] == acts[s]);
}

class PageSpec {
  const PageSpec(this.name, this.buttons, {this.hidden = false});
  final String name;
  final List<Spec> buttons;
  final bool hidden; // kept here, but not on the phones

  PageSpec but({String? name, List<Spec>? buttons, bool? hidden}) => PageSpec(
    name ?? this.name,
    buttons ?? this.buttons,
    hidden: hidden ?? this.hidden,
  );

  static PageSpec from(Map<String, dynamic> m) => PageSpec(m['name'] ?? '', [
    for (final b in m['buttons'] ?? const []) Spec.from(b),
  ], hidden: m['hidden'] ?? false);

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    if (hidden) 'hidden': true,
    'buttons': [for (final b in buttons) b.toJson()],
  };
}

/// Everything in config.json that this window changes.
class Edit {
  Edit(
    this.revision,
    this.name,
    this.pages,
    this.workWhenLocked,
    this.screenshots,
    this.containers,
  );
  final String revision;
  String name;
  List<PageSpec> pages;
  bool workWhenLocked;
  String screenshots; // the folder, or empty for the usual one
  String containers; // podman, docker, or empty for whichever answers

  static Edit from(Map<String, dynamic> m) => Edit(
    m['revision'],
    m['name'] ?? '',
    [for (final p in m['pages'] ?? const []) PageSpec.from(p)],
    m['workWhenLocked'] ?? false,
    m['screenshots'] ?? '',
    m['containers'] ?? '',
  );

  Map<String, dynamic> toJson() => {
    'revision': revision,
    'name': name,
    'pages': [for (final p in pages) p.toJson()],
    'workWhenLocked': workWhenLocked,
    'screenshots': screenshots,
    'containers': containers,
  };
}

/// What the buttons of a page do with containers.
class Boxes {
  const Boxes(this.engine, this.name);
  final String engine;
  final String name; // empty when no button is about one container

  static const _aboutOne = {'start', 'stop', 'restart', 'logs'};

  static Boxes? of(Iterable<Spec> buttons) {
    final commands = [
      for (final b in buttons)
        for (final a in b.acts.values) ?_words(a),
    ];
    // One button is easier to change by itself.
    if (commands.length < 2) return null;
    final names = commands.map(_target).whereType<String>();
    return Boxes(commands.first.first, names.firstOrNull ?? '');
  }

  static List<String>? _words(Act a) {
    if (a.kind != Kind.run) return null;
    final w = splitWords(a.value);
    return w.isNotEmpty && engines.containsKey(w.first) ? w : null;
  }

  static String? _target(List<String> w) =>
      w.length > 2 && _aboutOne.contains(w[1]) && !w.last.startsWith('-')
      ? w.last
      : null;

  /// The same button for another engine or container. Its label follows if it has the old name.
  Spec change(Spec b, {String? engine, String? name}) {
    final old = this.name;
    var renamed = false;
    Act to(Act a) {
      final w = _words(a);
      if (w == null) return a;
      w.first = engine ?? w.first;
      if (name != null && _target(w) == old) {
        w.last = name;
        renamed = true;
      }
      return a.but(value: joinWords(w));
    }

    final acts = b.acts.map((s, a) => MapEntry(s, to(a)));
    final word = RegExp('\\b${RegExp.escape(old)}\\b', caseSensitive: false);
    return b.but(
      acts: acts,
      label: renamed ? b.label.replaceAll(word, name!) : null,
    );
  }
}

/// Splits a typed command into a program and its arguments. Nothing is run through a shell, so only
/// spaces and double quotes mean anything. The rules are the ones Windows programs use.
List<String> splitWords(String line) {
  final words = <String>[];
  final now = StringBuffer();
  var quoted = false, started = false, slashes = 0;
  for (final c in line.split('')) {
    if (c == r'\') {
      slashes++;
      started = true;
      continue;
    }
    if (c == '"') {
      now.write(r'\' * (slashes ~/ 2));
      if (slashes.isOdd) {
        now.write('"');
      } else {
        quoted = !quoted;
      }
      slashes = 0;
      started = true;
      continue;
    }
    now.write(r'\' * slashes);
    slashes = 0;
    if (c.trim().isEmpty && !quoted) {
      if (started) words.add(now.toString());
      now.clear();
      started = false;
      continue;
    }
    now.write(c);
    started = true;
  }
  now.write(r'\' * slashes);
  if (started) words.add(now.toString());
  return words;
}

/// The opposite of [splitWords].
String joinWords(List<String> words) => words.map(_quote).join(' ');

String _quote(String w) {
  if (w.isNotEmpty && !w.contains(RegExp(r'[\s"]'))) return w;
  // Backslashes count double in front of a quote.
  final inside = w.replaceAllMapped(
    RegExp(r'(\\*)"'),
    (m) => '${m[1]! * 2}\\"',
  );
  final end = RegExp(r'\\*$').firstMatch(inside)![0]!;
  return '"$inside$end"';
}
