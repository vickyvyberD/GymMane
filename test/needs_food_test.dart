import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/models/nutrition.dart';
import 'package:gymmane/screens/nutrition_screen.dart';
import 'package:gymmane/screens/share_sheet.dart';
import 'package:gymmane/services/food_library.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/need_notes.dart';
import 'package:gymmane/services/needs_rules.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/food_flag.dart';
import 'package:gymmane/widgets/share_cards.dart' show ShareKind;
import 'package:gymmane/widgets/ui_kit.dart' show PrimaryButton;
import 'package:shared_preferences/shared_preferences.dart';

FoodItem _tagged(String tag) => FoodLibrary.foods
    .map((f) => f.item('en'))
    .firstWhere((f) => FoodLibrary.tagsOf(f.id)?.contains.contains(tag) ?? false);

FoodItem _plain() => FoodLibrary.foods.map((f) => f.item('en')).firstWhere((f) => f.id == 'a:banana');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('Nunito');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
      font.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
    }
    await font.load();
    FoodLibrary.parse(File('assets/data/foods.tsv').readAsStringSync());
    FoodLibrary.parseDishes(File('assets/data/dishes.tsv').readAsStringSync());
    FoodLibrary.parseTags(File('assets/data/food_tags.tsv').readAsStringSync());
    NeedNotes.parse(File('assets/data/need_notes.tsv').readAsStringSync());
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    setAppLanguage('en');
    fit.setUnits('kg');
    fit.setNutritionBeta(true);
    fit.profile
      ..age = 30
      ..sex = 'male'
      ..heightCm = 178
      ..weightKg = 80;
  });

  tearDown(() => fit.resetAllData());

  Future<void> open(WidgetTester tester, void Function(BuildContext context) show, {double scale = 1}) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(onPressed: () => show(context), child: const Text('open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> screen(WidgetTester tester, {double scale = 1}) async {
    tester.view.physicalSize = const Size(1080, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(body: NutritionScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  }

  group('what a flag says', () {
    test('a list row never names a private need', () {
      fit.setNeed('pregnancy', true);
      for (final f in FoodLibrary.foods) {
        for (final line in foodFlagLines(fit.foodHits([f.id]), named: false)) {
          expect(line.text, isNot(contains(t.needLabel('pregnancy'))), reason: f.id);
        }
      }
      expect(foodFlagLines(fit.foodHits(['a:red-wine']), named: false).first.text, t.foodContains(t.foodTagAlcohol));
      expect(foodFlagLines(fit.foodHits(['a:brie'])).single.text, t.foodCheckFor(t.needLabel('pregnancy')));
    });

    List<String> texts(Set<String> on, FoodTags? tags, {String id = 'a:x'}) => [
      for (final l in foodFlagLines(foodHitsFor(on, id, tags))) l.text,
    ];

    test('an allergy names the thing, a diet names the diet, and nothing found says nothing', () {
      const milky = FoodTags(contains: {'milk'}, diet: {'vegetarian'});
      expect(texts({'milk'}, milky), [t.foodContains(t.foodTagLabel('milk'))]);
      expect(texts({'vegan'}, milky), [t.foodNotFor(t.needLabel('vegan'))]);
      expect(texts({'milk', 'vegan'}, milky), [
        t.foodContains(t.foodTagLabel('milk')),
        t.foodNotFor(t.needLabel('vegan')),
      ]);
      expect(texts({'egg'}, milky), isEmpty);
      expect(texts({'milk'}, const FoodTags(maybe: {'milk'})), [t.foodMayContain(t.foodTagLabel('milk'))]);
      expect(texts({'halal'}, const FoodTags(), id: 'a:lamb'), [t.foodCheckFor(t.needLabel('halal'))]);
      expect(texts({'egg'}, null), [t.foodNotChecked]);
    });

    test('no flag text ever calls a food safe', () {
      for (final line in [
        t.foodNotChecked,
        t.foodNotCheckedHint,
        t.needsFoodCheck,
        t.foodContains('x'),
        t.foodMayContain('x'),
      ]) {
        expect(RegExp(r'\b(is|are) safe\b', caseSensitive: false).hasMatch(line), isFalse, reason: line);
      }
    });
  });

  testWidgets('the food sheet and the log sheet say what is inside, with an icon', (tester) async {
    fit.setNeed('egg', true);
    final egg = _tagged('egg');
    await open(tester, (c) => showFoodInfoSheet(c, egg, fit.defaultMeal));
    final flag = find.byType(FoodFlagCard);
    expect(flag, findsOneWidget);
    expect(
      find.descendant(of: flag, matching: find.text(t.foodContains(t.foodTagLabel('egg')))),
      findsOneWidget,
    );
    expect(find.descendant(of: flag, matching: find.byType(Icon)), findsOneWidget);
    Navigator.of(tester.element(flag)).pop();
    await tester.pumpAndSettle();
    await open(tester, (c) => showLogFoodSheet(c, egg, fit.defaultMeal));
    expect(find.text(t.foodContains(t.foodTagLabel('egg'))), findsOneWidget);
  });

  testWidgets('a checked food with no flag shows nothing, and an own food says not checked', (tester) async {
    fit.setNeed('egg', true);
    await open(tester, (c) => showFoodInfoSheet(c, _plain(), fit.defaultMeal));
    expect(find.descendant(of: find.byType(FoodFlagCard), matching: find.byType(Text)), findsNothing);
    Navigator.of(tester.element(find.byType(FoodFlagCard))).pop();
    await tester.pumpAndSettle();
    final own = fit.saveFood(name: 'My loaf', macros: const Macros(kcal: 240));
    await open(tester, (c) => showFoodInfoSheet(c, own, fit.defaultMeal));
    expect(find.text(t.foodNotChecked), findsOneWidget);
    expect(find.text(t.foodNotCheckedHint), findsOneWidget);
  });

  testWidgets('without food needs there is no flag anywhere', (tester) async {
    fit.setNeed('knee', true);
    await open(tester, (c) => showFoodInfoSheet(c, _tagged('egg'), fit.defaultMeal));
    expect(find.descendant(of: find.byType(FoodFlagCard), matching: find.byType(Text)), findsNothing);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('search results show the flag without overflowing at x$scale', (tester) async {
      fit.setNeed('egg', true);
      fit.setNeed('vegan', true);
      await open(tester, (c) => showAddFoodSheet(c, fit.defaultMeal), scale: scale);
      await tester.enterText(find.byType(TextField).first, 'egg');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining(t.foodContains(t.foodTagLabel('egg')), findRichText: true), findsWidgets);
    });

    testWidgets('meal rows show the flag without overflowing at x$scale', (tester) async {
      fit.setNeed('egg', true);
      fit.logFood(_tagged('egg'));
      fit.logFood(_plain());
      await screen(tester, scale: scale);
      expect(find.textContaining(t.foodContains(t.foodTagLabel('egg')), findRichText: true), findsOneWidget);
    });
  }

  testWidgets('a saved recipe is checked by its ingredients', (tester) async {
    fit.setNeed('egg', true);
    fit.logFood(_plain());
    fit.logFood(_tagged('egg'));
    final recipe = fit.saveRecipe('Breakfast', fit.entriesOn(fit.nutritionDay))!;
    await open(tester, (c) => showRecipeSheet(c, recipe, fit.defaultMeal));
    expect(
      find.descendant(
        of: find.byType(FoodFlagCard),
        matching: find.text(t.foodContains(t.foodTagLabel('egg'))),
      ),
      findsOneWidget,
    );
    expect(find.byType(FoodFlagRow), findsNWidgets(2));
  });

  group('goals', () {
    testWidgets('a planned cut is said out loud', (tester) async {
      fit.setWeightGoal(72);
      await open(tester, showGoalsSheet);
      expect(find.text(t.goalCutNote('${fit.plannedCut} ${fit.energyUnit}')), findsOneWidget);
      expect(find.text(t.needsTitle), findsOneWidget);
    });

    for (final (name, set, text) in [
      ('under 18', () => fit.profile.age = 16, () => t.goalNoCutAge),
      ('over 64', () => fit.profile.age = 70, () => t.goalNoCutOlder),
      ('low weight', () => fit.profile.weightKg = 55, () => t.goalNoCutLowWeight),
      ('low goal', () => fit.setWeightGoal(55), () => t.goalNoCutLowGoal),
      ('need', () => fit.setNeed('eating', true), () => t.goalNoCutNeed),
    ]) {
      testWidgets('no cut, and why: $name', (tester) async {
        fit.setWeightGoal(50);
        if (name != 'low goal' && name != 'low weight') fit.setWeightGoal(72);
        set();
        await open(tester, showGoalsSheet);
        expect(find.text(text()), findsOneWidget);
        expect(fit.plannedCut, 0);
      });
    }

    testWidgets('a low typed goal gets a question and one button, and is not changed by itself', (
      tester,
    ) async {
      fit.setNeed('pregnancy', true);
      fit.setNutritionGoals(const NutritionGoals(kcal: 1400, protein: 100));
      await open(tester, showGoalsSheet);
      expect(find.text(t.goalReview), findsOneWidget);
      expect(fit.nutritionGoals.kcal, 1400);
      final use = find.widgetWithText(PrimaryButton, t.goalReviewUse);
      await tester.ensureVisible(use);
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(fit.nutritionGoals.kcal, greaterThan(fit.profileTdee - 100));
      expect(find.text(t.goalReview), findsNothing);
    });

    testWidgets('general protein and water are explained', (tester) async {
      fit.setNeed('kidney', true);
      await open(tester, showGoalsSheet, scale: 2);
      expect(find.text(t.goalGeneralProtein), findsOneWidget);
      expect(find.text(t.goalGeneralWater), findsOneWidget);
      expect(find.text(t.goalsFromProfileHint), findsNothing);
    });

    testWidgets('the row opens Your needs', (tester) async {
      await open(tester, showGoalsSheet);
      await tester.ensureVisible(find.text(t.needsTitle));
      await tester.tap(find.text(t.needsTitle));
      await tester.pumpAndSettle();
      expect(fit.route, 'preferences/needs');
      expect(find.text(t.needsTitle), findsNothing);
      fit.resetRoute('home');
    });
  });

  testWidgets('the share sheet has no streak card while streaks are off', (tester) async {
    await open(tester, (c) => showShareSheet(c, initial: ShareKind.streak));
    expect(find.text(t.shareStreak), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    fit.setShowStreaks(false);
    await open(tester, (c) => showShareSheet(c, initial: ShareKind.streak));
    expect(find.text(t.shareStreak), findsNothing);
    expect(find.text(t.shareStreakLabel), findsNothing);
    expect(find.text(t.shareBody), findsWidgets);
  });

  group('fasting', () {
    testWidgets('off: the card says why and offers no start', (tester) async {
      fit.setTracker(Tracker.fasting, true);
      await screen(tester);
      expect(find.text(t.fastingOff), findsNothing);
      expect(find.text(t.fastStart), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      fit.setNeed('diabetes', true);
      await screen(tester);
      expect(find.text(t.fastingOff), findsOneWidget);
      expect(find.text(t.fastingOffNeed), findsOneWidget);
      expect(find.text(t.fastStart), findsNothing);
    });

    testWidgets('off: the sheet has no plans and no way to add a fast', (tester) async {
      fit.setNeed('eating', true);
      await open(tester, showFastingSheet);
      expect(find.text(t.fastingOff), findsOneWidget);
      expect(find.text('16:8'), findsNothing);
      expect(find.text(t.fastAdd), findsNothing);
      fit.setNeed('eating', false);
      await tester.pumpAndSettle();
      expect(find.text('16:8'), findsOneWidget);
      expect(find.text(t.fastAdd), findsOneWidget);
    });
  });
}
