import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../catalog/needs.dart';
import '../l10n/l10n.dart';
import '../services/food_library.dart';
import '../services/need_notes.dart';
import '../services/needs_rules.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/glass.dart';
import '../widgets/liquid_notch.dart';
import '../widgets/ui_kit.dart';
import 'settings_screen.dart';

const kNeedPages = ['food', 'joints', 'health', 'moving', 'cycle', 'mind'];

const _foodGroups = [NeedGroup.allergy, NeedGroup.intolerance, NeedGroup.diet];

const _otherWords = <String, String>{
  'milk': 'dairy cheese yogurt whey casein',
  'peanut': 'nuts groundnut',
  'treenut': 'nuts almond cashew walnut hazelnut pistachio',
  'shellfish': 'seafood prawn shrimp crab',
  'crustacean': 'shellfish shrimp lobster',
  'mollusc': 'shellfish mussel clam oyster squid',
  'wheat': 'gluten bread barley rye',
  'coeliac': 'celiac gluten wheat',
  'glutensens': 'wheat bread',
  'lactose': 'dairy milk',
  'soy': 'soya tofu',
  'sulphite': 'sulfite wine',
  'caffeine': 'coffee tea',
  'vegetarian': 'veggie meat',
  'vegan': 'plant based dairy meat',
  'nobeef': 'cow hindu',
  'noalcohol': 'beer wine',
  'shoulder': 'rotator cuff',
  'wrist': 'carpal tunnel grip tremor finger',
  'lowback': 'spine sciatica disc',
  'arthritis': 'rheumatoid joint',
  'hypermobile': 'eds bendy joint',
  'bone': 'fragile osteopenia',
  'asthma': 'breathing lungs inhaler',
  'bloodpressure': 'hypertension',
  'diabetes': 'sugar insulin glucose',
  'heart': 'cardiac',
  'kidney': 'renal dialysis',
  'fatigue': 'chronic tired exhaustion',
  'wheelchair': 'paraplegia amputee chair disabled legs',
  'balance': 'falls dizzy vertigo',
  'neuro': 'parkinson multiple sclerosis tremor shaking',
  'lowvision': 'sight eyes glaucoma',
  'periods': 'menstrual menstruation cramps endometriosis pms',
  'missedperiods': 'menstrual menstruation amenorrhea amenorrhoea reds',
  'pregnancy': 'pregnancy baby expecting',
  'postpartum': 'postnatal birth mother',
  'pelvicfloor': 'bladder incontinence',
  'menopause': 'hot flushes flashes',
  'anxiety': 'worry nervous',
  'lowmood': 'sad depressed mental',
  'stress': 'sleep insomnia tired work',
  'adhd': 'attention focus',
  'eating': 'anorexia bulimia binge',
};

String pageOfNeed(Need n) => n.isFood ? 'food' : n.group.name;

String needPageTitle(String page) => switch (page) {
  'food' => t.needsGroupFood,
  'joints' => t.needsGroupJoints,
  'health' => t.needsGroupHealth,
  'moving' => t.needsGroupMoving,
  'cycle' => t.needsGroupCycle,
  _ => t.needsGroupMind,
};

IconData needPageIcon(String page) => switch (page) {
  'food' => PhosphorIconsRegular.forkKnife,
  'joints' => PhosphorIconsRegular.bone,
  'health' => PhosphorIconsRegular.heartbeat,
  'moving' => PhosphorIconsRegular.wheelchair,
  'cycle' => PhosphorIconsRegular.drop,
  _ => PhosphorIconsRegular.brain,
};

int needsOnIn(String page) => activeNeeds(fit.needs).where((n) => pageOfNeed(n) == page).length;

