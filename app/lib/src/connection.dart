import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/foundation.dart';

import 'models.dart';
import 'phone.dart';
import 'pinned_socket.dart';

typedef Connect = Future<WebSocket> Function(int port, String fingerprint);

/// The connection to the paired computer, and everything the screens show about it.
class DeckConnection extends ChangeNotifier {
  DeckConnection(this._vault, {this._connect = connectPinned});

  final Vault _vault;
  final Connect _connect;

  bool loaded = false;
  Computer? computer;
  PairingLink? offer; // waiting for a yes or no
  bool pairing = false;
  bool online = false;
  bool tried = false; // at least one attempt has ended since the app opened
  Deck? deck;
  String? notice;
  final results = <String, PressResult>{}; // the latest for each button
  PressResult? last;
  String? shown; // the button whose result screen is open

  int arrivals = 0; // goes up each time the buttons come back
  int arrived = 0; // the last of those the deck has shown
  int page =
      0; // kept here, so coming back from another screen shows the same page
  bool waiting =
      false; // the link was just lost, and the buttons wait for it a moment

  final _keys = <String, KeyState>{};
  final _timers = <String, Timer>{};
  WebSocket? _ws;
  int _run = 0; // a newer run makes every older one stop
  bool _visible = false;
  Completer<void>? _pause;
  Timer? _patience;

  KeyState keyState(String id) => _keys[id] ?? KeyState.idle;

  /// A button is waiting for its second tap.
  bool get confirming => _keys.containsValue(KeyState.confirm);

  /// The label of a button that is still running.
  String? get running {
    for (final k in _keys.entries) {
      if (k.value == KeyState.running) return deck?.find(k.key)?.label;
    }
    return null;
  }

  // ---- live tiles

  Live? _told; // the last the computer said
  int?
  _volume; // what this phone just asked for, until the computer has caught up
  bool? _mic, _playing;
  Timer? _settle, _volumeSoon;
  bool _wantsLive = true;
  String? trouble; // why a tile did not work, for a moment
  Timer? _troubleEnds;
  News? news; // shown over any screen, for a while
  Timer? _newsEnds;

  /// What the tiles show, or null before the computer said anything.
  Live? get live =>
      _told?.but(volume: _volume, micMuted: _mic, playing: _playing);

  @visibleForTesting
  set live(Live? v) => _told = v;

  /// The computer only measures while a phone asks for it.
  set wantsLive(bool v) {
    if (v == _wantsLive) return;
    _wantsLive = v;
    if (online) _askLive();
  }

  void _askLive() {
    if (deck!.tiles) _send({'type': 'live', 'on': _wantsLive});
  }

  void setVolume(int level) {
    if (!online) return;
    _volume = level;
    // A drag gives far more steps than the computer needs. The last one is always sent.
    _volumeSoon ??= Timer(const Duration(milliseconds: 50), () {
      _volumeSoon = null;
      if (_volume != null) _send({'type': 'volume', 'level': _volume!});
    });
    _changed();
  }

  void toggleMic() {
    final muted = live?.micMuted;
    if (!online || muted == null) return;
    _mic = !muted;
    _send({'type': 'mic', 'muted': !muted});
    _changed();
  }

  void togglePlay() {
    final song = live?.song;
    if (!online || song == null) return;
    _playing = !song.playing;
    _send({'type': 'media'});
    _changed();
  }

