import 'dart:convert';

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
  const Deck(this.name, this.os, this.pages);

  final String name;
  final String os;
  final List<DeckPage> pages;

  static Deck from(Map<String, dynamic> m) =>
      Deck(m['name'] ?? '', m['os'] ?? '', [
        for (final p in m['pages'] ?? const [])
          DeckPage(p['name'], [
            for (final b in p['buttons'] ?? const [])
              DeckButton(b['id'], b['label'], b['icon'], b['color']),
          ]),
      ]);
}

class DeckPage {
  const DeckPage(this.name, this.buttons);
  final String name;
  final List<DeckButton> buttons;
}

class DeckButton {
  const DeckButton(this.id, this.label, this.icon, this.color);
  final String id;
  final String label;
  final String icon;
  final String color;
}
