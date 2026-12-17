import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'connection.dart';
import 'deck_view.dart';
import 'phone.dart';
import 'popup.dart';
import 'result_view.dart';
import 'settings.dart';
import 'settings_view.dart';

/// Picks the screen that fits the connection.
class Home extends StatelessWidget {
  const Home(this.c, this.s, {super.key});
  final DeckConnection c;
  final Settings s;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: DeckTheme.of(context).background,
    child: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([c, s]),
        builder: (context, _) {
          if (!c.loaded) return const SizedBox.shrink();
          return Stack(
            children: [
              Positioned.fill(child: _screen()),
              Positioned(top: 0, left: 0, right: 0, child: Popup(c)),
            ],
          );
        },
      ),
    ),
  );

  Widget _screen() {
    if (c.offer != null) return _Offer(c);
    switch (s.panel) {
      case Panel.settings:
        return SettingsView(s);
      case Panel.theme:
        return ThemeView(s);
      case Panel.licences:
        return LicencesView(s);
      case null:
    }
    if (c.computer == null) return _Setup(c);
    if (c.online && c.results[c.shown] != null) return ResultView(c);
    if (c.online || c.waiting) return DeckView(c, s);
    return _Offline(c);
  }
}

/// Content that scrolls when it does not fit, with the buttons held at the bottom.
class _Page extends StatelessWidget {
  const _Page({required this.children, required this.bottom});
  final List<Widget> children;
  final List<Widget> bottom;

  static List<Widget> _spaced(List<Widget> list, double gap) => [
    for (final (i, w) in list.indexed) ...[if (i > 0) SizedBox(height: gap), w],
  ];

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
    child: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _spaced(children, 16),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ..._spaced(bottom, 16),
      ],
    ),
  );
}

/// design/screens 03-usb-setup. The steps tick themselves off as the phone's settings change.
class _Setup extends StatefulWidget {
  const _Setup(this.c);
  final DeckConnection c;

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late final AppLifecycleListener _life;
  var _done = const UsbSteps();

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _look);
    _look();
  }

  Future<void> _look() async {
    final done = await AndroidBridge.usbSteps();
    if (mounted) setState(() => _done = done);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final notice = widget.c.notice;
    final done = [_done.developer, _done.debugging, _done.cable, false];
    final next = done.indexOf(false);
    StepCard step(int i, String title, String text) =>
        StepCard(i + 1, title, text, done: done[i], next: i == next);
    return _Page(
      bottom: [
        notice == null
            ? StatusRow('Waiting for your computer', paint: t.waiting)
            : StatusRow(notice, icon: 'cross', paint: t.alarm),
        const WideButton(
          'Open phone settings',
          onPress: AndroidBridge.openDeveloperSettings,
        ),
      ],
      children: [
        const TitleRow('Set up USB'),
        Text(
          'You only do this once on this phone.',
          style: t.style(16, color: t.muted, height: 1.45),
        ),
        Column(
          children: _Page._spaced([
            step(
              0,
              'Turn on Developer options',
              'Settings, About phone, then tap Build number 7 times.',
            ),
            step(
              1,
              'Turn on USB debugging',
              'Settings, Developer options, USB debugging.',
            ),
            step(
              2,
              'Plug in the cable',
              'Tap Allow when the phone asks about your computer.',
            ),
            step(
              3,
              'Pair from the computer',
              'Start Phone Deck there, then run: phonedeck pair',
            ),
          ], 10),
        ),
      ],
    );
  }
}

class _Offer extends StatelessWidget {
  const _Offer(this.c);
  final DeckConnection c;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final old = c.computer;
    return _Page(
      bottom: [
        WideButton(
          c.pairing ? 'Pairing' : 'Pair',
          onPress: c.pairing ? null : c.acceptOffer,
        ),
        if (!c.pairing)
          WideButton('Not now', main: false, onPress: c.declineOffer),
      ],
      children: [
        Picture('computer', paint: t.picture),
        Text(
          'Pair with ${c.offer!.name}?',
          style: t.style(34, weight: 700, height: 1.05),
        ),
        Text(
          'Only tap Pair if you just ran pair on that computer.',
          style: t.style(16, color: t.muted, height: 1.45),
        ),
        if (old != null && old.fingerprint != c.offer!.fingerprint)
          Text(
            'This replaces ${old.name}.',
            style: t.style(16, color: t.bad, height: 1.45),
          ),
      ],
    );
  }
}

/// design/screens 07-computer-offline.
class _Offline extends StatelessWidget {
  const _Offline(this.c);
  final DeckConnection c;

  static const _checks = [
    'The computer is awake',
    'Phone Deck is running on it',
    'The USB cable is plugged in',
  ];

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    if (!c.tried && c.notice == null) {
      return Center(
        child: Text(
          'Connecting to ${c.computer!.name}',
          style: t.style(17, color: t.muted),
        ),
      );
    }
    return _Page(
      bottom: [WideButton('Try again', onPress: c.retryNow)],
      children: [
        Picture('offline', paint: t.alarm),
        Text(
          '${c.computer!.name} is offline',
          style: t.style(34, weight: 700, height: 1.05),
        ),
        Text(
          c.notice ?? 'Your buttons come back as soon as it does.',
          style: t.style(16, color: t.muted, height: 1.45),
        ),
        Text('Check that', style: t.style(17, weight: 600)),
        Column(
          children: _Page._spaced([
            for (final s in _checks)
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: t.muted,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s, style: t.style(16, height: 1.4))),
                ],
              ),
          ], 10),
        ),
      ],
    );
  }
}