List<Need> findNeeds(String query) {
  final words = foldText(
    query,
  ).split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)).where((w) => w.length > 1).toList();
  if (words.isEmpty) return const [];
  bool hit(String hay, String w) {
    if (hay.contains(w)) return true;
    if (w.length > 4 && w.endsWith('ies')) return hay.contains(w.substring(0, w.length - 3));
    return w.length > 3 && w.endsWith('s') && hay.contains(w.substring(0, w.length - 1));
  }

  final found = <String, int>{};
  for (final n in kNeeds) {
    final label = foldText(t.needLabel(n.id));
    final hay = '$label ${_otherWords[n.id] ?? ''} ${foldText(needPageTitle(pageOfNeed(n)))}';
    final score = words.where((w) => hit(hay, w)).length * 2 + (words.any((w) => hit(label, w)) ? 1 : 0);
    if (score == 0) continue;
    final id = n.parent ?? n.id;
    if (score > (found[id] ?? 0)) found[id] = score;
  }
  if (found.isEmpty) return const [];
  final all = found.values.any((s) => s >= words.length * 2);
  final kept = [
    for (final n in kNeeds)
      if (found[n.id] case final s? when !all || s >= words.length * 2)
        (need: n, score: s, seat: kNeeds.indexOf(n)),
  ]..sort((a, b) => a.score == b.score ? a.seat.compareTo(b.seat) : b.score.compareTo(a.score));
  return [for (final k in kept) k.need];
}

String needHint(Need n) {
  for (final note in fit.needNotesFor(n.id)) {
    if (note.kind == 'hint') return note.text;
  }
  if (n.diet != null) return t.needMarksDiet;
  final tags = {...n.contains, ...n.maybe};
  return tags.isEmpty ? '' : t.needMarksFood(tags.map(t.foodTagLabel).join(', '));
}

Future<void> openNeedLink(BuildContext context, String url) async {
  var ok = false;
  try {
    ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) {
    showNotchToast(context, t.cantOpenLink, icon: PhosphorIconsFill.warningCircle, accent: context.gc.warn);
  }
}

Widget needBox(GymColors gc, List<Widget> rows) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
  decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(26)),
  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
);

TextStyle _bodyStyle(GymColors gc) =>
    AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary, height: 1.45);

class NeedHead extends StatelessWidget {
  const NeedHead(this.label, {super.key, this.top = 20});

  final String label;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(6, top, 6, 10),
    child: Semantics(
      header: true,
      child: Text(
        label,
        style: AppTheme.f(14, weight: FontWeight.w700, color: context.gc.textSecondary),
      ),
    ),
  );
}

