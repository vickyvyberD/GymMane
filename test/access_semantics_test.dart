import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/exercise.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/screens/progress_screen.dart';
import 'package:gymmane/services/food_library.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/need_notes.dart';
import 'package:gymmane/services/needs_rules.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/charts.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

SemanticsNode _node(Pattern label) => find.semantics.byLabel(label).evaluate().first;

void _startWorkout(String layout) {
  fit.sessionLayout = layout;
  final id = fit.createRoutine('Legs');
  for (final e in fit.allExercises.where((e) => e.primary == 'quads').take(2)) {
    fit.toggleRoutineExercise(id, e.id);
  }
  fit.startRoutine(fit.routines.last);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('Nunito');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      font.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
    }
    await font.load();
    FoodLibrary.parse(File('assets/data/foods.tsv').readAsStringSync());
    NeedNotes.parse(File('assets/data/need_notes.tsv').readAsStringSync());
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.saveAndExit();
    fit.resetAllData();
    fit.clearNeeds();
    fit.onboarded = true;
    fit.startCountdown = false;
    setAppLanguage('en');
  });

  tearDown(() {
    fit.saveAndExit();
    fit.clearNeeds();
    fit.resetAllData();
    fit.selectedMuscles.clear();
    fit.trainStep = 'select';
    fit.route = 'home';
  });

  Future<void> show(WidgetTester tester, {double height = 4000}) async {
    tester.view.physicalSize = Size(400, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GymManeApp());
    await _settle(tester);
  }

  Future<void> sound(WidgetTester tester, String name) async {
    for (final rule in [labeledTapTargetGuideline, androidTapTargetGuideline]) {
      final seen = await rule.evaluate(tester);
      expect(seen.passed, isTrue, reason: '$name: ${seen.reason}');
    }
  }

  testWidgets('every control has a name and room for a finger', (tester) async {
    final semantics = tester.ensureSemantics();
    fit.setNeed('knee', true);
    for (final route in [
      'home',
      'progress',
      'exercises',
      'preferences',
      'preferences/general',
      'preferences/training',
      'preferences/needs',
      'preferences/needs-food',
      'preferences/needs-joints',
      'preferences/needs-support',
      'settings',
      'nutrition',
    ]) {
      fit.route = route;
      await show(tester);
      await sound(tester, route);
      await tester.pumpWidget(const SizedBox());
    }
    fit.activeExerciseId = 'EIeI8Vf';
    fit.route = 'exercise-detail';
    await show(tester);
    await sound(tester, 'exercise detail');
    semantics.dispose();
  });

  testWidgets('Settings, the banner, the bottle, the shaker, the plate and the meals say what they are', (tester) async {
    final semantics = tester.ensureSemantics();
    fit.route = 'settings';
    await show(tester);
    for (final label in [titleCase(t.settings), t.a11yBanner, t.editProfile]) {
      expect(find.semantics.byLabel(label), findsOne, reason: label);
    }
    await tester.pumpWidget(const SizedBox());
    fit.setNutritionBeta(true);
    fit.route = 'nutrition';
    await show(tester);
    final meal = fit.mealLabel(fit.openMeal);
    expect(find.semantics.byLabel(t.a11yAddTo(meal)), findsOne);
    for (final label in [t.a11yAddWater(fit.waterLabel(fit.activeGoals.glassMl)), t.shakePick]) {
      final named = find.byWidgetPredicate((w) =>
          w is Semantics && w.properties.label == label && w.properties.button == true && w.child is Pressable);
      expect(named, findsAtLeastNWidgets(1), reason: label);
    }
    final tabs = [
      for (final m in fit.mealsShown) _node(RegExp('^${RegExp.escape(fit.mealLabel(m))}\$')),
    ];
    expect(tabs.where((n) => n.flagsCollection.isSelected.toBoolOrNull() ?? false), hasLength(1));
    for (final n in tabs) {
      expect(n.rect.height, greaterThanOrEqualTo(48));
    }
    semantics.dispose();
  });

  testWidgets('a paused plan says why, with no count of zero exercises', (tester) async {
    fit.setNeed('fatigue', true);
    fit.route = 'home';
    await show(tester);
    expect(find.text(t.picksPausedHint), findsOneWidget);
    expect(find.textContaining(t.exerciseCount(0)), findsNothing);
  });

  testWidgets('the back button sits in the same place in Arabic', (tester) async {
    final at = <String, List<Rect>>{};
    for (final language in ['en', 'ar']) {
      setAppLanguage(language);
      for (final route in ['preferences', 'preferences/needs']) {
        fit.route = route;
        await show(tester, height: 800);
        final disc = find.descendant(of: find.byType(RoundBtn), matching: find.byType(Container)).first;
        (at[language] ??= []).add(tester.getRect(disc));
        await tester.pumpWidget(const SizedBox());
      }
    }
    expect(at['ar'], at['en']);
  });

  testWidgets('Train: every muscle has its own button that says if it is picked', (tester) async {
    final semantics = tester.ensureSemantics();
    fit.selectedMuscles.clear();
    fit.trainStep = 'select';
    fit.route = 'train';
    await show(tester);
    await sound(tester, 'train');
    for (final id in ['chest', 'back', 'quads', 'abdomen']) {
      final chip = find.semantics.byLabel(muscleLabel(id));
      expect(
        chip.evaluate().first,
        isSemantics(isButton: true, hasSelectedState: true, isSelected: false),
        reason: id,
      );
    }
    final chest = find.semantics.byLabel(muscleLabel('chest'));
    tester.semantics.performAction(chest, SemanticsAction.tap);
    await _settle(tester);
    expect(fit.selectedMuscles, ['chest']);
    expect(chest.evaluate().first, isSemantics(isSelected: true));
    fit.trainContinue();
    await _settle(tester);
    await sound(tester, 'train, step 2');
    final easier = find.semantics.byLabel(RegExp('^${t.easierToday}'));
    expect(easier.evaluate().first, isSemantics(hasToggledState: true, isToggled: false));
    tester.semantics.performAction(easier, SemanticsAction.tap);
    await _settle(tester);
    expect(fit.easierToday, isTrue);
    expect(easier.evaluate().first, isSemantics(isToggled: true));
    semantics.dispose();
  });

  testWidgets('the live workout is usable by name in both layouts', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final layout in ['cards', 'list']) {
      _startWorkout(layout);
      fit.toggleSet(0, 0);
      await show(tester);
      await sound(tester, 'live $layout');
      fit.saveAndExit();
      await tester.pumpWidget(const SizedBox());
    }
    semantics.dispose();
  });

  testWidgets('steppers say what they change and by how much it stands', (tester) async {
    final semantics = tester.ensureSemantics();
    _startWorkout('cards');
    await show(tester);
    final reps = fit.session!.exercises[0].sets[0].reps;
    final name = sentenceCase(t.repsCol);
    final up = find.semantics.byLabel('${t.a11yIncrease(name)}, $reps');
    expect(up, findsAtLeast(1));
    expect(find.semantics.byLabel('${t.a11yDecrease(name)}, $reps'), findsAtLeast(1));
    tester.semantics.performAction(up.first, SemanticsAction.tap);
    await _settle(tester);
    expect(fit.session!.exercises[0].sets[0].reps, reps + 1);
    fit.saveAndExit();
    fit.persistNow();
    semantics.dispose();
  });

  testWidgets('previous and next exercise are named and work', (tester) async {
    final semantics = tester.ensureSemantics();
    _startWorkout('cards');
    await show(tester);
    expect(find.semantics.byLabel(t.a11yPrevExercise), findsOne);
    tester.semantics.performAction(find.semantics.byLabel(t.a11yNextExercise), SemanticsAction.tap);
    await _settle(tester);
    expect(fit.session!.currentIndex, 1);
    fit.saveAndExit();
    fit.persistNow();
    semantics.dispose();
  });

  testWidgets('a locked workout opens again with one activation', (tester) async {
    final semantics = tester.ensureSemantics();
    _startWorkout('cards');
    fit.toggleSessionLock();
    expect(fit.sessionLocked, isTrue);
    await show(tester);
    final open = find.semantics.byLabel(t.unlockWorkout);
    expect(open.evaluate().single, isSemantics(isButton: true, hasTapAction: true));
    tester.semantics.performAction(open, SemanticsAction.tap);
    await _settle(tester);
    expect(fit.sessionLocked, isFalse);
    fit.saveAndExit();
    fit.persistNow();
    semantics.dispose();
  });

  testWidgets('rest says when it starts and when it is over', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final layout in ['cards', 'list']) {
      _startWorkout(layout);
      await show(tester);
      final started = RegExp('^${RegExp.escape(t.a11yRestStarted(''))}');
      expect(find.semantics.byLabel(started), findsNothing, reason: layout);
      fit.toggleSet(0, 0);
      await _settle(tester);
      expect(_node(started), isSemantics(isLiveRegion: true), reason: layout);
      fit.skipRest();
      await _settle(tester);
      expect(find.semantics.byLabel(started), findsNothing, reason: layout);
      expect(_node(t.a11yRestOver), isSemantics(isLiveRegion: true), reason: layout);
      fit.saveAndExit();
      await tester.pumpWidget(const SizedBox());
    }
    semantics.dispose();
  });

  testWidgets('the live menu can make the rest easier', (tester) async {
    _startWorkout('cards');
    final before = fit.session!.exercises.fold(0, (n, e) => n + e.sets.length);
    await show(tester, height: 1600);
    await tester.tap(find.text(t.allExercisesShort));
    await _settle(tester);
    await tester.tap(find.text(t.easierRest));
    await _settle(tester);
    expect(fit.session!.exercises.fold(0, (n, e) => n + e.sets.length), lessThan(before));
    expect(find.text(t.easierRestDone), findsOneWidget);
    fit.saveAndExit();
    fit.persistNow();
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the activity grid is one sentence, with a list behind it', (tester) async {
    final semantics = tester.ensureSemantics();
    fit.sessions.add(
      LoggedSession(DateTime.now(), 1800, [
        LoggedExercise('EIeI8Vf', 'Barbell Bench Press', 'chest', [LoggedSet(10, 60)]),
      ]),
    );
    fit.route = 'home';
    await show(tester);
    final grid = find.semantics.byLabel(activityWords(fit.heatmapWeeks));
    expect(grid, findsOne);
    expect(activityWords(fit.heatmapWeeks), startsWith('1 active day'));
    tester.semantics.performAction(grid, SemanticsAction.tap);
    await _settle(tester);
    expect(find.text(t.activeDays), findsWidgets);
    expect(find.text(t.longDate(todayDate())), findsWidgets);
    semantics.dispose();
  });

  testWidgets('a chart tells its first, last, lowest and highest value', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: SizedBox(
            width: 300,
            height: 120,
            child: Sparkline(name: 'Weight', values: [60, 58, 64, 62]),
          ),
        ),
      ),
    );
    expect(find.semantics.byLabel(t.a11yChartRange('Weight', '60', '62', '58', '64')), findsOne);
    semantics.dispose();
  });

  testWidgets('editing a logged set fits a narrow phone, also with two sides', (tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final entry = LoggedExercise('EIeI8Vf', 'Barbell Bench Press', 'chest', [
      LoggedSet(10, 102.5),
      LoggedSet(12, 100, left: 6, right: 6),
    ]);
    final session = LoggedSession(DateTime.now(), 1800, [entry]);
    fit.sessions.add(session);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showEditLoggedSheet(context, session, entry),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(StepperControl), findsAtLeast(5));
    await sound(tester, 'edit logged sets');
    semantics.dispose();
  });

  testWidgets('BMI is a rough number, and has no label under 18', (tester) async {
    for (final (age, label, note) in [
      (30, findsOneWidget, findsNothing),
      (15, findsNothing, findsOneWidget),
    ]) {
      fit.profile.age = age;
      fit.activeToolId = 'bmi';
      fit.route = 'tools-detail';
      await show(tester, height: 1200);
      expect(find.text(t.bmiCategory(fit.bmiCat)), label, reason: '$age');
      expect(find.textContaining(t.bmiNoteTeen), note, reason: '$age');
      expect(find.textContaining(t.bmiNote), findsOneWidget, reason: '$age');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('paused and empty picks explain themselves and leave the list open', (tester) async {
    fit.setNeed('fatigue', true);
    fit.selectedMuscles
      ..clear()
      ..add('quads');
    fit.trainContinue();
    fit.route = 'train';
    await show(tester, height: 1600);
    expect(fit.sessionPicks, isEmpty);
    expect(find.text(t.picksPaused), findsOneWidget);
    expect(find.text(t.picksPausedHint), findsOneWidget);
    expect(
      find.byType(SearchField).evaluate().isNotEmpty || find.byType(TextField).evaluate().isNotEmpty,
      isTrue,
    );
    final first = fit.getFilteredExercises(['quads']).first;
    fit.togglePick(first.id);
    await _settle(tester);
    expect(fit.sessionPicks, {first.id});
    expect(find.text(t.startCount(1)), findsOneWidget);
  });

  testWidgets('a muscle with nothing left to suggest says so, and every move is still there', (tester) async {
    fit.setNeed('wheelchair', true);
    fit.route = 'train';
    var said = 0;
    for (final m in kMuscles) {
      final own = fit.getFilteredExercises([m.id]).where((e) => e.primary == m.id);
      final left = own.isNotEmpty && own.every((e) => fit.moveNote(e.id).fit == MoveFit.avoid);
      fit.trainStep = 'select';
      fit.selectedMuscles
        ..clear()
        ..add(m.id);
      fit.trainContinue();
      await show(tester, height: 900);
      expect(find.text(t.picksEmpty(muscleLabel(m.id))), left ? findsOneWidget : findsNothing, reason: m.id);
      if (left) said++;
      for (final id in fit.sessionPicks) {
        expect(fit.moveNote(id).fit, isNot(MoveFit.avoid), reason: '${m.id} $id');
      }
      await tester.pumpWidget(const SizedBox());
    }
    expect(said, greaterThan(0));
    fit.persistNow();
  });

  testWidgets('the finish screen has no streak when streaks are hidden', (tester) async {
    fit.profile.weeklyGoal = 9;
    for (final on in [true, false]) {
      fit.sessions.clear();
      for (var d = 1; d < 6; d++) {
        fit.sessions.add(
          LoggedSession(DateTime.now().subtract(Duration(days: d)), 1800, [
            LoggedExercise('EIeI8Vf', 'Barbell Bench Press', 'chest', [LoggedSet(10, 60)]),
          ]),
        );
      }
      fit.setShowStreaks(on);
      _startWorkout('cards');
      fit.toggleSet(0, 0);
      fit.finishSession();
      await show(tester, height: 1600);
      expect(find.textContaining(t.finishBodyStreak(fit.currentStreak)), on ? findsOneWidget : findsNothing);
      fit.saveAndExit();
      await tester.pumpWidget(const SizedBox());
    }
    fit.persistNow();
  });
}
