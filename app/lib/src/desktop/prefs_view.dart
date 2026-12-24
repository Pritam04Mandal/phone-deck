import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import '../settings.dart' show Mode;
import 'config.dart';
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
                    if (desk.atLogin case final on?)
                      SwitchLine(
                        'Start when I log in',
                        detail: 'In the tray, without the window',
                        on: on,
                        onChanged: desk.setLogin,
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
                  if (s.claude.isNotEmpty) _claude(s),
                ],
              ),
            ),
            Expanded(
              child: Column(
                spacing: 16,
                children: [
                  if (c != null) ...[_shots(t, s), _containers(t, c)],
                  _Group('Safety', 'shield', 'pink', [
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
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _shots(DeckTheme t, DeskState s) {
    final old = desk.hotkeyShots.length;
    return _Group('Screenshots', 'screenshot', 'orange', [
      Labelled(
        'Save them in this folder',
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: Field(
                label: 'Save them in this folder',
                value: s.shots,
                onDone: desk.setShots,
              ),
            ),
            if (desk.pickFolder != null)
              DeskButton('Choose', onTap: desk.chooseShots),
          ],
        ),
      ),
      Text(
        'Each one is also copied, so you can paste it straight away.',
        style: t.style(15, color: t.muted, height: 1.4),
      ),
      if (old > 0)
        Line(
          old == 1
              ? '1 button uses a Windows hotkey'
              : '$old buttons use a Windows hotkey',
          detail: 'Those do not save to this folder',
          child: DeskButton(
            old == 1 ? 'Change it' : 'Change them',
            onTap: desk.convertShots,
          ),
        ),
    ]);
  }

  Widget _claude(DeskState s) => _Group('Claude Code', 'chat', 'green', [
    SwitchLine(
      'Popup on the phone',
      detail:
          'When Claude Code finishes or needs an answer, while Phone Deck is open on the phone. '
          'This adds a hook to the settings of Claude Code.',
      on: s.claude == 'on',
      onChanged: desk.setClaude,
    ),
  ]);

  Widget _containers(DeckTheme t, Edit c) =>
      _Group('Containers', 'box', 'blue', [
        Segments(
          wide: true,
          items: const {'': 'Automatic', ...engines},
          value: c.containers,
          onChanged: desk.setContainers,
        ),
        Text(
          'For the live tile and new pages. Automatic uses the one that is running.',
          style: t.style(15, color: t.muted, height: 1.4),
        ),
      ]);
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
