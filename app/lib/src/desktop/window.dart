import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import '../settings.dart' show Mode;
import 'activity_view.dart';
import 'buttons_view.dart';
import 'desk.dart';
import 'kit.dart';
import 'phones_view.dart';
import 'prefs_view.dart';
import 'templates_view.dart';

DeckTheme deskTheme(Mode mode, Brightness system) {
  final b = switch (mode) {
    Mode.system => system,
    Mode.light => Brightness.light,
    Mode.dark => Brightness.dark,
  };
  return b == Brightness.dark ? DeckTheme.deskDark : DeckTheme.deskLight;
}

/// What every window of Phone Deck needs around it: theme, text and a layer for lists that open.
class DeskApp extends StatefulWidget {
  const DeskApp(this.desk, {super.key, required this.child, this.onTheme});
  final Desk desk;
  final Widget child;
  final ValueChanged<bool>? onTheme; // true for dark

  @override
  State<DeskApp> createState() => _DeskAppState();
}

class _DeskAppState extends State<DeskApp> {
  bool? _dark;
  late final _page = OverlayEntry(builder: (_) => widget.child);

  @override
  void dispose() {
    _page
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Phone Deck',
    color: DeckTheme.deskDark.background,
    debugShowCheckedModeBanner: false,
    builder: (context, _) => ListenableBuilder(
      listenable: widget.desk,
      builder: (context, child) {
        final t = deskTheme(
          widget.desk.mode,
          MediaQuery.platformBrightnessOf(context),
        );
        if (t.dark != _dark) widget.onTheme?.call(_dark = t.dark);
        return ThemeFade(
          theme: t,
          child: DefaultTextStyle(style: t.style(16), child: child!),
        );
      },
      child: Overlay(initialEntries: [_page]),
    ),
  );
}

/// The main window.
class DeskView extends StatelessWidget {
  const DeskView(this.desk, {super.key});
  final Desk desk;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: desk,
    builder: (context, _) => ColoredBox(
      color: DeckTheme.of(context).background,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                _Header(desk),
                Expanded(child: FocusTraversalGroup(child: _body())),
              ],
            ),
          ),
          if (desk.toast case final toast?)
            Positioned(
              left: 24,
              right: 24,
              bottom: 40,
              child: Center(child: _Toast(toast.text, ok: toast.ok)),
            ),
        ],
      ),
    ),
  );

  Widget _body() {
    if (!desk.running) return _Stopped(desk);
    final state = desk.state;
    if (state == null) return const SizedBox();
    final needsConfig =
        desk.section == Section.buttons || desk.section == Section.templates;
    if (state.config == null && needsConfig) {
      return _Notice('config.json has a mistake in it', state.problem);
    }
    return switch (desk.section) {
      Section.buttons => ButtonsView(desk),
      Section.templates => TemplatesView(desk),
      Section.phones => PhonesView(desk),
      Section.activity => ActivityView(desk),
      Section.settings => PrefsView(desk),
    };
  }
}

class _Header extends StatelessWidget {
  const _Header(this.desk);
  final Desk desk;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          const Logo(),
          const SizedBox(width: 12),
          Text('Phone Deck', style: t.style(21, weight: 700)),
          const SizedBox(width: 28),
          for (final s in Section.values) ...[
            _tab(t, s),
            const SizedBox(width: 4),
          ],
          const SizedBox(width: 12),
          Expanded(child: _status(t)),
        ],
      ),
    );
  }

  Widget _tab(DeckTheme t, Section s) {
    final on = s == desk.section;
    final ink = on ? t.main.ink : t.text;
    return Press(
      onTap: () => desk.go(s),
      selected: on,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: on ? t.main.fill : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          spacing: 9,
          children: [
            DeckIcon(s.icon, size: 20, color: ink),
            Text(s.label, style: t.style(16, weight: 600, color: ink)),
          ],
        ),
      ),
    );
  }

  Widget _status(DeckTheme t) {
    final state = desk.state;
    if (state == null || !desk.running) return const SizedBox();
    final on = state.connected;
    final (icon, text, color) = state.paused
        ? ('stop', 'Buttons are paused', amber(t))
        : switch (on.length) {
            0 => ('offline', 'No phone connected', t.muted),
            1 => ('phone', '${on.first.name} connected by USB', t.good),
            final n => ('phone', '$n phones connected by USB', t.good),
          };
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: 8,
      children: [
        DeckIcon(icon, size: 20, color: color),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.style(15, color: color),
          ),
        ),
      ],
    );
  }
}

/// A short message that goes away by itself.
class _Toast extends StatelessWidget {
  const _Toast(this.text, {required this.ok});
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: 640),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: t.main.fill,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [t.lift],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          DeckIcon(ok ? 'tick' : 'cross', size: 20, color: t.main.ink),
          Flexible(
            child: StatusLine(
              text,
              lines: 3,
              style: t.style(16, weight: 600, color: t.main.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown while nothing answers in the background.
class _Stopped extends StatelessWidget {
  const _Stopped(this.desk);
  final Desk desk;

  @override
  Widget build(BuildContext context) => desk.starting
      ? const _Notice('Starting', 'This takes a moment.')
      : _Notice(
          'Phone Deck is not running',
          'Your phone can’t press buttons until it starts.',
          child: DeskButton(
            'Start Phone Deck',
            tone: Tone.main,
            onTap: desk.startService,
          ),
        );
}

class _Notice extends StatelessWidget {
  const _Notice(this.title, this.text, {this.child});
  final String title, text;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = DeckTheme.of(context);
    return Center(
      child: SizedBox(
        width: 480,
        child: Panel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Heading(title, size: 24),
              Text(text, style: t.style(16, color: t.muted, height: 1.45)),
              ?child,
            ],
          ),
        ),
      ),
    );
  }
}
