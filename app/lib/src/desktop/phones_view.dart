import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'desk.dart';
import 'kit.dart';

/// Pairing a phone, and the phones that are paired.
class PhonesView extends StatelessWidget {
  const PhonesView(this.desk, {super.key});
  final Desk desk;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      Expanded(child: _Add(desk)),
      Expanded(child: _Paired(desk)),
    ],
  );
}

class _Add extends StatelessWidget {
  const _Add(this.desk);
  final Desk desk;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context), s = desk.state!;
    return Panel(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: const EdgeInsets.all(28),
        children: [
          const Heading('Add a phone'),
          const SizedBox(height: 24),
          _Step(
            1,
            s.adb
                ? 'USB tool (adb) found on this computer'
                : 'The USB tool (adb) was not found on this computer',
            done: s.adb,
          ),
          const SizedBox(height: 18),
          _Step(
            2,
            'Turn on USB debugging on the phone',
            done: s.plugged.isNotEmpty,
          ),
          const SizedBox(height: 18),
          _Step(
            3,
            'Plug in the cable and tap Allow on the phone',
            done: s.plugged.any((p) => p.ready),
          ),
          const SizedBox(height: 24),
          Text(
            'USB works with Android phones. Nothing is sent over your network.',
            style: t.style(16, color: t.muted, height: 1.45),
          ),
          const SizedBox(height: 24),
          if (s.plugged.isEmpty) const _Status('Waiting for a phone'),
          for (final p in s.plugged)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _plugged(p),
            ),
        ],
      ),
    );
  }

  Widget _plugged(Plugged p) {
    if (!p.ready) return _Status('Tap Allow on ${p.name}');
    if (desk.pairingWith == p.serial) return _Status(desk.pairing!);
    return _Status(
      p.name,
      icon: 'phone',
      child: DeskButton(
        p.paired ? 'Pair again' : 'Pair',
        tone: p.paired ? Tone.quiet : Tone.main,
        onTap: desk.pairing == null ? () => desk.pair(p.serial) : null,
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.text, {required this.done});
  final int number;
  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Row(
      spacing: 14,
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: done ? t.done.fill : t.raised,
            shape: BoxShape.circle,
          ),
          child: done
              ? DeckIcon('tick', size: 22, color: t.done.ink, stroke: 3)
              : Text('$number', style: t.style(18, weight: 700)),
        ),
        Expanded(
          child: Text(
            text,
            semanticsLabel: done ? '$text, done' : null,
            style: t.style(18, height: 1.35),
          ),
        ),
      ],
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.text, {this.icon = 'usb', this.child});
  final String text, icon;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          DeckIcon(icon, size: 28, color: t.text),
          const SizedBox(width: 12),
          Expanded(
            child: StatusLine(text, lines: 2, style: t.style(17, weight: 600)),
          ),
          ?child,
        ],
      ),
    );
  }
}

class _Paired extends StatelessWidget {
  const _Paired(this.desk);
  final Desk desk;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context), phones = desk.state!.phones;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: [
          const SizedBox(
            height: 46,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Heading('Paired phones', size: 24),
            ),
          ),
          Expanded(
            child: phones.isEmpty
                ? Text(
                    'No phone is paired yet.',
                    style: t.style(16, color: t.muted),
                  )
                : ListView.separated(
                    itemCount: phones.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _row(t, phones[i]),
                  ),
          ),
          Text('What a phone can do', style: t.style(18, weight: 600)),
          Text(
            'Phones can only press the buttons you set up here. They can’t add or change commands. '
            'Removing a phone cuts it off straight away.',
            style: t.style(16, color: t.muted, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _row(DeckTheme t, Phone p) => Container(
    key: ValueKey(p.id),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: t.raised,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        DeckIcon('phone', size: 30, color: t.text),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.style(18, weight: 600),
              ),
              Text(
                'Paired ${day(p.paired)}',
                style: t.style(15, color: t.muted),
              ),
            ],
          ),
        ),
        PhoneStatus(p),
        const SizedBox(width: 14),
        SureButton('Remove', onTap: () => desk.remove(p)),
      ],
    ),
  );
}

/// Whether a phone is connected, and how.
class PhoneStatus extends StatelessWidget {
  const PhoneStatus(this.phone, {super.key, this.size = 15});
  final Phone phone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context), on = phone.connected;
    final color = on ? t.good : t.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        DeckIcon(on ? 'usb' : 'offline', size: size + 5, color: color),
        Text(
          on ? 'USB' : 'Not connected',
          style: t.style(size, weight: 600, color: color),
        ),
      ],
    );
  }
}