class NeedSwitch extends StatelessWidget {
  const NeedSwitch({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
    this.hint,
    this.icon,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final String? hint;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    void flip() {
      HapticFeedback.selectionClick();
      onTap();
    }

    return MergeSemantics(
      child: KeyTap(
        onTap: flip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: flip,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19, color: gc.textSecondary),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: AppTheme.f(15, weight: FontWeight.w600, color: gc.text, height: 1.25),
                        ),
                        if (hint != null) ...[const SizedBox(height: 3), Text(hint!, style: _bodyStyle(gc))],
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  TinySwitch(on: on),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NeedLinkRow extends StatelessWidget {
  const NeedLinkRow({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.hint,
    this.trailing,
    this.semantic,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final String? hint;
  final String? trailing;
  final String? semantic;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final quiet = icon == null;
    return Semantics(
      container: true,
      button: true,
      label: semantic,
      onTap: semantic == null ? null : onTap,
      excludeSemantics: semantic != null,
      child: KeyTap(
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: quiet ? kTapSize : 58),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: gc.textSecondary),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: AppTheme.f(
                            quiet ? 13.5 : 15,
                            weight: quiet ? FontWeight.w700 : FontWeight.w600,
                            color: quiet ? gc.accent : gc.text,
                            height: 1.25,
                          ),
                        ),
                        if (hint != null) ...[const SizedBox(height: 2), Text(hint!, style: _bodyStyle(gc))],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 10),
                    Text(
                      trailing!,
                      style: AppTheme.f(13, weight: FontWeight.w700, color: gc.text),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Icon(PhosphorIconsRegular.caretRight, size: 15, color: quiet ? gc.accent : gc.textTertiary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NeedTile extends StatelessWidget {
  const NeedTile({super.key, required this.need, this.child = false});

  final Need need;
  final bool child;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final on = fit.needs.contains(need.id);
    final label = t.needLabel(need.id);
    final hint = on ? needHint(need) : '';
    final below = [
      if (on)
        for (final n in kNeeds)
          if (n.parent == need.id) n,
    ];
    return Padding(
      padding: EdgeInsetsDirectional.only(start: child ? 18 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NeedSwitch(label: label, on: on, onTap: () => fit.setNeed(need.id, !on)),
          if (hint.isNotEmpty) Text(hint, style: _bodyStyle(gc)),
          if (on && (!child || NeedNotes.of(need.id).any((n) => n.kind != 'hint')))
            NeedLinkRow(
              label: t.needsMore,
              semantic: t.needsMoreOf(label),
              onTap: () => showNeedSheet(context, need),
            ),
          for (final n in below) NeedTile(need: n, child: true),
          if (on && (child || below.isNotEmpty)) const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class StreakSwitch extends StatelessWidget {
  const StreakSwitch({super.key});

  @override
  Widget build(BuildContext context) => NeedSwitch(
    icon: PhosphorIconsRegular.fire,
    label: t.showStreaks,
    hint: t.showStreaksHint,
    on: fit.showStreaks,
    onTap: () => fit.setShowStreaks(!fit.showStreaks),
  );
}

class _WithNotes extends StatefulWidget {
  const _WithNotes({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_WithNotes> createState() => _WithNotesState();
}

class _WithNotesState extends State<_WithNotes> {
  @override
  void initState() {
    super.initState();
    if (!NeedNotes.ready) {
      FoodLibrary.load().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: fit, builder: (context, _) => widget.builder(context));
}

class NeedsHome extends StatefulWidget {
  const NeedsHome({super.key});

  @override
  State<NeedsHome> createState() => _NeedsHomeState();
}

class _NeedsHomeState extends State<NeedsHome> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _clear(BuildContext context) async {
    final ok = await askConfirm(
      context,
      title: t.needsClearAsk,
      body: t.needsClearHint,
      confirmLabel: t.needsClear,
      danger: true,
    );
    if (!ok) return;
    fit.clearNeeds();
    if (context.mounted) {
      showNotchToast(context, t.needsCleared, icon: PhosphorIconsFill.checkCircle, accent: context.gc.sage);
    }
  }

  @override
  Widget build(BuildContext context) => _WithNotes(
    builder: (context) {
      final gc = context.gc;
      final query = _query.text.trim();
      return EnglishPart(child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.needsIntro,
            style: AppTheme.f(15, weight: FontWeight.w500, color: gc.text, height: 1.4),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(PhosphorIconsRegular.lockSimple, size: 15, color: gc.textSecondary),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(t.needsPrivacy, style: _bodyStyle(gc))),
            ],
          ),
          const SizedBox(height: 16),
          SearchField(
            controller: _query,
            hint: t.needsSearch,
            color: gc.bgRaised,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          if (query.isEmpty) ..._pages(context, gc) else ..._found(gc, query),
        ],
      ));
    },
  );

  List<Widget> _found(GymColors gc, String query) {
    final found = findNeeds(query);
    return [
      if (found.isEmpty)
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
            child: Text(
              t.needsNoMatch(query),
              style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
            ),
          ),
        )
      else
        needBox(gc, [for (final n in found) NeedTile(key: ValueKey(n.id), need: n)]),
    ];
  }

  List<Widget> _pages(BuildContext context, GymColors gc) => [
    needBox(gc, [
      for (final page in kNeedPages)
        NeedLinkRow(
          icon: needPageIcon(page),
          label: needPageTitle(page),
          hint: page == 'food' ? t.needsGroupFoodHint : null,
          trailing: switch (needsOnIn(page)) {
            0 => null,
            final n => t.needsOn(n),
          },
          onTap: () => SettingsScreen.open('needs-$page'),
        ),
    ]),
    const SizedBox(height: 12),
    needBox(gc, [
      NeedLinkRow(
        icon: PhosphorIconsRegular.lifebuoy,
        label: t.supportTitle,
        hint: t.supportHint,
        onTap: () => SettingsScreen.open('needs-support'),
      ),
      const StreakSwitch(),
    ]),
    if (fit.needs.isNotEmpty) ...[
      const SizedBox(height: 12),
      needBox(gc, [
        NeedLinkRow(
          icon: PhosphorIconsRegular.eraser,
          label: t.needsClear,
          hint: t.needsClearHint,
          onTap: () => _clear(context),
        ),
      ]),
    ],
    const SizedBox(height: 16),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(t.needsNotAdvice, style: _bodyStyle(gc)),
    ),
  ];
}

class EnglishPart extends StatelessWidget {
  const EnglishPart({super.key, required this.child, this.notice = true});

  final Widget child;
  final bool notice;

  static bool get _backwards =>
      isRtlLanguage && !RegExp('[\u0590-\u08FF]').hasMatch(t.needsTitle);

  @override
  Widget build(BuildContext context) {
    final body = appLanguage == 'en' || !notice
        ? child
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
                child: Text(t.needsEnglishOnly, style: _bodyStyle(context.gc)),
              ),
              child,
            ],
          );
    return _backwards ? Directionality(textDirection: TextDirection.ltr, child: body) : body;
  }
}

class NeedsPage extends StatelessWidget {
  const NeedsPage({super.key, required this.page});

