import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/state/fit_state.dart';

void main() {
  testWidgets('selecting a muscle updates the Train screen immediately', (tester) async {

    fit.onboarded = true;
    fit.route = 'train';
    fit.trainStep = 'select';
    fit.selectedMuscles.clear();

    await tester.pumpWidget(const GymManeApp());
    await tester.pumpAndSettle();

    bool picked() => tester
        .widgetList<Semantics>(find.ancestor(of: find.text('Chest'), matching: find.byType(Semantics)))
        .any((s) => s.properties.selected ?? false);

    expect(find.text('Chest'), findsOneWidget);
    expect(picked(), isFalse);

    fit.toggleMuscle('chest');
    await tester.pump();

    expect(find.text('Chest'), findsOneWidget);
    expect(picked(), isTrue);

    fit.toggleMuscle('chest');
    await tester.pump();
    expect(picked(), isFalse);

    fit.route = 'home';
  });
}
