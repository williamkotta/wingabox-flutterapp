import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moga_finance/core/api.dart';
import 'package:moga_finance/core/i18n.dart';
import 'package:moga_finance/core/session.dart';
import 'package:moga_finance/core/theme.dart';
import 'package:moga_finance/core/ui.dart';
import 'package:moga_finance/screens/login.dart';
import 'package:moga_finance/screens/splash.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Session.instance.language = 'en';
  });

  testWidgets('splash shows the WingaBox logo and wordmark', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: Kz.theme(), home: const SplashScreen()));
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.image(const AssetImage(Kz.logo)), findsOneWidget);
    expect(find.text('wingabox', findRichText: true), findsOneWidget);
    expect(find.text('Cash against your car, up to TZS 10M', findRichText: true), findsOneWidget);
    expect(find.text('VEHICLE CASH'), findsOneWidget);
  });

  testWidgets('KzLogo renders the official logo asset', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: KzLogo())),
      ),
    );
    expect(find.image(const AssetImage(Kz.logo)), findsOneWidget);
    expect(find.text('wingabox', findRichText: true), findsOneWidget);
  });

  testWidgets('SentTo shows the code and fills it in only in on-screen test mode', (tester) async {
    final dest = [
      {'channel': 'sms', 'to': '+2557•• ••• 678'},
    ];
    String? used;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SentTo(dest))));
    expect(find.text('123456'), findsNothing);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SentTo(dest, testCode: '123456', onUse: (c) => used = c))));
    expect(find.text('123456'), findsOneWidget);
    await tester.tap(find.text('Use this code'));
    expect(used, '123456');
  });

  group('translations', () {
    test('English is the key; Kiswahili comes from the website dictionary', () {
      expect(t('Request cash'), 'Request cash');
      Session.instance.language = 'sw';
      expect(t('Request cash'), 'Omba pesa');
      expect(t('Sign in'), 'Ingia');
    });

    test('placeholders are filled in both languages', () {
      expect(t('Hello, {name}', {'name': 'Amina'}), 'Hello, Amina');
      Session.instance.language = 'sw';
      expect(t('Hello, {name}', {'name': 'Amina'}), contains('Amina'));
      expect(t('Hello, {name}', {'name': 'Amina'}), isNot(contains('{name}')));
    });

    test('app-only strings and unknown text', () {
      Session.instance.language = 'sw';
      expect(t('Code sent again.'), 'Msimbo umetumwa tena.');
      expect(t('Some brand new text'), 'Some brand new text'); // falls back to English
    });
  });

  group('server address', () {
    test('localhost file URLs from the API point at the app server', () async {
      await Api.setBaseUrl('http://192.168.100.229:8000/api');
      expect(mediaUrl('http://localhost:8000/storage/avatars/1/a.webp'), 'http://192.168.100.229:8000/storage/avatars/1/a.webp');
      expect(mediaUrl('https://cdn.mogafinance.co.tz/a.webp'), 'https://cdn.mogafinance.co.tz/a.webp');
      expect(mediaUrl(null), isNull);
      await Api.setBaseUrl('');
      expect(Api.baseUrl, defaultApiUrl);
    });
  });

  testWidgets('sign-in: language switch translates the screen, send needs 9 digits', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: Kz.theme(), home: const LoginScreen()));
    expect(find.text('Sign in or create account'), findsOneWidget);

    FilledButton send() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Send code'));
    expect(send().onPressed, isNull);
    await tester.enterText(find.byType(TextField), '0712 345 678');
    await tester.pump();
    expect(send().onPressed, isNotNull);

    await tester.tap(find.text('Kiswahili'));
    await tester.pumpAndSettle();
    expect(Session.instance.language, 'sw');
    expect(find.text(t('Sign in or create account')), findsOneWidget);
    expect(find.text('Sign in or create account'), findsNothing);
  });

  testWidgets('sign-in: in on-screen test mode the code from the server is shown and fills the box', (tester) async {
    Map<String, dynamic>? sent;
    final server = MockClient((req) async {
      sent = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'message': 'We sent a 6-digit code to +255745306118.',
          'phone': '+255745306118',
          'sent_to': [
            {'channel': 'sms', 'to': '+2557•• ••• 118'},
          ],
          'is_new': false,
          'test_code': '148082',
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(theme: Kz.theme(), home: const LoginScreen()));
      await tester.enterText(find.byType(TextField), '0745 306 118');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Send code'));
      await tester.pumpAndSettle();
    }, () => server);

    expect(sent?['phone'], isNotNull);
    expect(find.text('148082'), findsOneWidget); // the code is displayed on the phone
    await tester.tap(find.text('Use this code'));
    await tester.pump();
    final box = tester.widget<TextField>(find.descendant(of: find.byType(CodeField), matching: find.byType(TextField)));
    expect(box.controller!.text, '148082');
  });
}
