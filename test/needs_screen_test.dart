import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/catalog/needs.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/screens/needs_screen.dart';
import 'package:gymmane/screens/settings_screen.dart';
import 'package:gymmane/services/food_library.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/need_notes.dart';
import 'package:gymmane/services/needs_rules.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/need_note.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _open(WidgetTester tester, String route) async {
  tester.view.physicalSize = const Size(400, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  fit.route = route;
  await tester.pumpWidget(const GymManeApp());
  await _settle(tester);
}

String _moveWith(MoveFit want) => fit.allExercises.firstWhere((e) => fit.moveNote(e.id).fit == want).id;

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
    fit.clearNeeds();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  tearDown(() {
    fit.clearNeeds();
    fit.resetAllData();
    fit.route = 'home';
    setAppLanguage('en');
  });

  group('search', () {
    List<String> ids(String q) => [for (final n in findNeeds(q)) n.id];

    test('loose words find the row', () {
      expect(ids('knee'), contains('knee'));
      expect(ids('KNEE'), contains('knee'));
      expect(ids('  bad knees  '), contains('knee'));
      expect(ids('milk').first, 'milk');
      expect(ids('dairy'), containsAll(['milk', 'lactose']));
      expect(ids('gluten'), containsAll(['coeliac', 'glutensens', 'wheat']));
      expect(ids('celiac'), contains('coeliac'));
      expect(ids('seafood'), contains('shellfish'));
      expect(ids('allergies'), contains('egg'));
      expect(ids('tremor'), contains('neuro'));
      expect(ids('pregnancy'), contains('pregnancy'));
      expect(ids('menstrual'), contains('periods'));
      expect(ids('cannot sleep'), contains('stress'));
    });

    test('accents do not matter, in either language', () {
      expect(ids('kneé'), contains('knee'));
      setAppLanguage('es');
      expect(ids('milk'), contains('milk'));
    });

    test('nothing typed or nothing close gives nothing', () {
      expect(ids(''), isEmpty);
      expect(ids('  '), isEmpty);
      expect(ids('zzqx'), isEmpty);
    });

    test('every need can be found by its own label', () {
      for (final n in kNeeds) {
        expect(ids(t.needLabel(n.id)), contains(n.parent ?? n.id), reason: n.id);
      }
    });
  });

  test('every need sits on one page, and food needs share one', () {
    for (final n in kNeeds) {
      expect(kNeedPages, contains(pageOfNeed(n)), reason: n.id);
      expect(n.isFood, pageOfNeed(n) == 'food', reason: n.id);
    }
  });

  testWidgets('Settings leads to Your needs, near the top', (tester) async {
    await _open(tester, 'preferences');
    final general = tester.getTopLeft(find.text('General')).dy;
    final needs = tester.getTopLeft(find.text('Your needs')).dy;
    final training = tester.getTopLeft(find.text('Training')).dy;
    expect(needs, greaterThan(general));
    expect(needs, lessThan(training));
    await tester.tap(find.text('Your needs'));
    await _settle(tester);
    expect(fit.route, 'preferences/needs');
    expect(find.text(t.needsIntro), findsOneWidget);
    expect(find.text(t.needsPrivacy), findsOneWidget);
  });

  test('Settings search opens the right needs page', () {
    final rows = const SettingsScreen().searchRows;
    for (final page in kNeedPages) {
      expect(rows, contains(('needs', needPageTitle(page))));
    }
    expect(rows, contains(('needs-support', t.supportTitle)));
    expect(rows.map((r) => r.$2).where((r) => r.toLowerCase() == 'support'), isEmpty);
    expect(rows, contains(('needs', t.showStreaks)));
  });

  testWidgets('six groups, counts, and back steps out one page at a time', (tester) async {
    fit.route = 'home';
    fit.pushRoute('preferences');
    fit.setNeed('knee', true);
    fit.setNeed('hip', true);
    fit.setNeed('milk', true);
    await _open(tester, 'preferences/needs');
    for (final page in kNeedPages) {
      expect(find.text(needPageTitle(page)), findsOneWidget, reason: page);
    }
    expect(find.text('2 on'), findsOneWidget);
    expect(find.text('1 on'), findsOneWidget);
    await tester.tap(find.text(t.needsGroupJoints));
    await _settle(tester);
    expect(fit.route, 'preferences/needs-joints');
    expect(find.text(t.needLabel('knee')), findsOneWidget);
    expect(find.text(t.needLabel('milk')), findsNothing);
    await tester.tap(find.bySemanticsLabel(t.a11yBack).first);
    await _settle(tester);
    expect(fit.route, 'preferences/needs');
  });

  testWidgets('a switch shows what it does at once', (tester) async {
    await _open(tester, 'preferences/needs-joints');
    final hint = needHint(kNeedById['knee']!);
    expect(hint, isNotEmpty);
    expect(find.text(hint), findsNothing);
    await tester.tap(find.text(t.needLabel('knee')));
    await _settle(tester);
    expect(fit.needs, contains('knee'));
    expect(find.text(hint), findsOneWidget);
    expect(find.text(t.needsMore), findsOneWidget);
    await tester.tap(find.text(t.needLabel('knee')));
    await _settle(tester);
    expect(fit.needs, isEmpty);
    expect(find.text(hint), findsNothing);
  });

  testWidgets('a child question appears indented under its parent', (tester) async {
    await _open(tester, 'preferences/needs-joints');
    final child = find.text(t.needLabel('spinefracture'));
    expect(child, findsNothing);
    await tester.tap(find.text(t.needLabel('bone')));
    await _settle(tester);
    expect(child, findsOneWidget);
    expect(tester.getTopLeft(child).dx, greaterThan(tester.getTopLeft(find.text(t.needLabel('bone'))).dx));
    await tester.tap(child);
    await _settle(tester);
    expect(fit.needs, {'bone', 'spinefracture'});
    await tester.tap(find.text(t.needLabel('bone')));
    await _settle(tester);
    expect(fit.needs, isEmpty);
  });

  testWidgets('food has three parts and says to read the packet', (tester) async {
    await _open(tester, 'preferences/needs-food');
    for (final part in [t.needsFoodAllergies, t.needsFoodSensitive, t.needsFoodDiet, t.needsFoodCheck]) {
      expect(find.text(part), findsOneWidget);
    }
    for (final n in kNeeds.where((n) => n.isFood)) {
      expect(find.text(t.needLabel(n.id)), findsOneWidget, reason: n.id);
    }
  });

  testWidgets('no row depends on sex', (tester) async {
    for (final sex in ['male', 'female']) {
      fit.profile.sex = sex;
      await _open(tester, 'preferences/needs-cycle');
      for (final n in kNeeds.where((n) => n.group == NeedGroup.cycle)) {
        expect(find.text(t.needLabel(n.id)), findsOneWidget, reason: '$sex ${n.id}');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('typing finds a row and its switch works from there', (tester) async {
    await _open(tester, 'preferences/needs');
    await tester.enterText(find.byType(TextField), 'KNÉE');
    await _settle(tester);
    expect(find.text(t.needLabel('knee')), findsOneWidget);
    expect(find.text(t.needsGroupMind), findsNothing);
    await tester.tap(find.text(t.needLabel('knee')));
    await _settle(tester);
    expect(fit.needs, {'knee'});
    await tester.enterText(find.byType(TextField), 'zzqx');
    await _settle(tester);
    expect(find.text(t.needsNoMatch('zzqx')), findsOneWidget);
  });

  testWidgets('clear asks first, then clears everything', (tester) async {
    await _open(tester, 'preferences/needs');
    expect(find.text(t.needsClear), findsNothing);
    fit.setNeed('knee', true);
    fit.setNeed('milk', true);
    await _settle(tester);
    await tester.tap(find.text(t.needsClear));
    await _settle(tester);
    expect(find.text(t.needsClearAsk), findsOneWidget);
    expect(fit.needs, {'knee', 'milk'});
    await tester.tap(find.text(t.needsClear).last);
    await _settle(tester);
    expect(fit.needs, isEmpty);
    await tester.pump(const Duration(seconds: 6));
  });

  group('the sheet', () {
    Future<void> sheet(WidgetTester tester, String id) async {
      fit.setNeed(id, true);
      await _open(tester, 'preferences/needs-${pageOfNeed(kNeedById[id]!)}');
      await tester.tap(find.text(t.needsMore).first);
      await _settle(tester);
    }

    testWidgets('puts emergency lines above the calmer ones', (tester) async {
      await sheet(tester, 'kidney');
      final now = tester.getTopLeft(find.text(t.needStopNow)).dy;
      final today = tester.getTopLeft(find.text(t.needStopToday)).dy;
      expect(now, lessThan(today));
      expect(today, lessThan(tester.getTopLeft(find.text(t.needChanges)).dy));
      expect(find.text(t.needAskFirst), findsOneWidget);
      expect(find.text(t.needsNotAdvice), findsWidgets);
      expect(find.text(t.needsEnglishOnly), findsNothing);
    });

    testWidgets('lists what is left out, flagged and put first', (tester) async {
      await sheet(tester, 'heart');
      final need = kNeedById['heart']!;
      for (final (title, traits) in [
        (t.needLeftOut, need.avoid),
        (t.needFlagged, need.caution),
        (t.needPutFirst, need.prefer),
      ]) {
        expect(find.text(title), findsOneWidget);
        expect(find.text(traits.map(t.traitLabel).join(', ')), findsOneWidget);
      }
    });

    testWidgets('swaps skip foods that clash with the other choices', (tester) async {
      fit.setNeed('soy', true);
      await sheet(tester, 'milk');
      final swaps = fit.needNotesFor('milk').where((n) => n.kind == 'swap').toList();
      expect(swaps, isNotEmpty);
      final shown = [
        for (final w in tester.widgetList<Text>(find.byType(Text)))
          if (w.data case final String s) s,
      ].join('\n');
      expect(shown, contains(swaps.first.text));
      expect(shown, isNot(contains('Tofu')));
      expect(shown, isNot(contains('Soy Milk')));
      expect(shown, contains('Oat Milk'));
    });

    testWidgets('says so when it can only speak English', (tester) async {
      setAppLanguage('es');
      await sheet(tester, 'kidney');
      expect(find.text(t.needsEnglishOnly), findsNWidgets(2));
    });
  });

  group('exercise notes', () {
    Future<void> card(WidgetTester tester, String id) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Column(
              children: [
                MoveNoteCard(exerciseId: id),
                MoveNoteLine(exerciseId: id),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('no needs, no note', (tester) async {
      await card(tester, 'EIeI8Vf');
      expect(find.byType(Icon), findsNothing);
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('says why in words with an icon, and that the choice is theirs', (tester) async {
      fit.setNeed('heart', true);
      for (final (want, title) in [(MoveFit.avoid, t.moveLeftOut), (MoveFit.caution, t.moveCareful)]) {
        final id = _moveWith(want);
        final note = fit.moveNote(id);
        await card(tester, id);
        expect(find.text(title), findsOneWidget);
        expect(find.byIcon(moveFitIcon(want)), findsNWidgets(2));
        expect(find.text(t.moveBecause(traitNames(note.traits))), findsOneWidget);
        expect(find.textContaining(t.needLabel('heart')), findsNothing);
        expect(find.text(t.moveStillYours), want == MoveFit.avoid ? findsOneWidget : findsNothing);
      }
    });

    testWidgets('an own exercise is marked as not checked, only when a body need is on', (tester) async {
      final id = fit.addCustomExercise(name: 'Garden lift', primary: 'back', equipment: 'Barbell');
      await card(tester, id);
      expect(find.text(t.moveNotChecked), findsNothing);
      fit.setNeed('knee', true);
      await card(tester, id);
      expect(find.text(t.moveNotChecked), findsOneWidget);
      fit.persistNow();
    });

    testWidgets('the live row never prints the need, only the movement', (tester) async {
      fit.setNeed('heart', true);
      final id = _moveWith(MoveFit.caution);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: MoveNoteLine(exerciseId: id)),
        ),
      );
      expect(find.textContaining(t.moveCareful), findsOneWidget);
      expect(find.textContaining(t.needLabel('heart')), findsNothing);
    });
  });

  testWidgets('the switch rows speak: name, on or off, and a tap', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester, 'preferences/needs-joints');
    final node = find.semantics.byLabel(t.needLabel('knee'));
    expect(node.evaluate().single, isSemantics(hasToggledState: true, isToggled: false, hasTapAction: true));
    tester.semantics.performAction(node, SemanticsAction.tap);
    await _settle(tester);
    expect(fit.needs, {'knee'});
    expect(node.evaluate().single, isSemantics(hasToggledState: true, isToggled: true));
    expect(find.semantics.byLabel(t.needsMoreOf(t.needLabel('knee'))), findsOne);
    semantics.dispose();
  });
}
