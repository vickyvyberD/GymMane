import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/catalog/exercise_catalog.dart';
import 'package:gymmane/catalog/exercise_traits.dart';
import 'package:gymmane/catalog/needs.dart';
import 'package:gymmane/catalog/program_templates.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/exercise.dart';
import 'package:gymmane/models/nutrition.dart';
import 'package:gymmane/models/report_doc.dart';
import 'package:gymmane/models/workout.dart';
import 'package:gymmane/services/food_library.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/meal_ai.dart';
import 'package:gymmane/services/need_notes.dart';
import 'package:gymmane/services/needs_rules.dart';
import 'package:gymmane/services/report_content.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/wear/wear_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync/sync.dart';

final _private = [
  for (final n in kNeeds)
    if (!n.isFood) n.id,
];
final _food = [
  for (final n in kNeeds)
    if (n.isFood) n.id,
];
final _movers = [
  for (final n in kNeeds)
    if (hasMoveRules(n)) n.id,
];
var _picked = 0;

Map<String, dynamic> _saved() => jsonDecode(jsonEncode(fit.toJson())) as Map<String, dynamic>;

List<String> _on(Map<String, dynamic> state) =>
    ((state['foodNeeds'] as Map?)?['on'] as List? ?? []).cast<String>();

void _turnOn(Iterable<String> ids) {
  fit.clearNeeds();
  for (final id in ids) {
    final parent = kNeedById[id]?.parent;
    if (parent != null) fit.setNeed(parent, true);
    fit.setNeed(id, true);
  }
}

LoggedSession _workout(DateTime at, List<String> ids) => LoggedSession(at, 1800, [
  for (final id in ids)
    LoggedExercise(id, exerciseOf(id).name, exerciseOf(id).primary, [LoggedSet(8, 40), LoggedSet(8, 40)]),
]);

Exercise exerciseOf(String id) => fit.exerciseById(id)!;

final _groups = [
  ['chest', 'shoulders', 'triceps'],
  ['back', 'biceps', 'trapezius'],
  ['quads', 'hamstrings', 'glutes'],
  for (final m in kMuscles) [m.id],
];

void _noAvoid(Iterable<String> ids, String why) {
  for (final id in ids) {
    _picked++;
    expect(fit.moveNote(id).fit, isNot(MoveFit.avoid), reason: '$why: $id ${fit.moveNote(id)}');
    final traits = tagWords(kExerciseTraits[id] ?? '');
    for (final n in activeNeeds(fit.needs).where((n) => n.id != 'wheelchair')) {
      expect(traits.intersection(n.avoid), isEmpty, reason: '$why: $id for ${n.id}');
    }
  }
}