  /// Shows the change at once. Soon after, only what the computer says counts again.
  void _changed() {
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 1500), () {
      _forget();
      notifyListeners();
    });
    notifyListeners();
  }

  void _forget() {
    _settle?.cancel();
    _volumeSoon?.cancel();
    _volume = null;
    _mic = _playing = null;
    _volumeSoon = null;
  }

  /// Puts the buttons of a page in another order, here and on the computer.
  void reorder(int page, List<String> ids) {
    if (!online) return;
    deck = deck!.reordered(page, ids);
    _send({'type': 'reorder', 'page': page, 'ids': ids});
    notifyListeners();
  }

  void _wait() {
    if (deck == null) return;
    waiting = true;
    _patience?.cancel();
    _patience = Timer(const Duration(milliseconds: 2500), () {
      waiting = false;
      notifyListeners();
    });
  }

  Future<void> load() async {
    computer = await _vault.load();
    loaded = true;
    notifyListeners();
    _start();
  }

  /// The connection is only kept while the app is on screen.
  set visible(bool v) {
    if (v == _visible) return;
    _visible = v;
    v ? _start() : _stop();
  }

  void receiveLink(String text) {
    final link = PairingLink.parse(text);
    if (link == null) {
      notice = 'That pairing link is not valid.';
    } else if (!pairing) {
      offer = link;
      notice = null;
    }
    notifyListeners();
  }

  void declineOffer() {
    offer = null;
    notifyListeners();
  }

  Future<void> acceptOffer() async {
    final link = offer;
    if (link == null || pairing) return;
    _stop();
    final run = _run;
    pairing = true;
    notice = null;
    notifyListeners();
    try {
      await _session(run, link.port, link.fingerprint, {
        'type': 'pair',
        'code': link.code,
      }, link);
    } on WrongComputer {
      if (run == _run) {
        notice = 'A different computer answered, so nothing was paired.';
      }
    } catch (_) {
      if (run == _run && pairing) {
        notice =
            'Could not reach ${link.name}. Check the cable and pair again.';
      }
    }
    if (run != _run) return;
    pairing = false;
    if (offer == link) offer = null;
    notifyListeners();
    _start();
  }

  void retryNow() {
    final p = _pause;
    if (p != null && !p.isCompleted) p.complete();
  }

  void press(String id) {
    final state = keyState(id);
    if (!online || state == KeyState.running) return;
    if (state == KeyState.failed && shown != id) return openResult(id);
    _send({
      'type': 'press',
      'id': id,
      if (state == KeyState.confirm) 'confirmed': true,
    });
    _setKey(id, KeyState.running);
  }

  void openResult(String id) {
    if (!results.containsKey(id)) return;
    shown = id;
    notifyListeners();
  }

  void closeResult() {
    shown = null;
    notifyListeners();
  }

  void _start() {
    if (!_visible || !loaded || computer == null || pairing) return;
    _stop();
    _wait();
    unawaited(_keepConnected(_run));
  }

  void _stop() {
    _run++;
    pairing = false;
    _ws?.close();
    _ws = null;
    _offline();
    retryNow();
  }

  Future<void> _keepConnected(int run) async {
    var wait = 1;
    while (run == _run) {
      final c = computer;
      if (c == null) return;
      try {
        await _session(run, c.port, c.fingerprint, {
          'type': 'hello',
          'phone': c.phone,
          'key': c.key,
        }, null);
        wait = 1;
      } on WrongComputer {
        if (run == _run) {
          notice = 'This cable leads to a different computer from the one you paired.';
        }
      } catch (_) {
        // Unplugged, or the service is not running. Keep trying.
      }
      if (run != _run) return;
      tried = true;
      _offline();
      notifyListeners();
      final pause = _pause = Completer<void>();
      final timer = Timer(Duration(seconds: wait), retryNow);
      await pause.future;
      timer.cancel();
      if (wait < 3) wait++;
    }
  }

  /// One connection, from the first message until it closes.
  Future<void> _session(
    int run,
    int port,
    String fingerprint,
    Map<String, Object> first,
    PairingLink? link,
  ) async {
    final ws = await _connect(port, fingerprint);
    if (run != _run) {
      unawaited(ws.close());
      return;
    }
    _ws = ws;
    _send(first);
    await for (final data in ws) {
      if (run != _run) break;
      await _handle(jsonDecode(data as String) as Map<String, dynamic>, link);
      if (run != _run) break;
      notifyListeners();
    }
    if (run == _run) _offline();
  }

  Future<void> _handle(Map<String, dynamic> m, PairingLink? link) async {
    switch (m['type']) {
      case 'paired' when link != null:
        final c = Computer(
          port: link.port,
          fingerprint: link.fingerprint,
          phone: m['phone'],
          key: m['key'],
          name: link.name,
        );
        await _vault.save(c);
        computer = c;
        pairing = false;
        offer = null;
      case 'deck':
        deck = Deck.from(m);
        if (!online) {
          arrivals++;
          _askLive();
        }
        online = true;
        waiting = false;
        _patience?.cancel();
        notice = null;
        final c = computer;
        if (c != null && c.name != deck!.name) {
          computer = c.named(deck!.name);
          await _vault.save(computer!);
        }
      case 'trouble':
        Buzz.failed();
        _forget(); // show what is really the case
        trouble = m['line'];
        _troubleEnds?.cancel();
        _troubleEnds = Timer(const Duration(seconds: 4), () {
          trouble = null;
          notifyListeners();
        });
      case 'news':
        _show(News.from(m['news'] ?? const {}));
      case 'status':
        _told = Live.from(m['live'] ?? const {});
      case 'result':
        _result(m);
      case 'problem':
        notice = m['line'];
      case 'refused':
        await _refused(m['reason']);
    }
  }

  void _show(News n) {
    n.kind == NewsKind.done ? Buzz.lift() : Buzz.failed();
    news = n;
    _newsEnds?.cancel();
    _newsEnds = Timer(
      // A question waits longer, because Claude does too.
      Duration(seconds: n.kind == NewsKind.ask ? 60 : 20),
      closeNews,
    );
  }

  void closeNews() {
    _newsEnds?.cancel();
    news = null;
    notifyListeners();
  }

  Future<void> _refused(String? reason) async {
    switch (reason) {
      case 'not_paired':
        // Only the computer with the paired certificate can say this, so it is safe to believe.
        final name = computer?.name ?? 'The computer';
        computer = null;
        deck = null;
        _told = null;
        online = false;
        waiting = false;
        shown = null;
        results.clear();
        notice = '$name removed this phone. Pair again to use it.';
        await _vault.clear();
      case 'bad_code':
        notice = 'That pairing code was already used or has expired. Run pair again on the computer.';
      case 'version':
        notice =
            'The app and the computer have different versions. Update both.';
      default:
        notice = 'The computer could not finish pairing. Try again.';
    }
  }

  void _result(Map<String, dynamic> m) {
    final id = m['id'] as String? ?? '';
    final line = m['line'] as String? ?? '';
    final button = deck?.find(id);
    if (button != null && m['state'] != 'confirm') {
      last = results[id] = PressResult(
        button: button,
        ok: m['state'] == 'ok',
        line: line,
        output: m['output'] as String? ?? '',
        took: Duration(milliseconds: m['ms'] as int? ?? 0),
      );
    }
    switch (m['state']) {
      case 'ok':
        _setKey(id, KeyState.ok, Motion.worked);
      case 'confirm':
        _setKey(id, KeyState.confirm, Motion.secondTap);
      default:
        Buzz.failed();
        _setKey(id, KeyState.failed, Motion.failed);
    }
  }

  void _setKey(String id, KeyState s, [Duration? until]) {
    _timers.remove(id)?.cancel();
    _keys[id] = s;
    if (until != null) {
      _timers[id] = Timer(until, () {
        _keys.remove(id);
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void _offline() {
    if (online) _wait();
    online = false;
    _forget();
    last = null;
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _keys.clear();
  }

  void _send(Map<String, Object> m) => _ws?.add(jsonEncode({'v': 1, ...m}));

  @override
  void dispose() {
    _stop();
    _patience?.cancel();
    _newsEnds?.cancel();
    _troubleEnds?.cancel();
    super.dispose();
  }
}
