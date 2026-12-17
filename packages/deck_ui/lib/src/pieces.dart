import 'package:flutter/widgets.dart';

import 'deck_icon.dart';
import 'lit.dart';

/// The wide button at the bottom of a screen.
class WideButton extends StatelessWidget {
  const WideButton(
    this.label, {
    super.key,
    required this.onPress,
    this.main = true,
  });

  final String label;
  final VoidCallback? onPress;
  final bool main;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPress != null,
    child: GestureDetector(
      onTap: onPress,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        width: double.infinity,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: main ? Lit.text : Lit.surface,
          borderRadius: BorderRadius.circular(Lit.radius),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Lit.style(
            17,
            weight: 600,
            color: main ? Lit.background : Lit.text,
          ),
        ),
      ),
    ),
  );
}

/// A numbered instruction.
class StepCard extends StatelessWidget {
  const StepCard(this.number, this.title, this.text, {super.key});

  final int number;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Lit.surface,
      borderRadius: BorderRadius.circular(Lit.radius),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Lit.raised,
            shape: BoxShape.circle,
          ),
          child: Text('$number', style: Lit.style(18, weight: 700)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Lit.style(18, weight: 600)),
              const SizedBox(height: 4),
              Text(text, style: Lit.style(15, color: Lit.muted, height: 1.45)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A short status with an icon.
class StatusRow extends StatelessWidget {
  const StatusRow(
    this.text, {
    super.key,
    this.icon = 'usb',
    this.color = Lit.text,
  });

  final String text;
  final String icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Lit.surface,
        borderRadius: BorderRadius.circular(Lit.radius),
      ),
      child: Row(
        children: [
          DeckIcon(icon, size: 26, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: Lit.style(16, weight: 600, color: color)),
          ),
        ],
      ),
    ),
  );
}
