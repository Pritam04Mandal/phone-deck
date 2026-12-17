import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import '../settings.dart' show Mode;
import 'desk.dart';
import 'kit.dart';

/// Settings of this computer and this window.
class PrefsView extends StatelessWidget {
  const PrefsView(this.desk, {super.key});
  final Desk desk;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context), s = desk.state!, c = s.config;
    return ListView(
      children: [
        const Heading('Settings'),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Expanded(
              child: Column(
                spacing: 16,
                children: [
                  _Group('This computer', 'computer', 'blue', [
                    if (c != null)
                      Labelled(
                        'Name shown on your phone',
                        child: Field(
                          label: 'Name shown on your phone',
                          value: s.host,
                          onDone: desk.rename,
                        ),
                      ),
                    SwitchLine(
                      'Keep running when I close the window',
                      detail: 'Find it in the tray',
                      on: desk.keep,
                      onChanged: desk.setKeep,
                    ),
                    Line('Version ${s.version}'),
                  ]),
                  _Group('Appearance', 'star', 'cyan', [
                    Segments(
                      wide: true,
                      items: const {
                        Mode.system: 'Follow system',
                        Mode.light: 'Light',
                        Mode.dark: 'Dark',
                      },
                      value: desk.mode,
                      onChanged: desk.setMode,
                    ),
                    Text(
                      'For this window. Each phone has its own setting under Theme.',
                      style: t.style(15, color: t.muted, height: 1.4),
                    ),
                  ]),
                ],
              ),
            ),
            Expanded(
              child: _Group('Safety', 'shield', 'pink', [
                if (c != null)
                  SwitchLine(
                    'Pause when this computer is locked',
                    on: !c.workWhenLocked,
                    onChanged: desk.pauseWhenLocked,
                  ),
                Line(
                  'Unpair every phone',
                  detail: 'Each one has to be paired again',
                  child: SureButton(
                    'Unpair all',
                    height: 46,
                    bare: false,
                    onTap: desk.removeAll,
                  ),
                ),
              ]),
            ),
          ],
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title, this.icon, this.color, this.children);
  final String title, icon, color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final look = DeckTheme.of(context).key(color);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              spacing: 12,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: look.fill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DeckIcon(icon, color: look.ink),
                ),
                Heading(title, size: 22),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}
