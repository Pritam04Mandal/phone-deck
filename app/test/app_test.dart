import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_deck/src/connection.dart';
import 'package:phone_deck/src/models.dart';
import 'package:phone_deck/src/phone.dart';
import 'package:phone_deck/src/pinned_socket.dart';
import 'package:phone_deck/src/settings.dart';

import 'helpers.dart';
import 'test_certificate.dart';

final good = sha256
    .convert(
      base64.decode(testCert.split('-----')[2].replaceAll(RegExp(r'\s'), '')),
    )
    .toString();
final wrong = good.replaceRange(0, 1, good[0] == '0' ? '1' : '0');
final code = 'ab' * 16;
String link(int port, String fp) =>
    'phonedeck://pair?v=1&port=$port&fp=$fp&code=$code&name=My+PC';

class MemoryVault implements Vault {
  Computer? saved;
  @override
  Future<Computer?> load() async => saved;
  @override
  Future<void> save(Computer c) async => saved = c;
  @override
  Future<void> clear() async => saved = null;
}

/// A stand-in computer that speaks the same protocol as the service.
class FakeComputer {
  late HttpServer server;
  final heard = <Map<String, dynamic>>[];
  var paired = true;
  WebSocket? live;

  Future<void> start([int port = 0]) async {
    final tls = SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(testCert))
      ..usePrivateKeyBytes(utf8.encode(testKey));
    server = await HttpServer.bindSecure(
      InternetAddress.loopbackIPv4,
      port,
      tls,
    );
    server.listen((r) async {
      final ws = live = await WebSocketTransformer.upgrade(r);
      void say(Map<String, Object> m) => ws.add(jsonEncode({'v': 1, ...m}));
      ws.listen((d) {
        final m = jsonDecode(d as String) as Map<String, dynamic>;
        heard.add(m);
        if (m['type'] == 'pair') {
          say({'type': 'paired', 'phone': 'p1', 'key': 'k1'});
        }
        if (m['type'] == 'hello' && !paired) {
          say({'type': 'refused', 'reason': 'not_paired'});
          ws.close();
        } else if (m['type'] == 'press') {
          say({
            'type': 'result',
            'id': m['id'],
            'state': 'ok',
            'line': 'Opened',
          });
        } else {
          say({
            'type': 'deck',
            'name': 'DESKTOP',
            'os': 'Windows',
            'pages': [
              {
                'name': 'Dev',
                'buttons': [
                  {
                    'id': 'notepad',
                    'label': 'Notepad',
                    'icon': 'note',
                    'color': 'blue',
                  },
                ],
              },
            ],
          });
        }
      });
    });
  }

  Future<void> stop() async {
    await live?.close();
    await server.close(force: true);
  }
}

Future<void> until(bool Function() ok) async {
  for (var i = 0; i < 100 && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(ok(), isTrue);
}

void main() {
  // flutter_test blocks real networking. These tests need it, on this computer only.
  setUpAll(() => HttpOverrides.global = null);

  test('pairing links are checked', () {
    expect(PairingLink.parse(link(47800, good))?.name, 'My PC');
    for (final bad in [
      '',
      'https://pair?v=1',
      link(0, good),
      link(70000, good),
      link(1, 'abc'),
      link(1, good).replaceFirst('v=1', 'v=2'),
      link(1, good).replaceFirst(code, 'x'),
      '${link(1, good)}%ff',
    ]) {
      expect(PairingLink.parse(bad), isNull, reason: bad);
    }
  });

  test('only the paired certificate is accepted', () async {
    final pc = FakeComputer();
    await pc.start();
    final ws = await connectPinned(pc.server.port, good);
    await ws.close();
    await expectLater(
      connectPinned(pc.server.port, wrong),
      throwsA(isA<WrongComputer>()),
    );
    await pc.stop();
  });

  test('pair, press, reconnect after a restart, then removed', () async {
    final pc = FakeComputer(), vault = MemoryVault();
    await pc.start();
    final port = pc.server.port;
    final c = DeckConnection(vault)..visible = true;
    await c.load();
    expect(c.computer, isNull);

    c.receiveLink(link(port, good));
    expect(pc.heard, isEmpty, reason: 'nothing happens before Pair is tapped');
    unawaited(c.acceptOffer());
    await until(() => c.online);
    expect(vault.saved?.key, 'k1');
    expect(vault.saved?.name, 'DESKTOP');
    expect(c.offer, isNull);

    c.press('notepad');
    expect(c.keyState('notepad'), KeyState.running);
    await until(() => c.last?.line == 'Opened');

    pc.live!.add(
      jsonEncode({
        'v': 1,
        'type': 'news',
        'news': {'kind': 'ask', 'title': 'Claude needs you', 'line': 'Yes?'},
      }),
    );
    await until(() => c.news?.title == 'Claude needs you');
    expect(c.news!.kind, NewsKind.ask);
    c.closeNews();
    expect(c.news, isNull);
    expect(pc.heard.last, {'v': 1, 'type': 'press', 'id': 'notepad'});

    await pc.stop();
    await until(() => !c.online && c.tried);
    await pc.start(port);
    await until(() => c.online);
    expect(pc.heard.last, {
      'v': 1,
      'type': 'hello',
      'phone': 'p1',
      'key': 'k1',
    });

    pc.paired = false;
    await pc.live!.close();
    await until(() => c.computer == null);
    expect(vault.saved, isNull);
    expect(c.notice, contains('removed this phone'));
    c.dispose();
    await pc.stop();
  });

  test('a different computer gets nothing', () async {
    final pc = FakeComputer(), vault = MemoryVault();
    await pc.start();
    final c = DeckConnection(vault)..visible = true;
    await c.load();
    c.receiveLink(link(pc.server.port, wrong));
    await c.acceptOffer();
    expect(c.notice, contains('different computer'));
    expect(pc.heard, isEmpty);
    expect(vault.saved, isNull);
    c.dispose();
    await pc.stop();
  });

  testWidgets('every screen fits small, large and large-text phones', (
    t,
  ) async {
    final c = DeckConnection(MemoryVault());
    await c.load();
    for (final (size, scale) in [
      (const Size(320, 560), 1.0),
      (const Size(390, 844), 1.0),
      (const Size(390, 844), 2.0),
      (const Size(844, 390), 1.0),
    ]) {
      Future<void> again() async {
        await t.pumpWidget(const SizedBox());
        await show(t, c, Settings(), size: size, text: scale);
      }

      c
        ..computer = null
        ..offer = null
        ..online = false;
      await again();
      expect(find.text('Set up USB'), findsOneWidget);
      c.offer = PairingLink.parse(link(1, good));
      await again();
      expect(find.text('Pair with My PC?'), findsOneWidget);
      c
        ..offer = null
        ..tried = true
        ..computer = const Computer(
          port: 1,
          fingerprint: '',
          phone: '',
          key: '',
          name: 'DESKTOP',
        );
      await again();
      expect(find.text('DESKTOP is offline'), findsOneWidget);
      c
        ..online = true
        ..deck = const Deck('DESKTOP', 'Windows', [
          DeckPage('Dev', [DeckButton('a', 'Notepad', 'note', 'blue')]),
          DeckPage('Media', []),
        ]);
      await again();
      expect(find.text('Notepad'), findsOneWidget);
    }
  });
}
