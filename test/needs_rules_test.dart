import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/catalog/exercise_traits.dart';
import 'package:gymmane/catalog/needs.dart';
import 'package:gymmane/services/food_library.dart';
import 'package:gymmane/services/need_notes.dart';
import 'package:gymmane/services/needs_rules.dart';

void main() {
  setUpAll(() {
    FoodLibrary.parse(File('assets/data/foods.tsv').readAsStringSync());
    FoodLibrary.parseTags(File('assets/data/food_tags.tsv').readAsStringSync());
    NeedNotes.parse(File('assets/data/need_notes.tsv').readAsStringSync());
  });

  MoveFit fitOf(Set<String> on, String? traits) => moveNoteFor(on, traits).fit;

  group('moves', () {
    test('no needs, or only food needs, leave every move as it is', () {
      expect(moveNoteFor(const {}, 'impact brace'), kPlainMove);
      expect(moveNoteFor(const {'egg', 'vegan'}, 'impact brace'), kPlainMove);
      expect(moveNoteFor(const {'periods', 'asthma', 'adhd'}, null), kPlainMove);
      expect(moveNoteFor(const {'not-a-need'}, 'impact'), kPlainMove);
    });

    test('avoid beats caution, caution beats prefer', () {
      expect(fitOf({'shoulder'}, 'shoulderend overhead supported'), MoveFit.avoid);
      expect(fitOf({'shoulder'}, 'overhead supported'), MoveFit.caution);
      expect(fitOf({'shoulder'}, 'supported'), MoveFit.prefer);
      expect(fitOf({'shoulder'}, 'legs'), MoveFit.neutral);
    });

    test('one need that avoids wins over another that prefers', () {
      final note = moveNoteFor({'menopause', 'balance'}, 'balance standing');
      expect(note.fit, MoveFit.avoid);
      expect(note.needs, ['balance']);
      expect(note.traits, ['balance']);
    });

    test('a move without traits is not checked, and only when a body need is on', () {
      expect(fitOf({'heart'}, null), MoveFit.notChecked);
      expect(fitOf({'milk'}, null), MoveFit.neutral);
    });

    test('a move that works from a chair ignores standing for a wheelchair', () {
      expect(fitOf({'wheelchair'}, 'standing'), MoveFit.avoid);
      expect(fitOf({'wheelchair'}, 'standing chairok'), MoveFit.prefer);
      expect(fitOf({'wheelchair'}, 'standing chairok legs'), MoveFit.avoid);
      expect(fitOf({'fatigue'}, 'standing chairok'), MoveFit.caution);
    });

    test('wanting leg work opens legs, but only for the wheelchair need', () {
      expect(fitOf({'wheelchair'}, 'seated legs'), MoveFit.avoid);
      expect(fitOf({'wheelchair', 'wheelchairlegs'}, 'seated legs'), MoveFit.prefer);
      expect(fitOf({'wheelchair', 'wheelchairlegs'}, 'legs kneeling'), MoveFit.avoid);
    });

    test('a child need counts only while its parent is on', () {
      expect(fitOf({'spinefracture'}, 'twist'), MoveFit.neutral);
      expect(fitOf({'bone'}, 'twist'), MoveFit.caution);
      expect(fitOf({'bone', 'spinefracture'}, 'twist'), MoveFit.avoid);
    });

    test('every built-in move with an avoided trait is an avoid, for every need', () {
      for (final need in kNeeds.where((n) => n.avoid.isNotEmpty && n.id != 'wheelchair')) {
        final on = {need.id, ?need.parent};
        for (final e in kExerciseTraits.entries) {
          final hit = tagWords(e.value).any(need.avoid.contains);
          if (hit) expect(fitOf(on, e.value), MoveFit.avoid, reason: '${need.id} ${e.key}');
        }
      }
    });
  });

  group('after the safety review', () {
    MoveFit fitOf(String need, String id) => moveNoteFor({need}, kExerciseTraits[id]).fit;

    test('sit-ups never come first for pelvic floor trouble', () {
      kExerciseTraits.forEach((id, traits) {
        if (!tagWords(traits).contains('flexion')) return;
        expect(fitOf('pelvicfloor', id), isIn([MoveFit.avoid, MoveFit.caution]), reason: id);
      });
    });

    test('a fast kettlebell pull is flagged in pregnancy and left out with a heart condition', () {
      expect(fitOf('pregnancy', 'kettlebell-high-pull'), MoveFit.caution);
      expect(fitOf('heart', 'kettlebell-high-pull'), MoveFit.avoid);
    });

    test('alcohol is named in pregnancy', () {
      final hit = foodHitsFor({'pregnancy'}, 'a:red-wine', FoodLibrary.tagsOf('a:red-wine')).single;
      expect(hit.match, FoodMatch.contains);
      expect(hit.tags, ['alcohol']);
    });
  });

  group('food', () {
    const milky = FoodTags(contains: {'milk', 'lactose'}, maybe: {'soy'}, diet: {'vegetarian'});

    test('nothing is said without a food need, or when no flag is found', () {
      expect(foodHitsFor(const {}, 'a:x', milky), isEmpty);
      expect(foodHitsFor(const {'knee'}, 'a:x', null), isEmpty);
      expect(foodHitsFor(const {'egg'}, 'a:x', milky), isEmpty);
    });

    test('contains and maybe come from the tags', () {
      expect(foodHitsFor({'milk'}, 'a:x', milky).single.match, FoodMatch.contains);
      expect(foodHitsFor({'milk'}, 'a:x', milky).single.tags, ['milk']);
      expect(foodHitsFor({'soy'}, 'a:x', milky).single.match, FoodMatch.maybe);
      const lupin = FoodTags(contains: {'lupin'});
      expect(foodHitsFor({'peanut'}, 'a:x', lupin).single.match, FoodMatch.maybe);
      expect(foodHitsFor({'lupin'}, 'a:x', lupin).single.match, FoodMatch.contains);
    });

    test('contains comes before maybe', () {
      final hits = foodHitsFor({'soy', 'milk'}, 'a:x', milky);
      expect([for (final h in hits) h.match], [FoodMatch.contains, FoodMatch.maybe]);
      expect(hits.first.need, 'milk');
    });

    test('a food that is not tagged for a diet says check, and only a known clash says it does not fit', () {
      expect(foodHitsFor({'vegan'}, 'a:x', milky).single.match, FoodMatch.contains);
      expect(foodHitsFor({'vegetarian'}, 'a:x', milky), isEmpty);
      expect(foodHitsFor({'vegan'}, 'a:x', const FoodTags(diet: {'vegan', 'vegetarian'})), isEmpty);
      expect(foodHitsFor({'vegan'}, 'a:x', const FoodTags()).single.match, FoodMatch.maybe);
      expect(foodHitsFor({'vegetarian'}, 'a:cheddar-cheese', FoodLibrary.tagsOf('a:cheddar-cheese')).single.match, FoodMatch.maybe);
      expect(foodHitsFor({'vegetarian'}, 'a:chicken-breast', FoodLibrary.tagsOf('a:chicken-breast')).single.match, FoodMatch.contains);
    });

    test('foods named by the need are flagged by id', () {
      expect(foodHitsFor({'halal'}, 'a:blood-pudding', const FoodTags()).single.match, FoodMatch.contains);
      expect(foodHitsFor({'halal'}, 'a:lamb', const FoodTags()).single.match, FoodMatch.maybe);
      expect(foodHitsFor({'pregnancy'}, 'a:brie', const FoodTags()).single.match, FoodMatch.maybe);
    });

    test('a food nobody tagged is not checked, never silently fine', () {
      final hits = foodHitsFor({'egg'}, 'f123', null);
      expect(hits.single.match, FoodMatch.notChecked);
      expect(hits.single.need, '');
    });

    test('merging keeps the strongest finding and says when a part is unknown', () {
      final hits = mergeFoodHits([
        foodHitsFor({'milk', 'soy'}, 'a:x', const FoodTags(maybe: {'milk'})),
        foodHitsFor({'milk', 'soy'}, 'a:y', milky),
        foodHitsFor({'milk', 'soy'}, 'mine', null),
      ]);
      expect(
        [for (final h in hits) (h.need, h.match)],
        [('milk', FoodMatch.contains), ('soy', FoodMatch.maybe), ('', FoodMatch.notChecked)],
      );
    });

    test('every built-in food and dish ingredient has a tag row', () {
      for (final f in FoodLibrary.foods) {
        final item = f.item('en');
        expect(FoodLibrary.tagsOf(item.id), isNotNull, reason: item.id);
      }
    });

    test('every allergy finds at least one built-in food, and no built-in food is left unchecked', () {
      for (final n in kNeeds.where((n) => n.group == NeedGroup.allergy || n.group == NeedGroup.intolerance)) {
        final hits = [
          for (final f in FoodLibrary.foods)
            ...foodHitsFor({n.id}, f.item('en').id, FoodLibrary.tagsOf(f.item('en').id)),
        ];
        expect(
          hits.where((h) => h.match == FoodMatch.contains || h.match == FoodMatch.maybe),
          isNotEmpty,
          reason: n.id,
        );
        expect(hits.where((h) => h.match == FoodMatch.notChecked), isEmpty, reason: n.id);
      }
    });
  });

  group('notes', () {
    test('every need has notes, and every swap names real foods', () {
      final ids = {for (final f in FoodLibrary.foods) f.item('en').id};
      for (final n in kNeeds) {
        final notes = NeedNotes.of(n.id);
        for (final note in notes) {
          expect(const {'hint', 'tip', 'stop', 'swap'}, contains(note.kind), reason: n.id);
          expect(note.text.trim().isNotEmpty || note.foods.isNotEmpty, isTrue, reason: n.id);
          for (final id in note.foods) {
            expect(ids, contains(id), reason: '${n.id} $id');
          }
        }
        expect(notes.where((x) => x.kind == (n.isFood ? 'tip' : 'hint')), isNotEmpty, reason: n.id);
      }
    });

    test('a swap for a food need is never a food that the same need flags', () {
      for (final n in kNeeds.where((n) => n.isFood)) {
        for (final id in NeedNotes.of(n.id).expand((x) => x.foods)) {
          expect(foodHitsFor({n.id}, id, FoodLibrary.tagsOf(id)), isEmpty, reason: '${n.id} -> $id');
        }
      }
    });

    test('allergies say what to do in an emergency', () {
      for (final n in kNeeds.where((n) => n.group == NeedGroup.allergy)) {
        expect(
          NeedNotes.of(n.id).where((x) => x.kind == 'stop' && x.detail == 'now'),
          isNotEmpty,
          reason: n.id,
        );
      }
    });
  });

  group('fasting', () {
    FastBlock? block(int age, double kg, {bool need = false}) =>
        fastBlockFor(age: age, kg: kg, heightCm: 170, needBlocks: need);

    test('off under 18, under BMI 18.5 and for the needs that ask for it', () {
      expect(block(17, 70), FastBlock.age);
      expect(block(18, 70), isNull);
      expect(block(30, 53), FastBlock.lowWeight);
      expect(block(30, 54), isNull);
      expect(block(30, 70, need: true), FastBlock.need);
      expect({
        for (final n in kNeeds)
          if (n.noFasting) n.id,
      }, containsAll(['diabetes', 'pregnancy', 'postpartum', 'missedperiods', 'eating']));
    });
  });
}
