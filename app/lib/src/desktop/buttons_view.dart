import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'config.dart';
import 'desk.dart';
import 'grid.dart';
import 'kit.dart';

/// The button editor: pages, the buttons of one page, and what the chosen one does.
class ButtonsView extends StatelessWidget {
  const ButtonsView(this.desk, {super.key});
  final Desk desk;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        SizedBox(width: 200, child: _Pages(desk)),
        Expanded(child: _Page(desk)),
        SizedBox(
          width: 320,
          child: desk.button == null ? const SizedBox() : _Editor(desk),
        ),
      ],
    ),
  );
}

class _Pages extends StatelessWidget {
  const _Pages(this.desk);
  final Desk desk;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Panel(
      padding: const EdgeInsets.all(14),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
            child: Text(
              'Pages',
              style: t.style(15, weight: 600, color: t.muted),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: desk.pages.length,
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (_, i) => _page(t, i, desk.pages[i]),
            ),
          ),
          const SizedBox(height: 16),
          if (desk.page < desk.pages.length) ..._actions(),
          DeskButton(
            'Add a page',
            icon: 'plus',
            height: 48,
            onTap: () => desk.go(Section.templates),
          ),
        ],
      ),
    );
  }

  /// For the open page.
  List<Widget> _actions() {
    final hidden = desk.pages[desk.page].hidden;
    return [
      DeskButton(
        hidden ? 'Show on phone' : 'Hide on phone',
        onTap: hidden || desk.canLeave ? () => desk.hidePage(!hidden) : null,
      ),
      const SizedBox(height: 8),
      SureButton(
        key: ValueKey('delete ${desk.page}'),
        'Delete page',
        bare: false,
        height: 46,
        onTap: desk.canLeave ? desk.deletePage : null,
      ),
      const SizedBox(height: 8),
    ];
  }

  Widget _page(DeckTheme t, int i, PageSpec p) {
    final on = i == desk.page, n = p.buttons.length;
    return Press(
      onTap: () => desk.choosePage(i),
      selected: on,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: on ? t.raised : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.style(
                  17,
                  weight: 600,
                  color: p.hidden ? t.muted : t.text,
                ),
              ),
            ),
            Text(
              p.hidden
                  ? 'Hidden'
                  : n == 1
                  ? '1 button'
                  : '$n buttons',
              style: t.style(14, color: t.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page(this.desk);
  final Desk desk;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final name = desk.page < desk.pages.length
        ? desk.pages[desk.page].name
        : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          children: [
            Expanded(
              child: _PageTitle(
                key: ValueKey(desk.page),
                name,
                onRename: desk.renamePage,
              ),
            ),
            const SizedBox(width: 10),
            Segments(
              items: {for (final l in Look.values) l: l.label},
              value: desk.look,
              onChanged: desk.setLook,
              size: 15,
            ),
          ],
        ),
        Expanded(child: ButtonGrid(desk)),
        if (desk.boxes case final b?) _Boxes(desk, b),
        Text(
          'Drag a button to move it. Live tiles sit around these on the phone.',
          style: t.style(15, color: t.muted),
        ),
      ],
    );
  }
}

