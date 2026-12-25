import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/app_lock/app_lock.dart';

import '../../support/fake_authenticator.dart';

const _messages = PromptMessages(
  reason: 'r',
  title: 't',
  hint: 'h',
  cancel: 'c',
);

ProviderContainer _container(FakeAuthenticator auth) {
  final container = ProviderContainer(
    overrides: [authenticatorProvider.overrideWithValue(auth)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('starts locked', () {
    final container = _container(FakeAuthenticator());
    expect(container.read(appLockControllerProvider), AppLockStatus.locked);
  });

  test('unlocks on successful authentication', () async {
    final container = _container(FakeAuthenticator(unlocks: true));
    await container.read(appLockControllerProvider.notifier).authenticate(_messages);
    expect(container.read(appLockControllerProvider), AppLockStatus.unlocked);
  });

  test('stays locked when authentication fails', () async {
    final container = _container(FakeAuthenticator(unlocks: false));
    await container.read(appLockControllerProvider.notifier).authenticate(_messages);
    expect(container.read(appLockControllerProvider), AppLockStatus.locked);
  });

  test('becomes unsupported when the device has no screen lock', () async {
    final container = _container(FakeAuthenticator(supported: false));
    await container.read(appLockControllerProvider.notifier).authenticate(_messages);
    expect(container.read(appLockControllerProvider), AppLockStatus.unsupported);
  });

  test('re-locks when the app is backgrounded after being unlocked', () async {
    final container = _container(FakeAuthenticator(unlocks: true));
    final notifier = container.read(appLockControllerProvider.notifier);

    await notifier.authenticate(_messages);
    expect(container.read(appLockControllerProvider), AppLockStatus.unlocked);

    notifier.markBackgrounded();
    expect(container.read(appLockControllerProvider), AppLockStatus.locked);
  });
}
