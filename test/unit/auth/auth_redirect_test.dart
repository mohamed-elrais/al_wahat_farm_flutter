import 'package:al_wahat_farm_flutter/app/router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? redirect(
    String location, {
    bool signedIn = false,
    bool configured = true,
  }) {
    final uri = Uri.parse(location);
    return authRedirect(
      configured: configured,
      signedIn: signedIn,
      matchedLocation: uri.path,
      uri: uri,
    );
  }

  const token = 'd195fa5b-f0e0-4482-9b9e-510c1b207957';

  test('a signed-out tree label link goes to login and keeps the link', () {
    final target = redirect('/t/$token')!;
    expect(Uri.parse(target).path, '/login');
    expect(Uri.parse(target).queryParameters['from'], '/t/$token');
  });

  test('signing in lands on the kept link, query included', () {
    expect(
      redirect('/login?from=%2Ft%2F$token', signedIn: true),
      '/t/$token',
    );
    final login = redirect('/tasks?focus=overdue')!;
    expect(
      redirect(login, signedIn: true),
      '/tasks?focus=overdue',
    );
  });

  test('signing in without a kept link, or with an outside one, goes Home',
      () {
    expect(redirect('/login', signedIn: true), '/home');
    expect(
      redirect('/login?from=https://example.com/x', signedIn: true),
      '/home',
    );
    expect(redirect('/login?from=//example.com/x', signedIn: true), '/home');
    expect(redirect('/login?from=/login', signedIn: true), '/home');
  });

  test('Home and splash are not kept as a return path', () {
    expect(redirect('/'), '/login');
    expect(redirect('/splash'), '/login');
    expect(redirect('/splash', signedIn: true), '/home');
  });

  test('signed-in pages and the signed-out login screen stay put', () {
    expect(redirect('/t/$token', signedIn: true), isNull);
    expect(redirect('/login'), isNull);
    expect(redirect('/login?from=%2Fhome'), isNull);
  });

  test('an unconfigured app only shows the login screen', () {
    expect(redirect('/home', configured: false), '/login');
    expect(redirect('/login', configured: false), isNull);
  });
}
