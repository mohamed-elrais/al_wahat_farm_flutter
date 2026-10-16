import 'dart:convert';

import 'package:al_wahat_farm_flutter/features/notifications/data/push_service.dart';
import 'package:al_wahat_farm_flutter/features/notifications/presentation/push_controller.dart';
import 'package:flutter_test/flutter_test.dart';

const _subscription = <String, Object?>{
  'endpoint': 'https://web.push.apple.com/device-1',
  'keys': <String, Object?>{'p256dh': 'BPub', 'auth': 'secret'},
};

class _FakePlatform implements PushPlatform {
  _FakePlatform({
    this.permissionValue = 'default',
    this.isIos = false,
    this.isStandalone = true,
    this.answer = 'granted',
    this.existing,
  });

  String permissionValue;
  @override
  final bool isIos;
  @override
  final bool isStandalone;
  final String answer;
  Map<String, Object?>? existing;
  int subscribeCalls = 0;
  final List<int> badges = <int>[];

  @override
  String permission() => permissionValue;

  @override
  Future<String?> subscribe(String publicKey) async {
    subscribeCalls++;
    permissionValue = answer;
    return jsonEncode(<String, Object?>{
      'permission': answer,
      if (answer == 'granted') 'subscription': _subscription,
    });
  }

  @override
  Future<String?> current() async =>
      existing == null ? null : jsonEncode(existing);

  @override
  void setBadge(int count) => badges.add(count);
}

class _FakeRepository implements PushRepository {
  final List<(String, String)> saved = <(String, String)>[];
  bool failKey = false;

  @override
  Future<String?> publicKey() async => failKey ? null : 'BKey';

  @override
  Future<void> save(
    PushSubscriptionKeys subscription, {
    required String language,
    String? userAgent,
  }) async =>
      saved.add((subscription.endpoint, language));
}

void main() {
  test('an iPhone Safari tab is told to use the home-screen app', () async {
    final controller = PushController(
      platform: _FakePlatform(
        permissionValue: 'unsupported',
        isIos: true,
        isStandalone: false,
      ),
      repository: _FakeRepository(),
    );
    await controller.start('ar');
    expect(controller.state, PushState.needsInstall);
  });

  test('blocked in settings stays blocked', () async {
    final controller = PushController(
      platform: _FakePlatform(permissionValue: 'denied'),
      repository: _FakeRepository(),
    );
    await controller.start('en');
    expect(controller.state, PushState.denied);
  });

  test('already on: the subscription is saved again with the language',
      () async {
    final repo = _FakeRepository();
    final controller = PushController(
      platform:
          _FakePlatform(permissionValue: 'granted', existing: _subscription),
      repository: repo,
    );
    await controller.start('ar');
    await Future<void>.delayed(Duration.zero);
    expect(controller.state, PushState.on);
    expect(repo.saved, <(String, String)>[
      ('https://web.push.apple.com/device-1', 'ar'),
    ]);

    controller.setLanguage('en');
    await Future<void>.delayed(Duration.zero);
    expect(repo.saved.last.$2, 'en');
  });

  test('the tap asks right away, then saves the subscription', () async {
    final platform = _FakePlatform();
    final repo = _FakeRepository();
    final controller = PushController(platform: platform, repository: repo);
    await controller.start('ar');
    expect(controller.state, PushState.off);

    final done = controller.turnOn();
    // Asked inside the tap, before anything is awaited (iPhone's rule).
    expect(platform.subscribeCalls, 1);
    expect(controller.state, PushState.working);
    await done;

    expect(controller.state, PushState.on);
    expect(repo.saved.single.$1, 'https://web.push.apple.com/device-1');
  });

  test('saying no to the question shows how to turn it on later', () async {
    final controller = PushController(
      platform: _FakePlatform(answer: 'denied'),
      repository: _FakeRepository(),
    );
    await controller.start('ar');
    await controller.turnOn();
    expect(controller.state, PushState.denied);
  });

  test('without the key the tap fails softly and can be retried', () async {
    final repo = _FakeRepository()..failKey = true;
    final platform = _FakePlatform();
    final controller = PushController(platform: platform, repository: repo);
    await controller.start('ar');
    await controller.turnOn();
    expect(platform.subscribeCalls, 0);
    expect(controller.state, PushState.failed);

    repo.failKey = false;
    await controller.turnOn(); // fetches the key
    expect(controller.state, PushState.off);
    await controller.turnOn(); // asks
    expect(controller.state, PushState.on);
  });

  test('the badge follows the unread count', () {
    final platform = _FakePlatform();
    PushController(platform: platform, repository: _FakeRepository())
      ..setBadge(3)
      ..setBadge(0);
    expect(platform.badges, <int>[3, 0]);
  });
}
