import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'desk.dart';
import 'kit.dart';

/// Every press of the last 7 days, and what came of the chosen one.
class ActivityView extends StatelessWidget {
  const ActivityView(this.desk, {super.key});
  final Desk desk;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 18,
    children: [
      Row(
        spacing: 10,
        children: [
          const Expanded(
            child: Heading(
              'Activity',
              detail: 'Every press from every phone. Kept on this computer for 7 days.',
            ),
          ),
          Segments(
            items: const {false: 'All', true: 'Failed'},
            value: desk.failedOnly,
            onChanged: desk.showFailed,
          ),
          SureButton(
            'Clear list',
            height: 46,
            bare: false,
            tone: Tone.quiet,
            onTap: desk.clearActivity,
          ),
        ],
      ),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            Expanded(child: _List(desk)),
            if (desk.entry case final e?)
              SizedBox(width: 330, child: _Details(desk, e)),
          ],
        ),
      ),
    ],
  );
}

/// The shares of the width that the columns take.
const _columns = [33, 23, 17, 11, 16];

Widget _cells(List<Widget> cells) => Row(
  children: [
    for (final (i, c) in cells.indexed)
      Expanded(
        flex: _columns[i],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: c,
        ),
      ),
  ],
);

class _List extends StatelessWidget {
  const _List(this.desk);
  final Desk desk;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context), list = desk.shownActivity;
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 42,
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.dashes)),
            ),
            child: _cells([
              for (final h in const [
                'Button',
                'Phone',
                'Result',
                'Took',
                'Time',
              ])
                Text(h, style: t.style(14, weight: 600, color: t.muted)),
            ]),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Text(
                      desk.failedOnly
                          ? 'Nothing failed in the last 7 days.'
                          : 'Nothing was pressed in the last 7 days.',
                      style: t.style(16, color: t.muted),
                    ),
                  )
                : ListView.builder(
                    itemCount: list.length,
                    itemExtent: 67,
                    itemBuilder: (_, i) => _row(t, list[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(DeckTheme t, Entry e) {
    final on = identical(e, desk.entry);
    Widget text(String s, {int weight = 500, Color? color, double size = 16}) =>
        Text(
          s,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.style(size, weight: weight, color: color),
        );
    final result = e.ok ? t.good : t.bad;
    return Press(
      onTap: () => desk.showEntry(e),
      selected: on,
      child: Container(
        decoration: BoxDecoration(
          color: on ? t.raised : null,
          borderRadius: on ? BorderRadius.circular(14) : null,
          border: on ? null : Border(bottom: BorderSide(color: t.raised)),
        ),
        child: _cells([
          Row(
            spacing: 12,
            children: [
              _Picture(desk, e, size: 42, radius: 13, icon: 22),
              Expanded(child: text(e.button, size: 17, weight: 600)),
            ],
          ),
          text(e.phone),
          Row(
            spacing: 6,
            children: [
              DeckIcon(e.ok ? 'tick' : 'cross', size: 18, color: result),
              Flexible(
                child: text(
                  e.ok ? 'Worked' : 'Failed',
                  weight: 600,
                  color: result,
                ),
              ),
            ],
          ),
          text('${(e.ms / 1000).toStringAsFixed(1)} s'),
          text(when(e.time)),
        ]),
      ),
    );
  }
}

/// The button as it looks now. A deleted one is a plain square.
class _Picture extends StatelessWidget {
  const _Picture(
    this.desk,
    this.e, {
    required this.size,
    required this.radius,
    required this.icon,
  });
  final Desk desk;
  final Entry e;
  final double size, radius, icon;

  @override
  Widget build(BuildContext context) {
    final b = desk.find(e.id);
    final look = DeckTheme.of(context).key(b?.color ?? 'dark');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: look.fill,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: DeckIcon(b?.icon ?? 'square', size: icon, color: look.ink),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.desk, this.e);
  final Desk desk;
  final Entry e;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context), b = desk.find(e.id);
    final act = b?.on(desk.state!.system);
    final out = e.output.trim().isEmpty ? e.line : e.output.trimRight();
    return Panel(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 16,
            children: [
              _Picture(desk, e, size: 68, radius: 20, icon: 36),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 5,
                  children: [
                    Text(
                      e.button,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.style(25, weight: 700, height: 1.1),
                    ),
                    Text(
                      e.ok ? 'Worked' : 'Failed',
                      style: t.style(
                        17,
                        weight: 600,
                        color: e.ok ? t.good : t.bad,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Pressed on ${e.phone} at ${when(e.time)}',
            style: t.style(16, color: t.muted, height: 1.45),
          ),
          if (act != null) ...[
            const SizedBox(height: 18),
            // The log keeps no commands, so this is the button as it is set up today.
            Labelled(
              'What it does',
              child: Text(
                act.summary,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: mono(16, t.text),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text('What came back', style: t.style(14, color: t.muted)),
          const SizedBox(height: 7),
          Expanded(
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: t.output,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SingleChildScrollView(
                key: ValueKey(e.time),
                padding: const EdgeInsets.all(16),
                child: Text(
                  out.isEmpty ? 'Nothing' : out,
                  style: mono(14, const Color(0xFFDDE2EA), height: 1.6),
                ),
              ),
            ),
          ),
          if (b != null) ...[
            const SizedBox(height: 18),
            DeskButton('Edit this button', height: 50, onTap: desk.editEntry),
          ],
        ],
      ),
    );
  }
}
