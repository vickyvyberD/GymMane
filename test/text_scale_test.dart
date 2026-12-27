import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/need_notes.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sections = ['general', 'training', 'alerts', 'home', 'widgets', 'beta', 'data', 'support', 'about'];
const _needPages = [
  'needs',
  'needs-food',
  'needs-joints',
  'needs-health',
  'needs-moving',
  'needs-cycle',
  'needs-mind',
  'needs-support',
];

Future<void> _wait(WidgetTester tester, [int times = 6]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<List<String>> _broken(WidgetTester tester, Future<void> Function() run) async {
  final found = <String>[];
  final old = FlutterError.onError;
  FlutterError.onError = (d) {
    final at = RegExp(r'[a-z_]+\.dart:\d+').firstMatch('$d')?.group(0) ?? '';
    found.add('${d.exceptionAsString().split('\n').first} $at');
  };
  try {
    await run();
  } finally {
    FlutterError.onError = old;
  }
  return found.toSet().toList();
}

Future<void> _scrollThrough(WidgetTester tester) async {
  final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
  if (list.evaluate().isEmpty) return;
  for (var i = 0; i < 14; i++) {
    await tester.drag(list.first, const Offset(0, -520), warnIfMissed: false);
    await _wait(tester, 2);
  }
}

Set<String> _splitWords(WidgetTester tester) {
  final split = <String>{};
  void walk(RenderObject o) {
    if (o is RenderParagraph && o.hasSize && o.size.width > 0) {
      final text = o.text.toPlainText();
      for (final m in RegExp('[A-Za-z]{3,}').allMatches(text)) {
        final rows = {
          for (final b in o.getBoxesForSelection(TextSelection(baseOffset: m.start, extentOffset: m.end)))
            b.top.round(),
        };
        if (rows.length > 1) split.add('"${m[0]}" in "$text"');
      }
    }
    o.visitChildren(walk);
  }

  walk(tester.binding.rootElement!.renderObject!);
  return split;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('Nunito');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      font.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
    }
    await font.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    NeedNotes.parse(File('assets/data/need_notes.tsv').readAsStringSync());
    fit.saveAndExit();
    fit.resetAllData();
    fit.onboarded = true;
    fit.startCountdown = false;
    setAppLanguage('en');
  });

  tearDown(() {
    fit.saveAndExit();
    fit.resetAllData();
    fit.route = 'home';
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const GymManeApp());
    await _wait(tester);
  }

  test('the phone and the app together stop at 200%', () {
    expect(GymManeApp.textScaleOf(const TextScaler.linear(1), 1), 1);
    expect(GymManeApp.textScaleOf(const TextScaler.linear(1.6), 1), closeTo(1.6, 0.001));
    expect(GymManeApp.textScaleOf(const TextScaler.linear(2), 1), 2);
    expect(GymManeApp.textScaleOf(const TextScaler.linear(2), 1.3), 2);
    expect(GymManeApp.textScaleOf(const TextScaler.linear(3), 1), 2);
  });

  testWidgets('the phone setting reaches the text', (tester) async {
    fit.route = 'home';
    await open(tester);
    final at = MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first));
    expect(at.scale(10), closeTo(20, 0.01));
    expect(bigText(tester.element(find.byType(Scaffold).first)), isTrue);
  });

  testWidgets('Home fits at 200%', (tester) async {
    fit.route = 'home';
    expect(
      await _broken(tester, () async {
        await open(tester);
        await _scrollThrough(tester);
      }),
      isEmpty,
    );
  });

  testWidgets('Settings fits at 200%', (tester) async {
    for (final route in ['preferences', for (final s in _sections) 'preferences/$s']) {
      fit.route = route;
      final broken = await _broken(tester, () async {
        await open(tester);
        await _scrollThrough(tester);
      });
      expect(broken, isEmpty, reason: route);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Your needs fits at 200%, with everything on', (tester) async {
    for (final page in _needPages) {
      for (final id in [
        'milk',
        'halal',
        'bone',
        'spinefracture',
        'heart',
        'wheelchair',
        'pregnancy',
        'lowmood',
      ]) {
        fit.setNeed(id, true);
      }
      fit.route = 'preferences/$page';
      final broken = await _broken(tester, () async {
        await open(tester);
        await _scrollThrough(tester);
      });
      expect(broken, isEmpty, reason: page);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Train fits at 200%, picking and reviewing', (tester) async {
    for (final paused in [false, true]) {
      fit.clearNeeds();
      fit.setNeed('knee', true);
      if (paused) fit.setNeed('fatigue', true);
      fit.selectedMuscles.clear();
      fit.trainStep = 'select';
      fit.route = 'train';
      expect(
        await _broken(tester, () async {
          await open(tester);
          await _scrollThrough(tester);
        }),
        isEmpty,
        reason: 'pick, paused $paused',
      );
      fit.selectedMuscles
        ..clear()
        ..addAll(['quads', 'glutes']);
      fit.trainContinue();
      expect(
        await _broken(tester, () async {
          await _wait(tester);
          await _scrollThrough(tester);
        }),
        isEmpty,
        reason: 'review, paused $paused',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the live workout fits at 200%, cards and list', (tester) async {
    for (final list in [false, true]) {
      fit.saveAndExit();
      fit.setNeed('knee', true);
      fit.sessionLayout = list ? 'list' : 'cards';
      final id = fit.createRoutine('Legs');
      for (final e in fit.allExercises.where((e) => e.primary == 'quads').take(3)) {
        fit.toggleRoutineExercise(id, e.id);
      }
      fit.startRoutine(fit.routines.last);
      final broken = await _broken(tester, () async {
        await open(tester);
        fit.toggleSet(0, 0);
        await _wait(tester);
        await _scrollThrough(tester);
      });
      expect(broken, isEmpty, reason: 'list $list');
      fit.saveAndExit();
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the split word check sees a split word, and a plain wrap is fine', (tester) async {
    for (final (width, split) in [(60.0, true), (150.0, false)]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(width: width, child: const Text('No workout planned', style: TextStyle(fontSize: 20))),
          ),
        ),
      );
      expect(_splitWords(tester).isNotEmpty, split, reason: '$width');
    }
  });

  testWidgets('no word is broken over two lines at 200%', (tester) async {
    fit.setNutritionBeta(true);
    final all = <String>{};
    for (final needs in [
      <String>[],
      ['pelvicfloor', 'fatigue', 'lowmood', 'milk'],
    ]) {
      for (final id in needs) {
        fit.setNeed(id, true);
      }
      for (final route in ['home', 'nutrition', 'exercises', 'progress', 'settings', 'preferences']) {
        fit.route = route;
        await open(tester);
        final split = {..._splitWords(tester)};
        final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
        for (var i = 0; i < 6 && list.evaluate().isNotEmpty; i++) {
          await tester.drag(list.first, const Offset(0, -520), warnIfMissed: false);
          await _wait(tester, 2);
          split.addAll(_splitWords(tester));
        }
        if (split.isNotEmpty) debugPrint('SPLIT $route $needs $split');
        all.addAll(split);
        await tester.pumpWidget(const SizedBox());
      }
    }
    expect(all, isEmpty);
  });
}
