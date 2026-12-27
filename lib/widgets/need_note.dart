import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../services/needs_rules.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

String needNames(Iterable<String> ids) => ids.map(t.needLabel).join(', ');

String traitNames(Iterable<String> ids) => ids.map((id) => t.traitLabel(id).toLowerCase()).join(', ');

IconData moveFitIcon(MoveFit fit) => switch (fit) {
  MoveFit.avoid => PhosphorIconsRegular.minusCircle,
  MoveFit.caution => PhosphorIconsRegular.warning,
  MoveFit.prefer => PhosphorIconsRegular.arrowUp,
  _ => PhosphorIconsRegular.info,
};

String moveFitTitle(MoveFit fit) => switch (fit) {
  MoveFit.avoid => t.moveLeftOut,
  MoveFit.caution => t.moveCareful,
  MoveFit.prefer => t.movePutFirst,
  _ => t.moveNotChecked,
};

class MoveNoteCard extends StatelessWidget {
  const MoveNoteCard({super.key, required this.exerciseId, this.margin = EdgeInsets.zero, this.color});

  final String exerciseId;
  final EdgeInsets margin;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final note = fit.moveNote(exerciseId);
    if (note.fit == MoveFit.neutral) return const SizedBox.shrink();
    final body = AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4);
    final unchecked = note.fit == MoveFit.notChecked;
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      decoration: BoxDecoration(color: color ?? gc.bgRaised, borderRadius: BorderRadius.circular(16)),
      child: MergeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(moveFitIcon(note.fit), size: 18, color: gc.text),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (unchecked)
                    Text(t.moveNotChecked, style: body)
                  else ...[
                    Text(
                      moveFitTitle(note.fit),
                      style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text),
                    ),
                    const SizedBox(height: 3),
                    Text(t.moveBecause(needNames(note.needs), traitNames(note.traits)), style: body),
                    if (note.fit == MoveFit.avoid) ...[
                      const SizedBox(height: 3),
                      Text(t.moveStillYours, style: body),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MoveNoteLine extends StatelessWidget {
  const MoveNoteLine({super.key, required this.exerciseId, this.top = 4});

  final String exerciseId;
  final double top;

  static bool shows(String exerciseId) => switch (fit.moveNote(exerciseId).fit) {
    MoveFit.avoid || MoveFit.caution => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    if (!shows(exerciseId)) return const SizedBox.shrink();
    final gc = context.gc;
    final note = fit.moveNote(exerciseId);
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(moveFitIcon(note.fit), size: 13, color: gc.text),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              '${moveFitTitle(note.fit)}: ${traitNames(note.traits)}',
              style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}
