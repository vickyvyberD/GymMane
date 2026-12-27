import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/screens/help_topics.dart';
import 'package:gymmane/screens/support_screen.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/widgets/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.saveAndExit();
    fit.resetAllData();
    fit.onboarded = true;
    setAppLanguage('en');
  });

  tearDown(() {
    fit.resetAllData();
    fit.route = 'home';
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    fit.route = 'preferences/needs';
    await tester.pumpWidget(const GymManeApp());
    await _settle(tester);
    await tester.ensureVisible(find.text(t.supportHint));
    await tester.tap(find.text(t.supportHint));
    await _settle(tester);
  }

  testWidgets('danger comes first, then a person to talk to, then the app', (tester) async {
    await open(tester);
    expect(fit.route, 'preferences/needs-support');
    final lines = [
      t.supportNowTitle,
      t.supportNow,
      t.supportTalkTitle,
      t.supportTalk,
      t.supportOpen,
      t.supportTrust,
      t.supportAppTitle,
    ];
    var y = -1.0;
    for (final line in lines) {
      final at = tester.getTopLeft(find.text(line)).dy;
      expect(at, greaterThan(y), reason: line);
      y = at;
    }
  });

  testWidgets('the link opens the helpline list, and says so when it cannot', (tester) async {
    final opened = <String>[];
    var works = true;
    const codec = StandardMessageCodec();
    for (final name in ['launchUrl', 'openUrlInApp']) {
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'dev.flutter.pigeon.url_launcher_android.UrlLauncherApi.$name',
        (m) async {
          opened.add('${(codec.decodeMessage(m) as List).first}');
          return codec.encodeMessage([works]);
        },
      );
    }
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        opened.add('${(call.arguments as Map)['url']}');
        return works;
      },
    );
    await open(tester);
    await tester.tap(find.text(t.supportOpen));
    await _settle(tester);
    expect(opened.toSet(), {kHelplineUrl});
    expect(find.text(t.cantOpenLink), findsNothing);
    works = false;
    await tester.tap(find.text(t.supportOpen));
    await _settle(tester);
    expect(find.text(t.cantOpenLink), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('streaks can be switched off right there, and Home drops the count', (tester) async {
    await open(tester);
    expect(fit.showStreaks, isTrue);
    await tester.ensureVisible(find.text(t.showStreaks));
    await tester.tap(find.text(t.showStreaks));
    await _settle(tester);
    expect(fit.showStreaks, isFalse);
    final semantics = tester.ensureSemantics();
    fit.route = 'home';
    await tester.pumpWidget(const GymManeApp());
    await _settle(tester);
    final count = find.semantics.byLabel(firstUp(t.streakDays(fit.currentStreak)));
    expect(count, findsNothing);
    fit.setShowStreaks(true);
    await _settle(tester);
    expect(count, findsOne);
    fit.persistNow();
    semantics.dispose();
  });

  test('asking for help in Settings search leads here', () {
    final topics = helpTopics();
    expect(topics.where((h) => h.matches('zzqx')), isEmpty);
    for (final q in ['suicide', 'helpline', 'crisis', 'self harm']) {
      final hit = topics.where((h) => h.matches(q)).toList();
      expect(hit.map((h) => h.id), contains('support'), reason: q);
      expect(hit.firstWhere((h) => h.id == 'support').answer, contains(t.supportNow));
    }
  });
}
