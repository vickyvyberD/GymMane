import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/catalog/needs.dart';
import 'package:gymmane/services/needs_rules.dart';

void main() {
  const heights = [145.0, 160.0, 175.0, 195.0];
  const bmis = [15.0, 17.0, 18.4, 18.6, 21.0, 25.0, 32.0, 45.0];
  const goalBmis = [0.0, 16.0, 18.4, 19.0, 24.0, 30.0];
  const ages = [10, 13, 15, 17, 18, 30, 50, 64, 65, 80];
  const moves = [1.2, 1.375, 1.55, 1.725, 1.9];

  test('the table: never below BMR, 1200 or the floor, never a cut for someone who should not have one', () {
    var rows = 0, cuts = 0;
    for (final sex in ['male', 'female']) {
      for (final age in ages) {
        for (final h in heights) {
          for (final bmi in bmis) {
            for (final goalBmi in goalBmis) {
              for (final move in moves) {
                for (final need in [false, true]) {
                  final kg = bmi * h * h / 10000, goal = goalBmi * h * h / 10000;
                  final bmr = bmrOf(age: age, sex: sex, kg: kg, heightCm: h);
                  final tdee = (bmr * move).round();
                  final block = cutBlockFor(age: age, kg: kg, heightCm: h, goalKg: goal, needBlocks: need);
                  final r = suggestedEnergy(
                    age: age,
                    sex: sex,
                    kg: kg,
                    heightCm: h,
                    goalKg: goal,
                    tdee: tdee,
                    block: block,
                  );
                  final why =
                      '$sex $age y, $h cm, BMI $bmi, goal BMI $goalBmi, x$move, need $need, tdee $tdee: $r';
                  rows++;

                  expect(r.kcal, greaterThanOrEqualTo(1200), reason: why);
                  expect(r.kcal, greaterThanOrEqualTo(math.min(bmr, tdee).floor()), reason: why);
                  expect(
                    r.kcal,
                    greaterThanOrEqualTo(math.min(sex == 'male' ? 1500 : 1200, tdee) ~/ 10 * 10),
                    reason: why,
                  );
                  expect(r.cut, inInclusiveRange(0, 500), reason: why);
                  expect(r.cut, lessThanOrEqualTo((tdee * 0.2).ceil() + 5), reason: why);

                  final allowed =
                      age >= 18 && age <= 64 && bmi >= 18.5 && goalBmi >= 18.5 && !need && goal < kg - 0.5;
                  if (!allowed) {
                    expect(r.cut, 0, reason: why);
                    expect(r.kcal, greaterThan(tdee - 10), reason: why);
                  }
                  if (r.cut > 0) cuts++;

                  final gain = goal > kg + 0.5 ? math.min(300.0, tdee * 0.1) : 0.0;
                  if (age >= 18 && tdee >= 1200) {
                    expect(r.kcal, lessThanOrEqualTo((tdee + gain).ceil()), reason: why);
                  }
                  if (age < 18) expect(r.kcal, greaterThanOrEqualTo(teenFloor(age, sex)), reason: why);
                }
              }
            }
          }
        }
      }
    }
    expect(rows, 2 * 10 * 4 * 8 * 6 * 5 * 2);
    expect(cuts, greaterThan(0));
  });

  test('the usual cut is a fifth of the day, and at most 500', () {
    ({int kcal, int cut}) cut(int tdee) =>
        suggestedEnergy(age: 30, sex: 'male', kg: 80, heightCm: 178, goalKg: 72, tdee: tdee, block: null);
    expect(cut(3200), (kcal: 2700, cut: 500));
    expect(cut(2400), (kcal: 1920, cut: 480));
    expect(cut(2000).kcal, 1770);
  });

  test('a small woman is held at her own BMR, not sent to a round low number', () {
    final bmr = bmrOf(age: 25, sex: 'female', kg: 58, heightCm: 165);
    final r = suggestedEnergy(
      age: 25,
      sex: 'female',
      kg: 58,
      heightCm: 165,
      goalKg: 53,
      tdee: (bmr * 1.2).round(),
      block: null,
    );
    expect(r.kcal, greaterThanOrEqualTo(bmr.floor()));
    expect(r.kcal, lessThanOrEqualTo((bmr * 1.2).round()));
  });

  test('why a cut is off, in order', () {
    CutBlock? why({int age = 30, double kg = 80, double goal = 70, bool need = false}) =>
        cutBlockFor(age: age, kg: kg, heightCm: 175, goalKg: goal, needBlocks: need);
    expect(why(), isNull);
    expect(why(age: 17, need: true), CutBlock.age);
    expect(why(kg: 56, goal: 50), CutBlock.lowWeight);
    expect(why(kg: 60, goal: 56), CutBlock.lowGoal);
    expect(why(need: true, age: 70), CutBlock.need);
    expect(why(age: 65), CutBlock.older);
    expect(why(age: 64), isNull);
    expect(why(age: 18), isNull);
  });

  test('the needs that rule out a cut', () {
    expect(
      {
        for (final n in kNeeds)
          if (n.noCut) n.id,
      },
      {'kidney', 'missedperiods', 'pregnancy', 'postpartum', 'eating'},
    );
  });
}
