import 'package:al_wahat_farm_flutter/app/theme/app_theme.dart';
import 'package:al_wahat_farm_flutter/features/notifications/data/push_service.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/push_controller.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/push_setup_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Platform implements PushPlatform {
  _Platform(this.value, {this.isIos = false, this.isStandalone = true});

  String value;
  @override
  final bool isIos;
  @override
  final bool isStandalone;
  int asked = 0;

  @override
  String permission() => value;

  @override
  Future<String?> subscribe(String publicKey) async {
    asked++;
    value = 'granted';
    return '{"permission":"granted","subscription":{"endpoint":"https://push.example/1","keys":{"p256dh":"k","auth":"a"}}}';
  }

  @override
  Future<String?> current() async => null;

  @override
  void setBadge(int count) {}
}

class _Repository implements PushRepository {
  int saved = 0;

  @override
  Future<String?> publicKey() async => 'BKey';

  @override
  Future<void> save(
    PushSubscriptionKeys subscription, {
    required String language,
    String? userAgent,
  }) async =>
      saved++;
}

Widget _app(PushController controller, {bool help = false}) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: PushSetupCard(controller: controller, showHelp: help),
      ),
    );

void main() {
  testWidgets('the button turns notifications on and the card goes away',
      (tester) async {
    final platform = _Platform('default');
    final repo = _Repository();
    final controller = PushController(platform: platform, repository: repo);
    await controller.start('en');

    await tester.pumpWidget(_app(controller));
    expect(find.text('Get notified on this phone'), findsOneWidget);
    await tester.tap(find.byKey(const Key('push-turn-on')));
    await tester.pumpAndSettle();

    expect(platform.asked, 1);
    expect(repo.saved, 1);
    expect(find.byKey(const Key('push-setup-card')), findsNothing);
  });

  testWidgets('an iPhone Safari tab gets the home-screen hint only on request',
      (tester) async {
    final controller = PushController(
      platform: _Platform('unsupported', isIos: true, isStandalone: false),
      repository: _Repository(),
    );
    await controller.start('en');

    await tester.pumpWidget(_app(controller));
    expect(find.byKey(const Key('push-help-card')), findsNothing);
    await tester.pumpWidget(_app(controller, help: true));
    expect(find.textContaining('Add to Home Screen'), findsOneWidget);
  });
}
