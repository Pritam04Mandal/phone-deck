import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'connection.dart';
import 'deck_view.dart';
import 'phone.dart';
import 'result_view.dart';

/// Picks the screen that fits the connection.
class Home extends StatelessWidget {
  const Home(this.c, {super.key});
  final DeckConnection c;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Lit.background,
    child: SafeArea(
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (!c.loaded) return const SizedBox.shrink();
          if (c.offer != null) return _Offer(c);
          if (c.computer == null) return _Setup(c);
          if (c.online && c.results[c.shown] != null) return ResultView(c);
          if (c.online) return DeckView(c);
          return _Offline(c);
        },
      ),
    ),
  );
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
              children: _spaced(children, 14),
            ),
          ),
        ),
        const SizedBox(height: 14),
        ..._spaced(bottom, 10),
      ],
    ),
  );
}

class _Setup extends StatelessWidget {
  const _Setup(this.c);
  final DeckConnection c;

  @override
  Widget build(BuildContext context) => _Page(
    bottom: [
      c.notice == null
          ? const StatusRow('Waiting for your computer')
          : StatusRow(c.notice!, icon: 'cross', color: Lit.bad),
      const WideButton(
        'Open phone settings',
        onPress: AndroidBridge.openDeveloperSettings,
      ),
    ],
    children: [
      Text('Set up USB', style: Lit.style(26, weight: 700, height: 1.1)),
      Text(
        'You only do this once on this phone.',
        style: Lit.style(16, color: Lit.muted, height: 1.45),
      ),
      const StepCard(
        1,
        'Turn on Developer options',
        'Settings, About phone, then tap Build number 7 times.',
      ),
      const StepCard(
        2,
        'Turn on USB debugging',
        'Settings, Developer options, USB debugging.',
      ),
      const StepCard(
        3,
        'Plug in the cable',
        'Tap Allow when the phone asks about your computer.',
      ),
      const StepCard(
        4,
        'Pair from the computer',
        'Start Phone Deck there, then run: phonedeck pair',
      ),
    ],
  );
}

class _Offer extends StatelessWidget {
  const _Offer(this.c);
  final DeckConnection c;

  @override
  Widget build(BuildContext context) {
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
        const _Picture('computer', Lit.text),
        Text(
          'Pair with ${c.offer!.name}?',
          style: Lit.style(34, weight: 700, height: 1.05),
        ),
        Text(
          'Only tap Pair if you just ran pair on that computer.',
          style: Lit.style(16, color: Lit.muted, height: 1.45),
        ),
        if (old != null && old.fingerprint != c.offer!.fingerprint)
          Text(
            'This replaces ${old.name}.',
            style: Lit.style(16, color: Lit.bad, height: 1.45),
          ),
      ],
    );
  }
}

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
    if (!c.tried && c.notice == null) {
      return Center(
        child: Text(
          'Connecting to ${c.computer!.name}',
          style: Lit.style(17, color: Lit.muted),
        ),
      );
    }
    return _Page(
      bottom: [WideButton('Try again', onPress: c.retryNow)],
      children: [
        const _Picture('offline', Lit.bad),
        Text(
          '${c.computer!.name} is offline',
          style: Lit.style(34, weight: 700, height: 1.05),
        ),
        Text(
          c.notice ?? 'Your buttons come back as soon as it does.',
          style: Lit.style(16, color: Lit.muted, height: 1.45),
        ),
        Text('Check that', style: Lit.style(17, weight: 600)),
        for (final s in _checks)
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Lit.muted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(s, style: Lit.style(16, height: 1.4))),
            ],
          ),
      ],
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture(this.icon, this.color);
  final String icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    height: MediaQuery.sizeOf(context).height < 600 ? 120 : 250,
    alignment: Alignment.center,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Lit.surface,
      borderRadius: BorderRadius.circular(Lit.radius),
    ),
    child: FittedBox(
      child: DeckIcon(icon, size: 136, color: color, stroke: 1.5),
    ),
  );
}