  final String page;

  Widget _group(GymColors gc, bool Function(Need n) mine) => needBox(gc, [
    for (final n in kNeeds)
      if (n.parent == null && mine(n)) NeedTile(key: ValueKey(n.id), need: n),
  ]);

  @override
  Widget build(BuildContext context) => _WithNotes(
    builder: (context) {
      final gc = context.gc;
      return EnglishPart(child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (page == 'food') ...[
            Text(t.needsFoodCheck, style: _bodyStyle(gc)),
            for (final (i, g) in _foodGroups.indexed) ...[
              NeedHead(switch (g) {
                NeedGroup.allergy => t.needsFoodAllergies,
                NeedGroup.intolerance => t.needsFoodSensitive,
                _ => t.needsFoodDiet,
              }, top: i == 0 ? 16 : 22),
              _group(gc, (n) => n.group == g),
            ],
          ] else
            _group(gc, (n) => pageOfNeed(n) == page),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(t.needsNotAdvice, style: _bodyStyle(gc)),
          ),
        ],
      ));
    },
  );
}

void showNeedSheet(BuildContext context, Need need) {
  showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheet) => _NeedSheet(need: need),
  );
}

class _NeedSheet extends StatelessWidget {
  const _NeedSheet({required this.need});

  final Need need;

  Iterable<NeedNote> _notes(String kind) => fit.needNotesFor(need.id).where((n) => n.kind == kind);

