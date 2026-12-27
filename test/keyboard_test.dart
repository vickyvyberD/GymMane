import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/catalog/needs.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/screens/needs_screen.dart';
import 'package:gymmane/services/food_library.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/need_notes.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/theme/app_theme.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _wait(WidgetTester tester, [int times = 6]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

T? _focusedIn<T extends Widget>() {
  final at = FocusManager.instance.primaryFocus?.context;
  return at?.findAncestorWidgetOfExactType<T>();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    FoodLibrary.parse(File('assets/data/foods.tsv').readAsStringSync());
    NeedNotes.parse(File('assets/data/need_notes.tsv').readAsStringSync());
    fit.saveAndExit();
    fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  tearDown(() {
    fit.saveAndExit();
    fit.resetAllData();
    fit.route = 'home';
  });

  Future<void> open(WidgetTester tester, String route) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    fit.route = route;
    await tester.pumpWidget(const GymManeApp());
    await _wait(tester);
  }

  testWidgets('Tab reaches every need switch and Space turns it on', (tester) async {
    await open(tester, 'preferences/needs-joints');
    final all = [
      for (final n in kNeeds)
        if (n.group == NeedGroup.joints && n.parent == null) t.needLabel(n.id),
    ];
    final reached = <String>{};
    for (var i = 0; i < 30 && reached.length < all.length; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await _wait(tester, 2);
      if (_focusedIn<NeedSwitch>() case final s?) reached.add(s.label);
    }
    expect(reached, containsAll(all));
    final last = _focusedIn<NeedSwitch>()!.label;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _wait(tester, 2);
    expect(fit.needs.map(t.needLabel), [last]);
  });

  testWidgets('Settings rows open with Tab and Enter, and the focused one has a ring', (tester) async {
    await open(tester, 'preferences');
    bool onNeeds() {
      final at = FocusManager.instance.primaryFocus?.context;
      if (at == null || _focusedIn<KeyTap>() == null) return false;
      return find
          .descendant(of: find.byElementPredicate((e) => e == at), matching: find.text(t.needsTitle))
          .evaluate()
          .isNotEmpty;
    }

    for (var i = 0; i < 20 && !onNeeds(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await _wait(tester, 2);
    }
    expect(onNeeds(), isTrue);
    final ring = find.byWidgetPredicate((w) =>
        w is DecoratedBox &&
        w.position == DecorationPosition.foreground &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).border?.top.width == 2.5);
    expect(ring, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _wait(tester);
    expect(fit.route, 'preferences/needs');
  });

  testWidgets('a keyboard alone gets from Home to a need switch', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, 'home');
    Future<void> go(Pattern label) async {
      bool there() {
        final at = FocusManager.instance.primaryFocus?.context;
        if (at == null || _focusedIn<KeyTap>() == null) return false;
        final said = [
          ...find
              .descendant(of: find.byElementPredicate((e) => e == at), matching: find.byType(Text))
              .evaluate()
              .map((e) => (e.widget as Text).data ?? ''),
          _focusedIn<Semantics>()?.properties.label ?? '',
        ];
        return said.any((s) => label.matchAsPrefix(s) != null);
      }

      for (var i = 0; i < 60 && !there(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await _wait(tester, 2);
      }
      expect(there(), isTrue, reason: 'Tab never reached $label');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await _wait(tester);
    }

    await go(t.profile.toUpperCase());
    expect(fit.route, 'settings');
    await go(titleCase(t.settings));
    expect(fit.route, 'preferences');
    await go(t.needsTitle);
    expect(fit.route, 'preferences/needs');
    await go(needPageTitle(kNeedPages.first));
    await go(t.needLabel(kNeeds.first.id));
    expect(fit.needs, contains(kNeeds.first.id));
    semantics.dispose();
  });

  testWidgets('with touch only, buttons never take the focus from a text field', (tester) async {
    final field = FocusNode();
    addTearDown(field.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Column(children: [
          TextField(focusNode: field, textInputAction: TextInputAction.next),
          PrimaryButton(label: 'One', onTap: () {}),
          const TextField(key: ValueKey('second')),
        ]),
      ),
    ));
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(field.hasFocus, isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(_focusedIn<TextField>()?.key, const ValueKey('second'));
  });
}
