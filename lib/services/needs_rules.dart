import 'dart:math' as math;

import '../catalog/needs.dart';

enum MoveFit { prefer, neutral, caution, avoid, notChecked }

typedef MoveNote = ({MoveFit fit, List<String> needs, List<String> traits});

enum FoodMatch { contains, maybe, notChecked, nothingFound }

typedef FoodHit = ({String need, FoodMatch match, List<String> tags});

enum CutBlock { age, lowWeight, lowGoal, need, older }

enum FastBlock { age, lowWeight, need }

const double kLowBmi = 18.5;

const MoveNote kPlainMove = (fit: MoveFit.neutral, needs: [], traits: []);

class FoodTags {
  const FoodTags({this.contains = const {}, this.maybe = const {}, this.diet = const {}});

  final Set<String> contains;
  final Set<String> maybe;
  final Set<String> diet;
}

Set<String> tagWords(String text) => {
  for (final w in text.split(' '))
    if (w.isNotEmpty) w,
};

List<Need> activeNeeds(Set<String> on) => [
  for (final n in kNeeds)
    if (on.contains(n.id) && (n.parent == null || on.contains(n.parent))) n,
];

bool hasMoveRules(Need n) =>
    n.avoid.isNotEmpty || n.caution.isNotEmpty || n.prefer.isNotEmpty || n.parent != null;

bool hasFoodRules(Need n) =>
    n.contains.isNotEmpty ||
    n.maybe.isNotEmpty ||
    n.contained.isNotEmpty ||
    n.check.isNotEmpty ||
    n.diet != null;

MoveNote moveNoteFor(Set<String> on, String? traits) {
  final needs = [
    for (final n in activeNeeds(on))
      if (hasMoveRules(n)) n,
  ];
  if (needs.isEmpty) return kPlainMove;
  if (traits == null) return (fit: MoveFit.notChecked, needs: const [], traits: const []);
  final has = tagWords(traits);
  final seatedLegs = needs.any((n) => n.id == 'wheelchairlegs');

  Set<String> avoided(Need n) {
    final hit = n.avoid.intersection(has);
    if (n.id == 'wheelchair' && seatedLegs) hit.remove('legs');
    if (has.contains('chairok') && n.prefer.contains('chairok')) hit.remove('standing');
    return hit;
  }

  MoveNote? pick(MoveFit fit, Set<String> Function(Need n) hitsOf) {
    final ids = <String>[];
    final found = <String>{};
    for (final n in needs) {
      final hits = hitsOf(n);
      if (hits.isEmpty) continue;
      ids.add(n.id);
      found.addAll(hits);
    }
    if (ids.isEmpty) return null;
    return (
      fit: fit,
      needs: ids,
      traits: [
        for (final t in has)
          if (found.contains(t)) t,
      ],
    );
  }

  return pick(MoveFit.avoid, avoided) ??
      pick(MoveFit.caution, (n) => n.caution.intersection(has)) ??
      pick(MoveFit.prefer, (n) => n.prefer.intersection(has)) ??
      kPlainMove;
}

int moveRank(MoveFit fit) => switch (fit) {
  MoveFit.prefer => 0,
  MoveFit.neutral || MoveFit.notChecked => 1,
  MoveFit.caution => 2,
  MoveFit.avoid => 3,
};

List<FoodHit> foodHitsFor(Set<String> on, String id, FoodTags? tags) {
  final needs = [
    for (final n in activeNeeds(on))
      if (hasFoodRules(n)) n,
  ];
  if (needs.isEmpty) return const [];
  if (tags == null) return const [(need: '', match: FoodMatch.notChecked, tags: [])];
  final sure = <FoodHit>[], maybe = <FoodHit>[];
  for (final n in needs) {
    final inside = n.contains.intersection(tags.contains);
    final offDiet = n.diet != null && !tags.diet.contains(n.diet);
    if (inside.isNotEmpty || n.contained.contains(id)) {
      sure.add((need: n.id, match: FoodMatch.contains, tags: [...inside]));
      continue;
    }
    final traces = {
      ...n.contains.intersection(tags.maybe),
      ...n.maybe.intersection(tags.contains),
      ...n.maybe.intersection(tags.maybe),
    };
    if (traces.isNotEmpty || offDiet || n.check.contains(id)) {
      maybe.add((need: n.id, match: FoodMatch.maybe, tags: [...traces]));
    }
  }
  return [...sure, ...maybe];
}

