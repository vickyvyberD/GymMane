import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../catalog/needs.dart';
import '../l10n/l10n.dart';
import '../services/needs_rules.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

typedef FoodFlagLine = ({FoodMatch match, String text});

List<FoodFlagLine> foodFlagLines(List<FoodHit> hits, {bool named = true}) {
  bool diet(String id) => kNeedById[id]?.group == NeedGroup.diet;
  final inside = <String>{}, offDiet = <String>[], traces = <String>{}, check = <String>{};
  var unknown = false;
  for (final h in hits) {
    switch (h.match) {
      case FoodMatch.contains:
        if (diet(h.need) || h.tags.isEmpty) {
          offDiet.add(h.need);
        } else {
          inside.addAll(h.tags);
        }
      case FoodMatch.maybe:
        final own = kNeedById[h.need]?.contains ?? const <String>{};
        final found = h.tags.where(own.contains);
        if (found.isNotEmpty) {
          traces.addAll(found);
        } else if (h.tags.isNotEmpty) {
          check.addAll(h.tags.map(t.foodTagLabel));
        } else {
          final open = named || (kNeedById[h.need]?.isFood ?? true);
          check.add(open ? t.needLabel(h.need) : t.foodCheckYours);
        }
      case FoodMatch.notChecked:
        unknown = true;
      case FoodMatch.nothingFound:
        break;
    }
  }
  traces.removeAll(inside);
  String tags(Iterable<String> ids) => ids.map(t.foodTagLabel).join(', ');
  String needs(Iterable<String> ids) => ids.map(t.needLabel).join(', ');
  return [
    if (inside.isNotEmpty) (match: FoodMatch.contains, text: t.foodContains(tags(inside))),
    if (offDiet.isNotEmpty) (match: FoodMatch.contains, text: t.foodNotFor(needs(offDiet))),
    if (traces.isNotEmpty) (match: FoodMatch.maybe, text: t.foodMayContain(tags(traces))),
    if (check.isNotEmpty) (match: FoodMatch.maybe, text: t.foodCheckFor(check.join(', '))),
    if (unknown) (match: FoodMatch.notChecked, text: t.foodNotChecked),
  ];
}

(IconData, Color) _look(GymColors gc, FoodMatch match) => switch (match) {
  FoodMatch.contains => (PhosphorIconsFill.warningCircle, gc.danger),
  FoodMatch.maybe => (PhosphorIconsFill.warning, gc.warn),
  _ => (PhosphorIconsBold.question, gc.textSecondary),
};

class FoodFlagRow extends StatelessWidget {
  const FoodFlagRow({
    super.key,
    required this.hits,
    this.fontSize = 11,
    this.maxLines = 1,
    this.center = false,
  });

  final List<FoodHit> hits;
  final double fontSize;
  final int maxLines;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final lines = foodFlagLines(hits, named: false);
    if (lines.isEmpty) return const SizedBox.shrink();
    final gc = context.gc;
    final (icon, color) = _look(gc, lines.first.match);
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: Icon(icon, size: fontSize + 2, color: color),
            ),
          ),
          TextSpan(text: [for (final l in lines) l.text].join(' · ')),
        ],
      ),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: AppTheme.f(fontSize, weight: FontWeight.w700, color: gc.text, height: 1.2),
    );
  }
}

class FoodFlagBadge extends StatelessWidget {
  const FoodFlagBadge({super.key, required this.hits});

  final List<FoodHit> hits;

  @override
  Widget build(BuildContext context) {
    final lines = foodFlagLines(hits, named: false);
    if (lines.isEmpty) return const SizedBox.shrink();
    final gc = context.gc;
    final (icon, color) = _look(gc, lines.first.match);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: gc.bg, shape: BoxShape.circle),
      child: Icon(icon, size: 16, color: color, semanticLabel: [for (final l in lines) l.text].join(', ')),
    );
  }
}

class FoodFlagCard extends StatelessWidget {
  const FoodFlagCard({super.key, required this.hits, this.margin = EdgeInsets.zero});

  final List<FoodHit> hits;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final lines = foodFlagLines(hits);
    if (lines.isEmpty) return const SizedBox.shrink();
    final gc = context.gc;
    final checked = lines.any((l) => l.match != FoodMatch.notChecked);
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, l) in lines.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(_look(gc, l.match).$1, size: 17, color: _look(gc, l.match).$2),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l.text,
                    style: AppTheme.f(13.5, weight: FontWeight.w700, color: gc.text, height: 1.3),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Text(
            checked ? t.needsFoodCheck : t.foodNotCheckedHint,
            style: AppTheme.s(11.5, color: gc.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }
}
