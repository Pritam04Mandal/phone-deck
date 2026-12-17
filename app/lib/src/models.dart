import 'dart:convert';

import 'package:deck_ui/deck_ui.dart';

/// What the computer sends over USB to start pairing.
class PairingLink {
  const PairingLink({
    required this.port,
    required this.fingerprint,
    required this.code,
    required this.name,
  });

  final int port;
  final String fingerprint;
  final String code;
  final String name;

  /// Returns null for anything that is not a complete, well-formed link.
  static PairingLink? parse(String text) {
    final u = Uri.tryParse(text);
    if (u == null || u.scheme != 'phonedeck' || u.host != 'pair') return null;
    final Map<String, String> q;
    try {
      q = u.queryParameters;
    } catch (_) {
      return null; // broken % escapes
    }
    final port = int.tryParse(q['port'] ?? '');
    final fp = q['fp'] ?? '', code = q['code'] ?? '';
    if (q['v'] != '1' || port == null || port < 1 || port > 65535) return null;
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(fp)) return null;
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(code)) return null;
    final name = (q['name'] ?? '')
        .replaceAll(RegExp(r'[\x00-\x1f]'), ' ')
        .trim();
    return PairingLink(
      port: port,
      fingerprint: fp,
      code: code,
      name: name.isEmpty
          ? 'your computer'
          : String.fromCharCodes(name.runes.take(40)),
    );
  }
}

/// A paired computer, including this phone's own key for it.
class Computer {
  const Computer({
    required this.port,
    required this.fingerprint,
    required this.phone,
    required this.key,
    required this.name,
  });

  final int port;
  final String fingerprint;
  final String phone;
  final String key;
  final String name;

  Computer named(String name) => Computer(
    port: port,
    fingerprint: fingerprint,
    phone: phone,
    key: key,
    name: name,
  );

  String encode() => jsonEncode({
    'port': port,
    'fp': fingerprint,
    'phone': phone,
    'key': key,
    'name': name,
  });

  static Computer decode(String s) {
    final m = jsonDecode(s) as Map<String, dynamic>;
    return Computer(
      port: m['port'],
      fingerprint: m['fp'],
      phone: m['phone'],
      key: m['key'],
      name: m['name'],
    );
  }
}

class Deck {
  const Deck(this.name, this.os, this.pages, {this.tiles = false});

  final String name;
  final String os;
  final List<DeckPage> pages;
  final bool tiles; // the computer can fill the live tiles

  DeckButton? find(String id) {
    for (final p in pages) {
      for (final b in p.buttons) {
        if (b.id == id) return b;
      }
    }
    return null;
  }

  /// The same deck with one page in another order.
  Deck reordered(int page, List<String> ids) => Deck(name, os, [
    for (final (i, p) in pages.indexed)
      if (i == page) DeckPage(p.name, [for (final id in ids) find(id)!]) else p,
  ], tiles: tiles);

  static Deck from(Map<String, dynamic> m) =>
      Deck(m['name'] ?? '', m['os'] ?? '', [
        for (final p in m['pages'] ?? const [])
          DeckPage(p['name'], [
            for (final b in p['buttons'] ?? const [])
              DeckButton(b['id'], b['label'], b['icon'], b['color']),
          ]),
      ], tiles: m['tiles'] ?? false);
}

/// What the live tiles show. A missing part is not available on the computer right now.
class Live {
  const Live({
    this.cpu,
    this.memory,
    this.volume,
    this.volumeMuted = false,
    this.micMuted,
    this.song,
    this.running = 0,
    this.boxes,
  });

  final int? cpu, memory, volume;
  final bool volumeMuted;
  final bool? micMuted;
  final Song? song;
  final int running;
  final List<Box>? boxes;

  static Live from(Map<String, dynamic> m) {
    final song = m['song'], boxes = m['containers'];
    return Live(
      cpu: m['cpu'],
      memory: m['memory'],
      volume: m['volume']?['level'],
      volumeMuted: m['volume']?['muted'] ?? false,
      micMuted: m['mic']?['muted'],
      song: song == null
          ? null
          : (
              title: song['title'] ?? '',
              artist: song['artist'] ?? '',
              playing: song['playing'] ?? false,
            ),
      running: boxes?['running'] ?? 0,
      boxes: boxes == null
          ? null
          : [
              for (final b in boxes['list'] ?? const [])
                (name: b['name'], up: b['up']),
            ],
    );
  }

  /// The same, with the parts this phone just changed itself.
  Live but({int? volume, bool? micMuted, bool? playing}) => Live(
    cpu: cpu,
    memory: memory,
    volume: volume ?? this.volume,
    volumeMuted: volume == null && volumeMuted,
    micMuted: micMuted ?? this.micMuted,
    song: song == null || playing == null
        ? song
        : (title: song!.title, artist: song!.artist, playing: playing),
    running: running,
    boxes: boxes,
  );
}

typedef Song = ({String title, String artist, bool playing});

/// What happened after a press.
class PressResult {
  const PressResult({
    required this.button,
    required this.ok,
    required this.line,
    required this.output,
    required this.took,
  });

  final DeckButton button;
  final bool ok;
  final String line;
  final String output;
  final Duration took;

  /// "after 2 seconds", for people rather than for logs.
  String get after {
    final s = took.inMilliseconds / 1000;
    if (s < 1) return 'after less than a second';
    final n = s.round();
    if (n < 60) return 'after $n ${n == 1 ? 'second' : 'seconds'}';
    final m = n ~/ 60;
    return 'after $m ${m == 1 ? 'minute' : 'minutes'}';
  }
}

class DeckPage {
  const DeckPage(this.name, this.buttons);
  final String name;
  final List<DeckButton> buttons;
}

enum NewsKind { done, ask, failed }

/// Something the computer wants to say, without a button being pressed.
class News {
  const News(this.kind, this.title, this.line);
  final NewsKind kind;
  final String title, line;

  static News from(Map<String, dynamic> m) => News(
    NewsKind.values.asNameMap()[m['kind']] ?? NewsKind.done,
    m['title'] ?? '',
    m['line'] ?? '',
  );
}
