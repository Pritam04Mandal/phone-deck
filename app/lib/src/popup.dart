import 'package:deck_ui/deck_ui.dart';
import 'package:flutter/widgets.dart';

import 'connection.dart';
import 'models.dart';

/// News from the computer, such as Claude Code being done. It drops in over any screen. A tap closes it.
class Popup extends StatelessWidget {
  const Popup(this.c, {super.key});
  final DeckConnection c;

  static const _most = 520.0; // wide
  static const _amber = Paint2(Color(0xFFFFB020), Color(0xFF1F0F00));

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context), news = c.news;
    return AnimatedSwitcher(
      duration: still ? Duration.zero : Motion.drop,
      reverseDuration: still ? Duration.zero : Motion.fade,
      switchInCurve: Motion.spring,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, at) => SlideTransition(
        position: at.drive(Tween(begin: const Offset(0, -1.3), end: .zero)),
        child: child,
      ),
      child: news == null
          ? const SizedBox(width: double.infinity)
          : Center(
              key: ObjectKey(news),
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _most),
                child: _card(DeckTheme.of(context), news),
              ),
            ),
    );
  }

  Widget _card(DeckTheme t, News news) {
    final (icon, paint) = switch (news.kind) {
      NewsKind.done => ('check', t.done),
      NewsKind.ask => ('chat', _amber),
      NewsKind.failed => ('cross', Paint2(t.hot.fill, t.hot.ink)),
    };
    return Semantics(
      liveRegion: true,
      button: true,
      hint: 'Close',
      child: GestureDetector(
        onTap: c.closeNews,
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.dark ? t.raised : t.surface,
            borderRadius: BorderRadius.circular(t.radius),
            boxShadow: [t.lift],
          ),
          child: Row(
            spacing: 14,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: paint.fill,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: DeckIcon(icon, size: 26, color: paint.ink),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      news.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.style(17, weight: 600),
                    ),
                    if (news.line.isNotEmpty)
                      Text(
                        news.line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.style(15, color: t.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