/// Podman or Docker, and which container, for every button of the page at once.
class _Boxes extends StatelessWidget {
  const _Boxes(this.desk, this.boxes);
  final Desk desk;
  final Boxes boxes;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      radius: 20,
      child: Row(
        spacing: 12,
        children: [
          Segments(
            items: engines,
            value: boxes.engine,
            onChanged: (v) => desk.changeBoxes(engine: v),
            size: 15,
          ),
          if (boxes.name.isNotEmpty) ...[
            Text('Container', style: t.style(15, color: t.muted)),
            Expanded(
              child: Field(
                key: ValueKey('container ${desk.page}'),
                label: 'Container',
                value: boxes.name,
                onDone: (v) => desk.changeBoxes(name: v),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The name of the page. The pencil turns it into a box to type in.
class _PageTitle extends StatefulWidget {
  const _PageTitle(this.name, {super.key, required this.onRename});
  final String name;
  final ValueChanged<String> onRename;

  @override
  State<_PageTitle> createState() => _PageTitleState();
}

class _PageTitleState extends State<_PageTitle> {
  bool _typing = false;

  @override
  Widget build(BuildContext context) {
    if (_typing) {
      return Field(
        label: 'Name of the page',
        value: widget.name,
        title: true,
        now: true,
        onDone: (v) {
          setState(() => _typing = false);
          if (v.trim().isNotEmpty) widget.onRename(v);
        },
      );
    }
    final t = DeckTheme.of(context);
    return Row(
      children: [
        Flexible(child: Heading(widget.name, size: 28)),
        const SizedBox(width: 2),
        Press(
          onTap: () => setState(() => _typing = true),
          label: 'Rename the page',
          child: SizedBox.square(
            dimension: 44,
            child: Center(child: DeckIcon('pencil', size: 20, color: t.muted)),
          ),
        ),
      ],
    );
  }
}

class _Editor extends StatelessWidget {
  const _Editor(this.desk);
  final Desk desk;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    final b = desk.button!, act = desk.act, kind = act.kind;
    // Boxes start again for another button, so nothing typed for one ends up in the next.
    Key of(String box) => ValueKey('$box ${b.id} ${desk.system} $kind');
    return Panel(
      padding: EdgeInsets.zero,
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 15,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      Labelled(
                        'Icon',
                        child: IconPick(
                          value: b.icon,
                          onChanged: (v) => desk.change((b) => b.but(icon: v)),
                        ),
                      ),
                      Expanded(
                        child: Labelled(
                          'Name',
                          child: Field(
                            key: ValueKey('name ${b.id}'),
                            label: 'Name',
                            value: b.label,
                            onChanged: (v) =>
                                desk.change((b) => b.but(label: v)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Labelled('Colour', child: _colours(t, b)),
                  Labelled(
                    'What it does',
                    child: Pick(
                      label: 'What it does',
                      items: {for (final k in Kind.values) k: k.label},
                      value: kind,
                      onChanged: desk.changeKind,
                    ),
                  ),
                  Labelled(
                    'Which computers',
                    child: Segments(
                      items: {for (final s in System.values) s: s.label},
                      value: desk.system,
                      onChanged: desk.chooseSystem,
                      size: 14,
                      wide: true,
                    ),
                  ),
                  Labelled(
                    kind.field,
                    child: kind.choices != null
                        ? Pick(
                            label: kind.field,
                            items: kind.choices!,
                            value: act.value,
                            onChanged: (v) => desk.changeAct(act.but(value: v)),
                          )
                        : Field(
                            key: of('value'),
                            label: kind.field,
                            value: act.value,
                            hint: kind.example,
                            onChanged: (v) =>
                                desk.changeAct(desk.act.but(value: v)),
                          ),
                  ),
                  if (kind == Kind.run)
                    Labelled(
                      'Run it in this folder',
                      child: Field(
                        key: of('folder'),
                        label: 'Run it in this folder',
                        value: act.dir,
                        hint: '~',
                        onChanged: (v) => desk.changeAct(desk.act.but(dir: v)),
                      ),
                    ),
                  SwitchLine(
                    'Needs a second tap',
                    detail: 'For anything risky',
                    size: 16,
                    on: b.confirm,
                    onChanged: (v) => desk.change((b) => b.but(confirm: v)),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 15,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: DeskButton(
                        'Test',
                        height: 50,
                        onTap: b.on(desk.state!.system) == null
                            ? null
                            : desk.tryButton,
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: DeskButton(
                        'Save button',
                        tone: Tone.main,
                        height: 50,
                        onTap: desk.unsaved ? desk.saveButton : null,
                      ),
                    ),
                  ],
                ),
                SureButton(
                  key: ValueKey('delete ${b.id}'),
                  'Delete button',
                  onTap: desk.deleteButton,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _colours(DeckTheme t, Spec b) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (final c in const ['blue', 'green', 'orange', 'pink', 'cyan', 'dark'])
        Press(
          onTap: () => desk.change((b) => b.but(color: c)),
          label: '${c[0].toUpperCase()}${c.substring(1)}',
          selected: c == b.color,
          child: CustomPaint(
            foregroundPainter: c == b.color
                ? Ring(t.text, 14, away: 2, width: 3)
                : null,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: t.key(c).fill,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Shows the icon, and opens a list of all of them.
class IconPick extends StatelessWidget {
  const IconPick({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  static const _across = 6, _cell = 44.0;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Dropdown(
      list: (close) => SizedBox(
        width: _across * _cell,
        child: Wrap(
          children: [
            for (final i in buttonIcons)
              Press(
                onTap: () {
                  close();
                  onChanged(i);
                },
                radius: 12,
                label: i,
                selected: i == value,
                child: Container(
                  width: _cell,
                  height: _cell,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == value ? t.main.fill : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DeckIcon(i, color: i == value ? t.main.ink : t.text),
                ),
              ),
          ],
        ),
      ),
      child: (toggle) => Press(
        onTap: toggle,
        radius: 12,
        label: 'Icon, $value',
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(12),
          ),
          child: DeckIcon(value, color: t.text),
        ),
      ),
    );
  }
}