  List<Widget> _stops(GymColors gc) {
    final stops = _notes('stop').toList();
    if (stops.isEmpty) return const [];
    return [
      NeedHead(t.needStop, top: 18),
      for (final (urgency, title, icon) in [
        ('now', t.needStopNow, PhosphorIconsFill.phoneCall),
        ('today', t.needStopToday, PhosphorIconsRegular.firstAid),
        ('soon', t.needStopSoon, PhosphorIconsRegular.calendarCheck),
      ])
        if (stops.where((n) => n.detail == urgency).toList() case final lines when lines.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
            decoration: BoxDecoration(
              color: gc.bgRaised2,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: urgency == 'now' ? gc.text : Colors.transparent, width: 1.6),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: urgency == 'now' ? gc.text : gc.textSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTheme.f(
                          urgency == 'now' ? 16 : 14.5,
                          weight: FontWeight.w800,
                          color: gc.text,
                          height: 1.25,
                        ),
                      ),
                      for (final n in lines) ...[
                        const SizedBox(height: 6),
                        Text(
                          n.text,
                          style: AppTheme.f(14, weight: FontWeight.w500, color: gc.text, height: 1.4),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
    ];
  }

  List<Widget> _changes(GymColors gc) {
    final hint = needHint(need);
    final lists = [
      (t.needLeftOut, need.avoid),
      (t.needFlagged, need.caution),
      (t.needPutFirst, need.prefer),
    ].where((l) => l.$2.isNotEmpty);
    if (hint.isEmpty && lists.isEmpty) return const [];
    return [
      NeedHead(t.needChanges),
      if (hint.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            hint,
            style: AppTheme.f(14, weight: FontWeight.w500, color: gc.text, height: 1.4),
          ),
        ),
      for (final (title, traits) in lists)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.f(13, weight: FontWeight.w700, color: gc.text),
                ),
                const SizedBox(height: 2),
                Text(traits.map(t.traitLabel).join(', '), style: _bodyStyle(gc)),
              ],
            ),
          ),
        ),
      if (need.askFirst) ...[
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 6),
            Icon(PhosphorIconsRegular.chatCircle, size: 18, color: gc.text),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                t.needAskFirst,
                style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text, height: 1.35),
              ),
            ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _tips(BuildContext context, GymColors gc) {
    final tips = _notes('tip').toList();
    if (tips.isEmpty) return const [];
    return [
      NeedHead(t.needTips),
      for (final n in tips)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                n.text,
                style: AppTheme.f(14, weight: FontWeight.w500, color: gc.text, height: 1.4),
              ),
              if (n.source.isNotEmpty) _source(context, gc, n),
            ],
          ),
        ),
    ];
  }

  Widget _source(BuildContext context, GymColors gc, NeedNote n) {
    final text = Text(
      t.needSource(n.source),
      style: AppTheme.f(
        12.5,
        weight: FontWeight.w600,
        color: n.url.isEmpty ? gc.textSecondary : gc.accent,
        height: 1.3,
      ),
    );
    if (n.url.isEmpty) return Padding(padding: const EdgeInsets.only(top: 4), child: text);
    return Semantics(
      link: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => openNeedLink(context, n.url),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kTapSize),
          child: Row(
            children: [
              Expanded(child: text),
              const SizedBox(width: 8),
              Icon(PhosphorIconsBold.arrowUpRight, size: 13, color: gc.accent),
            ],
          ),
        ),
      ),
    );
  }

  static String? _foodName(String id) {
    final name = FoodLibrary.byId(id)?.nameFor(appLanguage) ?? '';
    return name.isEmpty ? null : name;
  }

  List<Widget> _swaps(GymColors gc) {
    final on = {...fit.needs, need.id};
    bool clear(String food) => foodHitsFor(
      on,
      food,
      FoodLibrary.tagsOf(food),
    ).every((h) => h.match != FoodMatch.contains && h.match != FoodMatch.maybe);
    final rows = [
      for (final n in _notes('swap'))
        (
          title: n.text,
          foods: [
            for (final id in n.foods)
              if (clear(id)) ?_foodName(id),
          ],
        ),
    ].where((r) => r.foods.isNotEmpty);
    if (rows.isEmpty) return const [];
    return [
      NeedHead(t.needSwaps),
      for (final r in rows)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.title, style: _bodyStyle(gc)),
                const SizedBox(height: 2),
                Text(
                  r.foods.join(', '),
                  style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text, height: 1.35),
                ),
              ],
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(t.needSwapsHint, style: _bodyStyle(gc)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => _WithNotes(
    builder: (context) {
      final gc = context.gc;
      return Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        padding: sheetPad(context),
        decoration: sheetDecoration(gc),
        child: SheetScroll(
          child: EnglishPart(notice: false, child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 18),
              SheetTitle(t.needLabel(need.id), subtitle: appLanguage == 'en' ? null : t.needsEnglishOnly),
              ..._stops(gc),
              if (need.group == NeedGroup.mind) ...[
                const SizedBox(height: 4),
                needBox(gc, [
                  NeedLinkRow(
                    icon: PhosphorIconsRegular.lifebuoy,
                    label: t.supportTitle,
                    hint: t.supportHint,
                    onTap: () {
                      Navigator.of(context).pop();
                      SettingsScreen.open('needs-support');
                    },
                  ),
                ]),
              ],
              ..._changes(gc),
              ..._tips(context, gc),
              ..._swaps(gc),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(t.needsNotAdvice, style: _bodyStyle(gc)),
              ),
            ],
          )),
        ),
      );
    },
  );
}
