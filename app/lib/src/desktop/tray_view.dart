import 'dart:math';

import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'desk.dart';
import 'kit.dart';
import 'phones_view.dart';

/// The small window that opens from the icon in the taskbar.
class TrayView extends StatelessWidget {
  const TrayView(
    this.desk, {
    super.key,
    required this.onOpen,
    required this.onQuit,
    required this.onHide,
  });

  final Desk desk;
  final void Function([Section?]) onOpen;
  final VoidCallback onQuit, onHide;

  static const width = 320.0;
  static const _pad = 12.0, _head = 62.0, _row = 46.0, _gap = 8.0;
  static const _pause = 62.0, _above = 6.0, _items = 4, _mostPhones = 5;

  static int _phones(Desk d) =>
      d.running ? min(d.state?.phones.length ?? 0, _mostPhones) : 0;

  /// Known before it is drawn, so the window can open at the right size.
  static double heightFor(Desk d) =>
      _pad * 2 +
      _head +
      _phones(d) * (_row + _gap) +
      (d.running ? _pause : 0) +
      _above +
      _items * _row;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): onHide},
    child: FocusScope(
      autofocus: true,
      child: ListenableBuilder(
        listenable: desk,
        builder: (context, _) {
          final t = DeckTheme.of(context);
          final s = desk.running ? desk.state : null;
          return ColoredBox(
            color: t.surface,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(_pad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _title(t, s),
                  if (s != null) ...[
                    for (final p in s.phones.take(_mostPhones)) _phone(t, p),
                    Container(
                      height: _pause,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: _raised(t),
                      child: SwitchLine(
                        'Pause all buttons',
                        on: s.paused,
                        onChanged: desk.pause,
                        color: const Color(0xFFFFB020),
                      ),
                    ),
                  ],
                  const SizedBox(height: _above),
                  _item(t, 'window', 'Open Phone Deck', onOpen),
                  _item(t, 'plus', 'Add a phone', () => onOpen(Section.phones)),
                  _item(t, 'lines', 'Activity', () => onOpen(Section.activity)),
                  _item(t, 'power', 'Quit', onQuit),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _title(DeckTheme t, DeskState? s) {
    final n = s?.connected.length ?? 0;
    final (text, color) = s == null
        ? ('Not running', t.muted)
        : s.paused
        ? ('Paused', amber(t))
        : switch (n) {
            0 => ('No phone connected', t.muted),
            1 => ('1 phone connected', t.good),
            _ => ('$n phones connected', t.good),
          };
    return Container(
      height: _head,
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      child: Row(
        spacing: 12,
        children: [
          const Logo(),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Phone Deck', style: t.style(18, weight: 700)),
                Text(text, style: t.style(15, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _raised(DeckTheme t) =>
      BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(14));

  Widget _phone(DeckTheme t, Phone p) => Container(
    height: _row,
    margin: const EdgeInsets.only(bottom: _gap),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: _raised(t),
    child: Row(
      spacing: 10,
      children: [
        DeckIcon('phone', size: 22, color: t.text),
        Expanded(
          child: Text(
            p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.style(16, weight: 600),
          ),
        ),
        PhoneStatus(p, size: 14),
      ],
    ),
  );

  Widget _item(DeckTheme t, String icon, String text, VoidCallback onTap) =>
      Press(
        onTap: onTap,
        radius: 12,
        child: Container(
          height: _row,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            spacing: 12,
            children: [
              DeckIcon(icon, size: 22, color: t.text),
              Expanded(child: Text(text, style: t.style(16))),
            ],
          ),
        ),
      );
}