List<FoodHit> mergeFoodHits(Iterable<List<FoodHit>> all) {
  final sure = <String, Set<String>>{}, maybe = <String, Set<String>>{};
  var unknown = false;
  for (final hits in all) {
    for (final h in hits) {
      switch (h.match) {
        case FoodMatch.contains:
          (sure[h.need] ??= {}).addAll(h.tags);
        case FoodMatch.maybe:
          (maybe[h.need] ??= {}).addAll(h.tags);
        case FoodMatch.notChecked:
          unknown = true;
        case FoodMatch.nothingFound:
          break;
      }
    }
  }
  return [
    for (final e in sure.entries) (need: e.key, match: FoodMatch.contains, tags: [...e.value]),
    for (final e in maybe.entries)
      if (!sure.containsKey(e.key)) (need: e.key, match: FoodMatch.maybe, tags: [...e.value]),
    if (unknown) (need: '', match: FoodMatch.notChecked, tags: const []),
  ];
}

double bmiOf(double kg, double heightCm) => heightCm <= 0 ? 0 : kg / math.pow(heightCm / 100, 2);

double bmrOf({required int age, required String sex, required double kg, required double heightCm}) =>
    10 * kg + 6.25 * heightCm - 5 * age + (sex == 'male' ? 5 : -161);

CutBlock? cutBlockFor({
  required int age,
  required double kg,
  required double heightCm,
  required double goalKg,
  required bool needBlocks,
}) {
  if (age < 18) return CutBlock.age;
  if (bmiOf(kg, heightCm) < kLowBmi) return CutBlock.lowWeight;
  if (goalKg > 0 && bmiOf(goalKg, heightCm) < kLowBmi) return CutBlock.lowGoal;
  if (needBlocks) return CutBlock.need;
  if (age > 64) return CutBlock.older;
  return null;
}

FastBlock? fastBlockFor({
  required int age,
  required double kg,
  required double heightCm,
  required bool needBlocks,
}) {
  if (age < 18) return FastBlock.age;
  if (bmiOf(kg, heightCm) < kLowBmi) return FastBlock.lowWeight;
  return needBlocks ? FastBlock.need : null;
}

const _teenBoys = [1800, 2000, 2200, 2200, 2400, 2600, 2800, 2800];
const _teenGirls = [1800, 1800, 2000, 2000, 2000, 2000, 2000, 2000];

int teenFloor(int age, String sex) =>
    age >= 18 ? 0 : (sex == 'male' ? _teenBoys : _teenGirls)[(age - 10).clamp(0, 7)];

int energyFloor({
  required int age,
  required String sex,
  required double kg,
  required double heightCm,
  required int tdee,
}) {
  final usual = math.min(sex == 'male' ? 1500 : 1200, tdee);
  final bmr = bmrOf(age: age, sex: sex, kg: kg, heightCm: heightCm).ceil();
  final adult = math.max(1200, math.max(usual, math.min(bmr, tdee)));
  return math.max(adult, teenFloor(age, sex));
}

({int kcal, int cut}) suggestedEnergy({
  required int age,
  required String sex,
  required double kg,
  required double heightCm,
  required double goalKg,
  required int tdee,
  required CutBlock? block,
}) {
  final gap = goalKg <= 0 ? 0.0 : goalKg - kg;
  final cutting = gap < -0.5 && block == null;
  final gaining = gap > 0.5;
  final floor = energyFloor(age: age, sex: sex, kg: kg, heightCm: heightCm, tdee: tdee);
  final change = cutting
      ? -math.min(500.0, tdee * 0.2)
      : gaining
      ? math.min(300.0, tdee * 0.1)
      : 0.0;
  final top = math.max(floor, tdee + math.max(0, change.floor()));
  final aim = (tdee + change) / 10;
  var kcal = (cutting ? aim.ceil() : aim.round()) * 10;
  if (kcal < floor) kcal = (floor / 10).ceil() * 10;
  if (kcal > top) kcal = math.max(top ~/ 10 * 10, floor);
  kcal = kcal.clamp(1200, 9000);
  return (kcal: kcal, cut: cutting ? math.max(0, tdee - kcal) : 0);
}