void _checkPicks(String why) {
  final focus = fit.suggestedFocus;
  final recommended = fit.recommendedExercises(8);
  _noAvoid(recommended.map((e) => e.id), '$why, recommended for ${focus.title}');
  for (final muscles in _groups) {
    fit.trainKind = null;
    fit.selectedMuscles
      ..clear()
      ..addAll(muscles);
    fit.resetDefaultPicks();
    _noAvoid(fit.sessionPicks, '$why, picks for $muscles');
    if (fit.picksPaused) expect(fit.sessionPicks, isEmpty, reason: why);
  }
  for (final kind in ['cardio', 'warmup']) {
    fit.startKindWorkout(kind);
    _noAvoid(fit.sessionPicks, '$why, $kind');
    if (fit.picksPaused) expect(fit.sessionPicks, isEmpty, reason: why);
  }
  if (fit.picksPaused) expect(recommended, isEmpty, reason: why);
  fit.selectedMuscles.clear();
  fit.sessionPicks.clear();
  fit.trainKind = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    FoodLibrary.parse(File('assets/data/foods.tsv').readAsStringSync());
    FoodLibrary.parseTags(File('assets/data/food_tags.tsv').readAsStringSync());
    NeedNotes.parse(File('assets/data/need_notes.tsv').readAsStringSync());
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.saveAndExit();
    fit.resetAllData();
    setAppLanguage('en');
    fit.setUnits('kg');
    fit.profile
      ..age = 30
      ..sex = 'male'
      ..heightCm = 178
      ..weightKg = 80;
  });

  tearDown(() {
    fit.saveAndExit();
    fit.clearNeeds();
  });

  group('private answers stay on the phone', () {
    void fill() {
      final now = DateTime.now();
      fit.onboarded = true;
      fit.setNutritionBeta(true);
      fit.setNutritionGoals(const NutritionGoals(kcal: 2700, protein: 150));
      fit.sessions.add(
        _workout(now.subtract(const Duration(hours: 3)), [kExercises.first.id, kExercises[4].id]),
      );
      fit.logQuick('Lunch', const Macros(kcal: 700, protein: 40));
      fit.addBodyweight(80);
    }

    Map<String, String> outputs() {
      final now = DateTime.now();
      final r = fit.rangeReport(now.subtract(const Duration(days: 7)), now);
      return {
        'watch': jsonEncode(slimForWatch(_saved())),
        'mirror': jsonEncode(mirrorPhone(const {}, _saved())),
        'plan request': fit.planRequestText(),
        'workout text': fit.workoutText(fit.sessions.first),
        'csv': fit.exportCsv(),
        'day': dayMarkdown(now, full: true),
        for (final k in ReportKind.values) 'report ${k.name}': reportMarkdown(reportBlocks(r, k, now: now)),
        for (final s in ReportSection.values) 'csv ${s.name}': fit.reportSectionCsv(r, s),
      };
    }

    test('no output changes when every private need is on, and none names one', () {
      fill();
      final plain = outputs();
      final saved = _saved();
      for (final id in _private) {
        fit.setNeed(id, true);
      }
      expect(fit.needs, containsAll(_private));

      final after = _saved();
      expect(after.containsKey('foodNeeds'), isFalse);
      expect(jsonEncode(after), jsonEncode(saved));
      final now = outputs();
      for (final e in plain.entries) {
        expect(now[e.key], e.value, reason: e.key);
      }
    });

    test('each need alone: private ids are nowhere, food ids only in foodNeeds', () {
      fill();
      final saved = jsonEncode(_saved()), watch = jsonEncode(slimForWatch(_saved()));
      for (final n in kNeeds) {
        fit.clearNeeds();
        final empty = _saved()..remove('foodNeeds');
        expect(jsonEncode(empty), saved, reason: n.id);
        _turnOn([n.id]);
        final state = _saved();
        expect(_on(state), n.isFood ? [n.id] : isEmpty, reason: n.id);
        state.remove('foodNeeds');
        expect(jsonEncode(state), saved, reason: n.id);
        expect(jsonEncode(slimForWatch(_saved())), watch, reason: n.id);
      }
    });

    test('food needs never go to the watch', () {
      _turnOn(['egg', 'coeliac']);
      expect(_saved().containsKey('foodNeeds'), isTrue);
      expect(slimForWatch(_saved()).containsKey('foodNeeds'), isFalse);
    });

    test('with needs on, the default calorie target still names no need in what is shared', () {
      fill();
      fit.nutritionGoalsSet = false;
      fit.setWeightGoal(74);
      for (final id in _private) {
        fit.setNeed(id, true);
      }
      final all = outputs().values.join('\n').toLowerCase();
      for (final id in _private) {
        final label = t.needLabel(id).toLowerCase();
        if (label.contains(' ') ||
            const {'pregnancy', 'fatigue', 'arthritis', 'menopause', 'anxiety'}.contains(id)) {
          expect(all.contains(label), isFalse, reason: label);
        }
      }
    });

    test('a backup that carries a private id is not believed', () {
      fit.applyBackup({
        ..._saved(),
        'foodNeeds': {
          'v': 1,
          'on': ['egg', 'pregnancy', 'heart'],
        },
      });
      expect(fit.needs, {'egg'});
      expect(_on(_saved()), ['egg']);
    });
  });

  group('saving', () {
    test('both kinds come back after a restart', () {
      _turnOn(['egg', 'vegan', 'heart', 'spinefracture']);
      fit.persistNow();
      fit.loadFromStore();
      expect(fit.needs, {'egg', 'vegan', 'heart', 'bone', 'spinefracture'});
      expect(_on(_saved()), ['egg', 'vegan']);
    });

    test('a file without the key keeps the allergies you have', () {
      _turnOn(['egg', 'heart']);
      final old = _saved()..remove('foodNeeds');
      expect(fit.tryApplyBackup(old), isTrue);
      expect(fit.needs, {'egg', 'heart'});
      fit.applyBackup(old, replaceFoodNeeds: true);
      expect(fit.needs, {'egg', 'heart'});
    });

    test('restoring a file adds to what you have and never removes', () {
      _turnOn(['peanut']);
      final file = _saved();
      _turnOn(['egg', 'heart']);
      expect(fit.importJson(jsonEncode(file)), isTrue);
      expect(fit.needs, {'egg', 'peanut', 'heart'});
    });

    test('a change from another device replaces the food list only', () {
      _turnOn(['peanut']);
      final remote = _saved();
      _turnOn(['egg', 'heart']);
      fit.applyBackup(remote, replaceFoodNeeds: true);
      expect(fit.needs, {'peanut', 'heart'});
    });

    test('a broken file leaves the needs untouched', () {
      _turnOn(['egg', 'heart']);
      expect(
        fit.tryApplyBackup({
          'profile': {},
          'foodNeeds': {
            'v': 1,
            'on': ['milk'],
          },
          'favorites': 3,
        }),
        isFalse,
      );
      expect(fit.needs, {'egg', 'heart'});
    });

    test('clearing is remembered, so an old list does not come back by itself', () {
      _turnOn(['egg', 'heart']);
      fit.clearNeeds();
      expect(fit.needs, isEmpty);
      expect(_saved()['foodNeeds'], {'v': 1, 'on': <String>[]});
      fit.persistNow();
      fit.loadFromStore();
      expect(fit.needs, isEmpty);
    });

    test('erasing everything erases the private answers too', () {
      _turnOn(['egg', 'heart']);
      fit.setShowStreaks(false);
      fit.resetAllData();
      expect(fit.needs, isEmpty);
      expect(fit.showStreaks, isTrue);
      fit.loadFromStore();
      expect(fit.needs, isEmpty);
    });

    test('a need from a newer version is kept but changes nothing', () {
      fit.applyBackup({
        ..._saved(),
        'foodNeeds': {
          'v': 1,
          'on': ['egg', 'newthing'],
        },
      });
      expect(fit.needs, {'egg', 'newthing'});
      expect(_on(_saved()), ['egg', 'newthing']);
      expect(fit.hasBodyNeeds, isFalse);
    });

    test('turning a parent off turns its child off', () {
      _turnOn(['spinefracture', 'wheelchairlegs']);
      fit.setNeed('bone', false);
      expect(fit.needs, {'wheelchair', 'wheelchairlegs'});
      fit.setNeed('wheelchair', false);
      expect(fit.needs, isEmpty);
    });

    test('two phones: allergies added on each side are both kept', () {
      final base = {
        'foodNeeds': {
          'v': 1,
          'on': ['egg'],
        },
      };
      final a = {
        'foodNeeds': {
          'v': 1,
          'on': ['egg', 'milk'],
        },
      };
      final b = {
        'foodNeeds': {
          'v': 1,
          'on': ['egg', 'peanut'],
        },
      };
      expect(_on(mergeEdits(base: base, local: a, remote: b)).toSet(), {'egg', 'milk', 'peanut'});
      expect(_on(mergeEdits(base: base, local: b, remote: a)).toSet(), {'egg', 'milk', 'peanut'});
      expect(_on(mergeStates(a, b, incomingNewer: true)).toSet(), {'egg', 'milk', 'peanut'});
      expect(_on(mergeStates(a, const {}, incomingNewer: true)).toSet(), {'egg', 'milk'});
    });

    test('two phones: an allergy switched off on one is off on both', () {
      final base = {
        'foodNeeds': {
          'v': 1,
          'on': ['egg', 'milk'],
        },
      };
      final off = {
        'foodNeeds': {
          'v': 1,
          'on': ['egg'],
        },
      };
      expect(_on(mergeEdits(base: base, local: off, remote: base)), ['egg']);
      expect(_on(mergeEdits(base: base, local: base, remote: off)), ['egg']);
    });
  });

  group('automatic picks', () {
    test('nothing changes with no needs on', () {
      fit.selectedMuscles.addAll(['chest', 'triceps']);
      fit.resetDefaultPicks();
      expect(fit.sessionPicks, hasLength(6));
      expect(fit.recommendedExercises(8), hasLength(8));
      expect(fit.picksPaused, isFalse);
    });

    test('for every pair of needs, no automatic pick is ever an avoid', () {
      _picked = 0;
      for (var i = 0; i < _movers.length; i++) {
        for (var j = i; j < _movers.length; j++) {
          _turnOn([_movers[i], _movers[j]]);
          _checkPicks('${_movers[i]} + ${_movers[j]}');
        }
      }
      expect(_picked, greaterThan(_movers.length * _movers.length));
    }, timeout: const Timeout(Duration(minutes: 5)));

    test(
      'and it still holds when the avoided moves are your favourites and your history',
      () {
        final now = DateTime.now();
        for (final need in _movers) {
          _turnOn([need]);
          fit.sessions.clear();
          fit.favorites.clear();
          final bad = [
            for (final e in kExercises)
              if (fit.moveNote(e.id).fit == MoveFit.avoid) e.id,
          ].take(40).toList();
          for (final id in bad) {
            fit.favorites[id] = true;
          }
          if (bad.isNotEmpty) fit.sessions.add(_workout(now.subtract(const Duration(days: 2)), bad));
          _checkPicks('$need with old favourites');
          _noAvoid(fit.sessionSuggestions().map((e) => e.id), '$need suggestions');
        }
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );

    test('similar moves and swaps for a place leave avoided moves out, for every need', () {
      final home = fit.addPlace('Home', equipment: {'Bodyweight', 'Dumbbell'});
      final asked = [
        for (final (i, e) in kExercises.indexed)
          if (i % 9 == 0) e,
      ];
      for (final need in _movers) {
        _turnOn([need]);
        for (final e in asked) {
          fit.setActivePlace('');
          _noAvoid(fit.similarExercises(e, 6).map((x) => x.id), '$need similar to ${e.id}');
          fit.setActivePlace(home);
          _noAvoid(fit.alternativesHere(e, 3).map((x) => x.id), '$need instead of ${e.id}');
        }
      }
      fit.setActivePlace('');
    });

    test('changing a move by hand still lists the avoided ones, last', () {
      _turnOn(['heart']);
      final from = kExercises.firstWhere(
        (e) => e.primary == 'quads' && fit.moveNote(e.id).fit != MoveFit.avoid && fit.modeOf(e.id).isEmpty,
      );
      final ranks = [for (final e in fit.swapOptions(from.id, n: 500)) moveRank(fit.moveNote(e.id).fit)];
      expect(ranks, contains(3));
      expect(ranks.lastIndexWhere((r) => r < 3), lessThan(ranks.indexOf(3)));
    });

    test('avoided moves can still be found and picked by hand', () {
      _turnOn(['heart']);
      final bad = kExercises.firstWhere((e) => fit.moveNote(e.id).fit == MoveFit.avoid);
      expect(fit.getFilteredExercises([bad.primary]).map((e) => e.id), contains(bad.id));
      expect(fit.trainSearchResults(bad.name).map((e) => e.id), contains(bad.id));
      fit.togglePick(bad.id);
      expect(fit.isPicked(bad.id), isTrue);
    });

    test('a focus with nothing left for it is skipped', () {
      _turnOn(['wheelchair']);
      for (var d = 0; d < 3; d++) {
        fit.sessions
          ..clear()
          ..add(
            _workout(DateTime.now().subtract(const Duration(days: 1)), [
              kExercises.firstWhere((e) => e.primary == ['chest', 'back', 'quads'][d]).id,
            ]),
          );
        expect(fit.recommendedExercises(8), isNotEmpty);
        expect(fit.suggestedFocus.muscles, isNot(contains('quads')));
      }
    });

    test('ME/CFS pauses every pick and says why', () {
      _turnOn(['fatigue']);
      expect(fit.picksPaused, isTrue);
      expect(fit.recommendedExercises(8), isEmpty);
      expect(fit.suggestedFocus.title, t.picksPaused);
      expect(fit.suggestedFocus.muscles, isEmpty);
      _checkPicks('fatigue');
      fit.setNeed('fatigue', false);
      expect(fit.recommendedExercises(8), isNotEmpty);
    });

    test('a program you choose keeps its own moves', () {
      final template = kProgramTemplates.first;
      fit.applyTemplate(template);
      final plain = [for (final r in fit.routines) r.exerciseIds.length];
      fit.routines.clear();
      _turnOn(['heart', 'fatigue']);
      fit.applyTemplate(template);
      expect([for (final r in fit.routines) r.exerciseIds.length], plain);
    });

    test('a harder step is not offered when a need avoids it', () {
      const pushUp = 'I4hDWkc', wide = 'wide-push-up';
      final blocker = _movers.where((n) {
        _turnOn([n]);
        return !fit.picksPaused && fit.moveNote(wide).fit == MoveFit.avoid;
      }).firstOrNull;
      expect(blocker, isNotNull);
      fit.clearNeeds();

      void twice() {
        fit.sessions.clear();
        final id = fit.createRoutine('Push');
        fit.toggleRoutineExercise(id, pushUp);
        for (var n = 0; n < 2; n++) {
          fit.startRoutine(fit.routines.firstWhere((r) => r.id == id));
          fit.endCountdown();
          for (var i = 0; i < 3; i++) {
            fit.setSessionReps(0, i, 9);
            fit.toggleSet(0, i);
          }
          fit.finishSession();
          if (n == 0) fit.saveAndExit();
        }
      }

      fit.autoAdvance = false;
      twice();
      expect(fit.summaryLevelUp?.to.id, wide);
      fit.saveAndExit();
      _turnOn([blocker!]);
      twice();
      expect(fit.summaryLevelUp, isNull);
    });
  });

  group('easier', () {
    void start() {
      final id = fit.createRoutine('A');
      final bench = kExercises.firstWhere((e) => e.equipment == 'Barbell' && e.primary == 'chest').id;
      fit.toggleRoutineExercise(id, bench);
      final r = fit.routines.firstWhere((r) => r.id == id);
      r.sets[bench] = 4;
      fit.startRoutine(r);
      fit.endCountdown();
    }

    test('easier today lightens one workout and then switches itself off', () {
      start();
      final usual = fit.session!.exercises.first.sets.length;
      fit.saveAndExit();
      fit.setEasierToday(true);
      expect(fit.easierToday, isTrue);
      start();
      expect(fit.session!.exercises.first.sets.length, (usual / 2).ceil());
      expect(fit.session!.deload, isTrue);
      expect(fit.easierToday, isFalse);
      fit.saveAndExit();
      start();
      expect(fit.session!.exercises.first.sets.length, usual);
    });

    test('easier today is never saved', () {
      final before = jsonEncode(_saved());
      fit.setEasierToday(true);
      expect(jsonEncode(_saved()), before);
    });

    test('making the rest easier keeps every done set as it was', () {
      start();
      final sets = fit.session!.exercises.first.sets;
      expect(sets, hasLength(4));
      for (var i = 0; i < 4; i++) {
        fit.setSessionWeight(0, i, 100);
      }
      for (var i = 0; i < 3; i++) {
        fit.toggleSet(0, i);
      }
      fit.easeSession();
      final left = fit.session!.exercises.first.sets;
      expect(left.where((s) => s.done), hasLength(3));
      expect(left.where((s) => s.done).every((s) => s.weight == 100), isTrue);
      expect(left.where((s) => !s.done), isEmpty);
    });

    test('making the rest easier with one set done leaves half, a tenth lighter', () {
      start();
      for (var i = 0; i < 4; i++) {
        fit.setSessionWeight(0, i, 100);
      }
      fit.toggleSet(0, 0);
      fit.easeSession();
      final left = fit.session!.exercises.first.sets;
      expect(left, hasLength(2));
      expect(left.first.weight, 100);
      expect(left.last.weight, 90);
      expect(fit.canEase, isFalse);
      fit.easeSession();
      expect(fit.session!.exercises.first.sets, hasLength(2), reason: 'easing twice does not pile up');
      expect(fit.session!.exercises.first.sets.last.weight, 90);
      fit.toggleLightSession();
      expect(fit.canEase, isFalse, reason: 'the sets are already lighter');
    });

    test('a set with one side done stays', () {
      start();
      final sets = fit.session!.exercises.first.sets;
      sets[1].half = true;
      sets[1].weight = 60;
      fit.toggleSet(0, 0);
      final kept = sets[1];
      fit.easeSession();
      expect(fit.session!.exercises.first.sets, contains(kept));
      expect(kept.weight, 60);
    });
  });

  group('targets on the phone', () {
    test('a very heavy adult gets macros that fit inside the calories', () {
      for (final (sex, cm) in [('male', 180.0), ('female', 165.0)]) {
        fit.profile
          ..age = 40
          ..sex = sex
          ..heightCm = cm
          ..weightKg = 160
          ..activity = 1.2;
        fit.setWeightGoal(100);
        final g = fit.suggestedGoals;
        expect(g.protein * 4 + g.fat * 9 + g.carbs * 4, closeTo(g.kcal, 12), reason: sex);
        expect(g.carbs, greaterThan(100), reason: sex);
        expect(g.waterMl, lessThanOrEqualTo(3500), reason: sex);
      }
    });

    test('how much is left to lose is hidden with a need, not from an older adult who typed a goal', () {
      fit.setWeightGoal(68);
      expect(fit.hidesLoss, isFalse);
      _turnOn(['eating']);
      expect(fit.hidesLoss, isTrue);
      fit.clearNeeds();
      fit.profile.age = 70;
      expect(fit.cutBlock, CutBlock.older);
      expect(fit.hidesLoss, isFalse);
      fit.profile.age = 15;
      expect(fit.hidesLoss, isTrue);
    });

    test('a need without a cut keeps the day whole and asks to look again at a typed low goal', () {
      fit.setWeightGoal(72);
      expect(fit.plannedCut, greaterThan(0));
      expect(fit.cutBlock, isNull);
      _turnOn(['pregnancy']);
      expect(fit.cutBlock, CutBlock.need);
      expect(fit.plannedCut, 0);
      expect(fit.suggestedGoals.kcal, greaterThan(fit.profileTdee - 10));
      expect(fit.weightPaceStatus, isNull);

      fit.setNutritionGoals(const NutritionGoals(kcal: 1500, protein: 120));
      expect(fit.goalsNeedReview, isTrue);
      expect(fit.nutritionGoals.kcal, 1500, reason: 'a typed goal is never changed for you');
      fit.useSteadyGoals();
      expect(fit.goalsNeedReview, isFalse);
      expect(fit.nutritionGoals.kcal, greaterThan(fit.profileTdee - 100));
    });

    test('kidney and heart needs use the general protein and water numbers', () {
      final usual = fit.suggestedGoals;
      _turnOn(['kidney']);
      expect(fit.suggestedGoals.protein, 64);
      expect(fit.suggestedGoals.waterMl, 2000);
      _turnOn(['heart']);
      expect(fit.suggestedGoals.protein, usual.protein);
      expect(fit.suggestedGoals.waterMl, 2000);
    });

    test('rest days get no smaller target while a cut is off', () {
      _turnOn(['eating']);
      fit.setNutritionGoals(NutritionGoals(kcal: fit.profileTdee, protein: 150));
      fit.splitRestGoals(true);
      expect(fit.restGoals!.kcal, fit.nutritionGoals.kcal);
      fit.clearNeeds();
      fit.setNutritionGoals(const NutritionGoals(kcal: 1900, protein: 150));
      fit.splitRestGoals(true);
      final bmr = bmrOf(age: 30, sex: 'male', kg: 80, heightCm: 178);
      expect(fit.restGoals!.kcal, greaterThanOrEqualTo(bmr.floor()));
    });

    test('the calculator scratch fields do not move the target', () {
      final before = fit.suggestedGoals.kcal;
      fit
        ..calWeight = 40
        ..calHeight = 200
        ..calAge = 90;
      expect(fit.suggestedGoals.kcal, before);
    });

    test('a new fast cannot start while fasting is off, but a running one can end', () {
      fit.setTracker(Tracker.fasting, true);
      fit.startFast(at: DateTime.now().subtract(const Duration(hours: 5)));
      expect(fit.fasting, isTrue);
      _turnOn(['diabetes']);
      expect(fit.fastBlock, FastBlock.need);
      expect(fit.fasting, isTrue);
      expect(fit.endFast(), isNotNull);
      fit.startFast();
      expect(fit.fasting, isFalse);
      fit.clearNeeds();
      fit.profile.age = 16;
      fit.startFast();
      expect(fit.fasting, isFalse);
    });
  });

  group('streaks', () {
    test('switching them off hides the number, keeps the count and travels', () {
      fit.sessions.add(_workout(DateTime.now(), [kExercises.first.id]));
      expect(fit.shownStreak, fit.currentStreak);
      expect(fit.currentStreak, greaterThan(0));
      fit.setShowStreaks(false);
      expect(fit.shownStreak, 0);
      expect(fit.currentStreak, greaterThan(0));
      expect(slimForWatch(_saved())['showStreaks'], isFalse);
      final file = _saved();
      fit.setShowStreaks(true);
      fit.applyBackup(file);
      expect(fit.showStreaks, isFalse);
      fit.applyBackup(file..remove('showStreaks'));
      expect(fit.showStreaks, isFalse);
      fit.persistNow();
      fit.loadFromStore();
      expect(fit.showStreaks, isFalse);
    });

    test('a streak medal waits quietly while streaks are off, others still show', () {
      fit.setShowStreaks(false);
      for (var i = 0; i < 8; i++) {
        fit.sessions.add(_workout(DateTime.now().subtract(Duration(days: i)), [kExercises.first.id]));
      }
      fit.refreshAwards();
      expect(fit.hasAward(AwardId.streak3), isTrue);
      expect(fit.pendingAwards, isNot(contains(AwardId.streak3)));
      expect(fit.pendingAwards, contains(AwardId.firstWorkout));
    });

    test('food medals do not pop up for a hard time with food, and that leaves no trace', () {
      fit.pendingAwards
        ..clear()
        ..add(AwardId.food1);
      expect(fit.nextCelebration, AwardId.food1);
      final before = jsonEncode(_saved());
      fit.setNeed('eating', true);
      expect(fit.nextCelebration, isNull);
      fit.celebrationShown();
      expect(jsonEncode(_saved()), before);
    });

    test('switching streaks off drops a streak medal that was about to pop up', () {
      for (var i = 0; i < 8; i++) {
        fit.sessions.add(_workout(DateTime.now().subtract(Duration(days: i)), [kExercises.first.id]));
      }
      fit.refreshAwards();
      expect(fit.pendingAwards, contains(AwardId.streak3));
      fit.setShowStreaks(false);
      expect(fit.pendingAwards, isNot(contains(AwardId.streak3)));
    });
  });

  group('food on the phone', () {
    test('a sauce or topping in the name is never lost, and the food says not checked', () {
      _turnOn(['peanut', 'milk']);
      for (final name in [
        'Chicken breast (satay, peanut sauce)',
        'Broccoli (cheese sauce)',
        'Potato (mashed with butter)',
        'Eggs, cheese',
      ]) {
        final options = resolveMealAi(
            parseMealAi(jsonEncode({
              'items': [
                {'food': name, 'grams': 150}
              ],
            })),
            lang: 'en',
            meal: Meal.lunch,
            slots: kDefaultMeals);
        final entry = options.single.items.single.entry;
        expect(entry.name, name);
        expect(fit.foodHitsIn([entry]).map((h) => h.match), contains(FoodMatch.notChecked), reason: name);
      }
      final plain = resolveMealAi(
              parseMealAi(jsonEncode({
                'items': [
                  {'food': 'Grilled chicken breast, skinless', 'grams': 150}
                ],
              })),
              lang: 'en',
              meal: Meal.lunch,
              slots: kDefaultMeals)
          .single
          .items
          .single
          .entry;
      expect(plain.name, 'Chicken Breast');
      expect(fit.foodHitsIn([plain]), isEmpty);
    });

    test('a library food logged in any language is recognised as itself', () {
      _turnOn(['peanut']);
      for (final f in FoodLibrary.foods) {
        for (final name in f.names.values) {
          expect(namesWholeFood(f, name), isTrue, reason: '${f.id} $name');
        }
      }
    });

    test('a restored backup says whether it had food needs', () {
      _turnOn(['peanut']);
      final old = _saved()..remove('foodNeeds');
      fit.applyBackup(old);
      expect(fit.backupHadFoodNeeds, isFalse);
      expect(fit.needs, {'peanut'});
      fit.applyBackup(_saved());
      expect(fit.backupHadFoodNeeds, isTrue);
    });

    test('a recipe is checked by its ingredients, and an own food says not checked', () {
      _turnOn(['egg']);
      expect(fit.foodHits(['a:banana']), isEmpty);
      final eggs = FoodLibrary.foods
          .map((f) => f.item('en'))
          .firstWhere((f) => FoodLibrary.tagsOf(f.id)?.contains.contains('egg') ?? false);
      final own = fit.saveFood(name: 'Mine', macros: const Macros(kcal: 100));
      expect(fit.foodHits(['a:banana', eggs.id]).single.match, FoodMatch.contains);
      expect(fit.foodHits([own.id]).single.match, FoodMatch.notChecked);
      fit.clearNeeds();
      expect(fit.foodHits([own.id, eggs.id]), isEmpty);
      expect(_food, contains('egg'));
    });
  });
}
