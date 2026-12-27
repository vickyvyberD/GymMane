import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../catalog/exercise_catalog.dart';
import '../l10n/l10n.dart';
import '../models/exercise.dart';
import '../services/needs_rules.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/body_map.dart';
import '../widgets/exercise_media.dart';
import '../widgets/exercise_preview.dart';
import '../widgets/svg_icon.dart';
import '../widgets/glass.dart';
import '../widgets/need_note.dart';
import '../widgets/ui_kit.dart';
import 'exercises_screen.dart' show showCreateExerciseSheet;

class TrainScreen extends StatefulWidget {
  const TrainScreen({super.key});

  @override
  State<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends State<TrainScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _q = '';
  String? _gear;
  String? _muscle;

  void _clearSearch() {
    _searchCtrl.clear();
    setState(() => _q = '');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final review = fit.trainStep == 'review';
    final bar = _barHeight(context);
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                RoundBtn(
                    icon: Ic.closeThin,
                    label: MaterialLocalizations.of(context).closeButtonLabel,
                    onTap: fit.closeTrain),
                Flexible(
                  child: Text(titleCase(t.train), style: AppTheme.f(18, weight: FontWeight.w800, color: gc.text)),
                ),
                const SizedBox(width: kTapSize),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20, 20, 20, review ? bar : 12),
                    child: review ? _review(context, gc) : _select(context, gc),
                  ),
                ),
                if (review) ...[
                  Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: EdgeBlur(top: false, height: bar, sigma: 11, shade: fit.easierToday ? 0.9 : 0.7)),
                  Positioned(left: 0, right: 0, bottom: 0, child: _startBar(context, gc)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  double _barHeight(BuildContext context) {
    if (bigText(context)) return fit.easierToday ? 400 : 210;
    return fit.easierToday ? 220 : 164;
  }

  Widget _startBar(BuildContext context, GymColors gc) {
    final n = fit.sessionPicks.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 14 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _easierRow(gc),
        const SizedBox(height: 8),
        PrimaryButton(
          label: n == 0 ? t.pickAnExercise : t.startCount(n),
          bg: n == 0 ? gc.bgRaised2 : gc.ember,
          fg: n == 0 ? gc.textSecondary : gc.onEmber,
          onTap: fit.startSession,
        ),
      ]),
    );
  }

  Widget _easierRow(GymColors gc) {
    final on = fit.easierToday;
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => fit.setEasierToday(!on),
        child: Container(
          constraints: const BoxConstraints(minHeight: kTapSize),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: gc.bgRaised,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: gc.border),
          ),
          child: Row(children: [
            Icon(PhosphorIconsRegular.feather, size: 17, color: gc.textSecondary),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.easierToday, style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
                if (on) ...[
                  const SizedBox(height: 2),
                  Text(t.easierTodayHint,
                      style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary, height: 1.3)),
                ],
              ]),
            ),
            const SizedBox(width: 12),
            TinySwitch(on: on),
          ]),
        ),
      ),
    );
  }

  Widget _picksNote(GymColors gc, String title, String hint) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(16)),
        child: MergeSemantics(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(PhosphorIconsRegular.info, size: 18, color: gc.text),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text)),
                const SizedBox(height: 3),
                Text(hint, style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4)),
              ]),
            ),
          ]),
        ),
      );

  List<String> _leftOutMuscles() => [
        if (fit.trainKind == null)
          for (final m in fit.selectedMuscles)
            if (fit.getFilteredExercises([m]).where((e) => e.primary == m).toList() case final mine
                when mine.isNotEmpty && mine.every((e) => fit.moveNote(e.id).fit == MoveFit.avoid))
              m,
      ];

  Widget _select(BuildContext context, GymColors gc) {
    final hasSel = fit.selectedMuscles.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.step1.toUpperCase(),
            style: AppTheme.f(10.5,
                weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.5)),
        const SizedBox(height: 4),
        Text(titleCase(t.chooseFocus), style: AppTheme.f(28, weight: FontWeight.w800, color: gc.text)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: gc.bgRaised,
            borderRadius: BorderRadius.circular(22),
          ),
          child: BodyMap(
            selected: fit.selectedMuscles.toSet(),
            onToggle: fit.toggleMuscle,
          ),
        ),
        const SizedBox(height: 6),
        Text(t.tapMuscles,
            textAlign: TextAlign.center, style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary)),
        const SizedBox(height: 14),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: t.a11yMusclePicker,
          child: Wrap(
            spacing: 8,
            runSpacing: bigText(context) ? 8 : 0,
            children: [for (final m in kMuscles) _chip(gc, m.id)],
          ),
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: t.continueBtn,
          bg: hasSel ? gc.ember : gc.bgRaised2,
          fg: hasSel ? gc.onEmber : gc.textSecondary,
          onTap: fit.trainContinue,
        ),
        const SizedBox(height: 26),
        Text(t.orStartWith.toUpperCase(),
            style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: _kindCard(gc, 'warmup', PhosphorIconsRegular.fire, t.warmupFocus, t.warmupFocusHint),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _kindCard(gc, 'cardio', PhosphorIconsRegular.heartbeat, t.cardioFocus, t.cardioFocusHint),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _kindCard(GymColors gc, String kind, IconData icon, String title, String hint) => Semantics(
        button: true,
        child: Pressable(
        onTap: () => fit.startKindWorkout(kind),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: gc.bgRaised2, shape: BoxShape.circle),
              child: Icon(icon, size: 18, color: gc.text),
            ),
            const SizedBox(height: 14),
            Text(title, style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text)),
            const SizedBox(height: 3),
            Text(hint, style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary, height: 1.3)),
          ]),
        ),
        ),
      );

  Widget _chip(GymColors gc, String id) {
    final on = fit.selectedMuscles.contains(id);
    return Semantics(
      container: true,
      button: true,
      selected: on,
      child: Pressable(
        scale: 0.94,
        onTap: () => fit.toggleMuscle(id),
        child: TapBox(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(
              color: on ? gc.emberSoft : gc.bgRaised,
              borderRadius: BorderRadius.circular(100),
              border: Border.all(color: on ? gc.ember : gc.border),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (on) ...[
                SvgPathIcon(Ic.checkBold, size: 11, color: gc.ember),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(t.muscle(id),
                    style: AppTheme.f(13, weight: FontWeight.w600, color: on ? gc.ember : gc.text)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _review(BuildContext context, GymColors gc) {
    final searching = _q.trim().isNotEmpty;

    final all = searching ? fit.trainSearchResults(_q) : fit.reviewExercises();
    final focus = searching || fit.trainKind != null ? const <String>[] : fit.selectedMuscles;
    bool hits(Exercise e, String m) => e.primary == m || e.secondary.contains(m);
    final musclesHere = focus.length > 1 ? [for (final m in focus) if (all.any((e) => hits(e, m))) m] : const <String>[];
    final muscle = musclesHere.contains(_muscle) ? _muscle : null;
    final targets = muscle == null ? focus : [muscle];
    final mine = muscle == null ? all : all.where((e) => hits(e, muscle)).toList();
    final gearHere = <String>[
      for (final e in kFilterEquipment)
        if (mine.any((x) => x.equipment == e)) e,
    ];
    final gear = gearHere.contains(_gear) ? _gear : null;
    final exercises = gear == null ? mine : mine.where((e) => e.equipment == gear).toList();
    bool side(Exercise e) => !targets.contains(e.primary) && e.secondary.any(targets.contains);
    final seeded = searching ? const <Exercise>[] : exercises.where((e) => fit.pickSeed.contains(e.id)).toList();
    final rest = searching ? exercises : exercises.where((e) => !fit.pickSeed.contains(e.id)).toList();
    final others = rest.where((e) => !side(e)).toList();
    final secondary = rest.where(side).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Semantics(
              button: true,
              label: t.a11yBack,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: fit.trainBack,
                child: SizedBox(
                  width: kTapSize,
                  height: kTapSize,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SvgPathIcon(Ic.chevronLeft, size: 20, color: gc.textSecondary),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.step2.toUpperCase(),
                      style: AppTheme.f(10.5,
                          weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.5)),
                  Text(titleCase(t.buildSession), style: AppTheme.f(22, weight: FontWeight.w800, color: gc.text)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _searchRow(context, gc),
        const SizedBox(height: 12),
        if (!searching && fit.picksPaused)
          _picksNote(gc, t.picksPaused, t.picksPausedHint)
        else if (!searching)
          if (_leftOutMuscles() case final left when left.isNotEmpty)
            _picksNote(gc, t.picksEmpty(left.map(t.muscle).join(', ')), t.picksEmptyHint),
        if (musclesHere.length > 1) ...[
          SingleChildScrollView(
            key: const PageStorageKey('h-train_screen-muscles'),
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(children: [
              for (final m in musclesHere)
                _gearChip(gc, t.muscle(m), muscle == m, () => _muscle = muscle == m ? null : m),
            ]),
          ),
          const SizedBox(height: 8),
        ],
        if (gearHere.length > 1) ...[
          SingleChildScrollView(
            key: const PageStorageKey('h-train_screen-232'),
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(children: [
              _gearChip(gc, t.allExercisesShort, gear == null, () => _gear = null),
              for (final e in gearHere) _gearChip(gc, t.equipment(e), gear == e, () => _gear = e),
            ]),
          ),
          const SizedBox(height: 14),
        ] else if (musclesHere.length > 1)
          const SizedBox(height: 6),
        if (!searching && !fit.picksPaused && all.isNotEmpty && (fit.trainKind != null || fit.selectedMuscles.isNotEmpty)) ...[
          Text(t.pickedHint(all.length),
              style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary)),
          const SizedBox(height: 12),
        ],
        if (exercises.isEmpty)
          _emptyReview(context, gc, searching)
        else ...[
          if (seeded.isNotEmpty) ...[
            _sectionLabel(gc, t.suggestedPicks),
            for (final ex in seeded) ...[
              _pickRow(context, gc, ex),
              const SizedBox(height: 10),
            ],
            if (others.isNotEmpty) ...[
              const SizedBox(height: 10),
              _sectionLabel(gc, t.moreOptions),
            ],
          ],
          for (final ex in others) ...[
            _pickRow(context, gc, ex),
            const SizedBox(height: 10),
          ],
          if (secondary.isNotEmpty) ...[
            if (seeded.isNotEmpty || others.isNotEmpty) const SizedBox(height: 10),
            _sectionLabel(gc, t.alsoWorksMuscles(targets.map(t.muscle).join(', '))),
            for (final ex in secondary) ...[
              _pickRow(context, gc, ex),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ],
    );
  }

  Widget _sectionLabel(GymColors gc, String label) => Padding(
        padding: const EdgeInsetsDirectional.only(bottom: 10, start: 2),
        child: Text(label.toUpperCase(),
            style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4)),
      );

  Widget _gearChip(GymColors gc, String label, bool on, VoidCallback pick) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: Pill(
          label: label,
          bg: on ? gc.ember : gc.bgRaised2,
          fg: on ? gc.onEmber : gc.textSecondary,
          selected: on,
          onTap: () => setState(pick),
          hPad: 14,
          vPad: 11,
          fontSize: 13,
        ),
      );

  Widget _searchRow(BuildContext context, GymColors gc) {
    final hasQuery = _q.isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: kTapSize),
            padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
            decoration: BoxDecoration(
              color: gc.bgRaised,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(children: [
              SvgPathIcon(Ic.search, size: 16, color: gc.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _q = v),
                  style: AppTheme.f(14, weight: FontWeight.w500, color: gc.text),
                  cursorColor: gc.accent,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    border: InputBorder.none,
                    hintText: t.searchAllExercises,
                    hintStyle: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary),
                  ),
                ),
              ),
              if (hasQuery)
                Semantics(
                  button: true,
                  label: MaterialLocalizations.of(context).deleteButtonTooltip,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _clearSearch,
                    child: SizedBox(
                      width: kTapSize,
                      height: kTapSize,
                      child: Center(child: SvgPathIcon(Ic.closeThin, size: 14, color: gc.textSecondary)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: fit.sessionPicks.isNotEmpty ? sentenceCase(t.reset) : t.suggestedPicks,
          child: Pressable(
          scale: 0.92,
          onTap: () => setState(() => fit.toggleResetPicks()),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: fit.sessionPicks.isNotEmpty ? gc.emberSoft : gc.bgRaised,
              shape: BoxShape.circle,
              border: Border.all(
                color: fit.sessionPicks.isNotEmpty ? gc.ember.withValues(alpha: 0.3) : gc.border,
              ),
            ),
            child: Icon(
              PhosphorIconsRegular.arrowCounterClockwise,
              size: 20,
              color: fit.sessionPicks.isNotEmpty ? gc.ember : gc.textTertiary,
            ),
          ),
          ),
        ),
        const SizedBox(width: 10),
        Semantics(
          button: true,
          label: sentenceCase(t.newExercise),
          child: Pressable(
          scale: 0.92,
          onTap: () => showCreateExerciseSheet(context, initialName: _q, onCreated: (id) {
            fit.togglePick(id);
            _clearSearch();
          }),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: gc.emberSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(PhosphorIconsRegular.plus, size: 20, color: gc.ember),
          ),
        ),
        ),
      ],
    );
  }

  Widget _emptyReview(BuildContext context, GymColors gc, bool searching) {
    if (searching) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 8),
        child: Column(
          children: [
            Text(t.noExercisesMatch,
                style: AppTheme.f(15, weight: FontWeight.w600, color: gc.text)),
            const SizedBox(height: 10),
            LinkButton(t.createItInstead,
                onTap: () => showCreateExerciseSheet(context, initialName: _q, onCreated: (id) {
                      fit.togglePick(id);
                      _clearSearch();
                    })),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 8),
      child: Column(
        children: [
          Text(t.nothingForFocus,
              style: AppTheme.f(15, weight: FontWeight.w600, color: gc.text)),
          const SizedBox(height: 4),
          Text(t.goBackPick,
              textAlign: TextAlign.center, style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary)),
        ],
      ),
    );
  }

  Widget _pickRow(BuildContext context, GymColors gc, Exercise ex) {
    final picked = fit.isPicked(ex.id);
    return Semantics(
      container: true,
      button: true,
      selected: picked,
      child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => fit.togglePick(ex.id),
      onLongPress: () => showExercisePreview(context, ex, suggestions: true),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          border: Border.all(color: picked ? gc.ember : gc.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(children: [
          Semantics(
            container: true,
            button: true,
            label: '${sentenceCase(t.howTo)}: ${exerciseName(ex)}',
            excludeSemantics: true,
            onTap: () => showExercisePreview(context, ex, suggestions: true),
            child: GestureDetector(
              onTap: () => showExercisePreview(context, ex, suggestions: true),
              child: SizedBox(width: kTapSize, child: ExerciseMedia(ex: ex, height: kTapSize, radius: 12)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(exerciseName(ex), style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text)),
                const SizedBox(height: 2),
                Text(fit.lastSummaryFor(ex.id) ?? muscleLabel(ex.primary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary)),
                MoveNoteLine(exerciseId: ex.id),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: picked ? gc.ember : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: picked ? gc.ember : gc.textTertiary, width: 2),
            ),
            child: picked ? Center(child: SvgPathIcon(Ic.checkBold, size: 13, color: gc.onEmber)) : null,
          ),
        ]),
      ),
      ),
    );
  }
}
