import 'dart:convert';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/desktop/channel.dart';

Map<String, dynamic> button(
  String id,
  String label,
  String icon,
  String color,
  Map<String, dynamic> action, {
  bool confirm = false,
  Map<String, dynamic>? windows,
}) => {
  'id': id,
  'label': label,
  'icon': icon,
  'color': color,
  if (confirm) 'confirm': true,
  'action': action,
  'windows': ?windows,
};

List<Map<String, dynamic>> boxButtons() => [
  for (final (label, icon, color, words) in const [
    ('List', 'box', 'blue', 'ps --all'),
    ('Start API', 'play', 'green', 'start api'),
    ('Stop API', 'stop', 'orange', 'stop api'),
    ('Restart API', 'restart', 'pink', 'restart api'),
    ('Logs', 'lines', 'cyan', 'logs --tail 20 api'),
    ('Usage', 'terminal', 'dark', 'stats --no-stream'),
  ])
    button(words.split(' ').first, label, icon, color, {
      'run': ['podman', ...words.split(' ')],
    }, confirm: color == 'orange' || color == 'pink'),
];

List<Map<String, dynamic>> devButtons() => [
  button('code', 'VS Code', 'code', 'blue', {
    'open': ['code'],
  }),
  button('term', 'Terminal', 'terminal', 'green', {
    'open': ['wt'],
  }),
  button('web', 'Browser', 'globe', 'orange', {'url': 'https://example.com'}),
  button('git', 'Git pull', 'git', 'pink', {
    'run': ['git', 'pull'],
    'dir': '~/projects/api',
  }),
  button('shot', 'Screenshot', 'screenshot', 'cyan', {'hotkey': 'printscreen'}),
  button('api', 'Restart API', 'restart', 'dark', {
    'run': ['podman', 'restart', 'api'],
  }, confirm: true),
];

/// Stands in for the service. It keeps a config and refuses an edit of an old one, as the real one does.
class FakeService implements Channel {
  FakeService() {
    pages = [
      {'name': 'Dev', 'buttons': devButtons()},
      {
        'name': 'Media',
        'buttons': [
          button('next', 'Next', 'next', 'blue', {'media': 'next'}),
        ],
      },
    ];
  }

  late List<dynamic> pages;
  String name = '';
  String shots = '', containers = '';
  String claude = 'off';
  bool running = true, paused = false, adb = true, workWhenLocked = false;
  int revision = 1;
  List<Map<String, dynamic>> phones = [
    {
      'id': 'a',
      'name': 'Pixel',
      'paired': '2026-12-17T10:00:00Z',
      'connected': true,
    },
    {
      'id': 'b',
      'name': 'Old desk phone',
      'paired': '2026-12-03T10:00:00Z',
      'connected': false,
    },
  ];
  List<Map<String, dynamic>> plugged = [
    {'serial': 's1', 'name': 'Pixel', 'ready': true, 'paired': true},
  ];
  List<Map<String, dynamic>> activity = [];
  String? refuses;
  final asked = <String>[];
  Map<String, dynamic>? tried;

  Map<String, dynamic> get _state => {
    'version': '0.1',
    'system': 'windows',
    'host': name.isEmpty ? 'DESKTOP' : name,
    'paused': paused,
    'claude': claude,
    'shots': shots.isEmpty ? r'C:\Users\me\Pictures\Screenshots' : shots,
    'adb': adb,
    'phones': phones,
    'plugged': plugged,
    'config': {
      'revision': '$revision',
      'name': name,
      'pages': pages,
      'workWhenLocked': workWhenLocked,
      'screenshots': shots,
      'containers': containers,
    },
  };

  @override
  Stream<Map<String, dynamic>> call(
    String cmd, {
    String arg = '',
    Object? body,
  }) async* {
    if (!running) throw const NotRunning();
    asked.add(arg.isEmpty ? cmd : '$cmd $arg');
    if (refuses case final r? when cmd != 'state') throw Refusal(r);
    // Through text and back, as on the real channel.
    final sent = jsonDecode(jsonEncode(body));
    Object? data;
    switch (cmd) {
      case 'state':
        data = _state;
      case 'save':
        if (sent['revision'] != '$revision') throw const Refusal('Changed');
        pages = sent['pages'];
        name = sent['name'];
        workWhenLocked = sent['workWhenLocked'];
        shots = sent['screenshots'];
        containers = sent['containers'];
        revision++;
      case 'templates':
        data = [
          for (final (title, about) in const [
            ('Developer', 'Editor, terminal, git and screenshots'),
            ('Containers', 'Start, stop and check Podman or Docker'),
            ('Media', 'Playback, full screen and lock'),
            ('Video calls', 'Mic, camera, chat and raise hand'),
          ])
            {
              'title': title,
              'about': about,
              'pages': [
                {'name': title, 'buttons': devButtons()},
              ],
            },
        ];
      case 'activity':
        data = activity;
      case 'try':
        tried = sent;
        data = {'ok': true, 'line': 'Already up to date.', 'output': ''};
      case 'claude':
        claude = arg;
      case 'pause':
        paused = arg == 'on';
      case 'remove':
        phones.removeWhere((p) => p['id'] == arg);
      case 'pair':
        yield {'text': 'Look at Pixel and tap Pair.'};
        yield {'text': 'Paired with Pixel.'};
    }
    if (data != null) yield {'data': jsonDecode(jsonEncode(data))};
  }
}

/// Today, so that only a time is shown.
String at(int h, int m, int s) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, h, m, s).toUtc().toIso8601String();
}

Map<String, dynamic> press(
  String time,
  String id,
  String button,
  String phone, {
  bool ok = true,
  int ms = 200,
  String line = '',
  String output = '',
}) => {
  'time': time,
  'id': id,
  'button': button,
  'phone': phone,
  'ok': ok,
  'ms': ms,
  'line': line,
  'output': output,
};

List<Map<String, dynamic>> samplePresses() => [
  press(at(12, 26, 41), 'code', 'VS Code', 'Pixel'),
  press(
    at(12, 24, 8),
    'git',
    'Git pull',
    'Pixel',
    ok: false,
    ms: 2100,
    line: 'Aborting',
    output:
        'error: Your local changes to the following files would be overwritten by merge:\n'
        '  src/app.module.ts\nAborting',
  ),
  press(at(12, 19, 55), 'api', 'Restart API', 'Pixel', ms: 4600, line: 'api'),
  press(at(12, 11, 30), 'shot', 'Screenshot', 'Old desk phone', ms: 100),
  press(at(11, 58, 12), 'gone', 'Old button', 'Old desk phone', ms: 300),
];

Future<void> showDesk(
  WidgetTester t,
  Widget child, {
  DeckTheme theme = DeckTheme.deskDark,
  Size size = const Size(1280, 860),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.platformBrightnessTestValue = theme.brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  await t.pumpWidget(child);
  await t.pump();
}
