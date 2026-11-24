import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kuza_vehicle/core/theme.dart';
import 'package:kuza_vehicle/core/ui.dart';
import 'package:kuza_vehicle/screens/splash.dart';

void main() {
  testWidgets('splash shows the KUZA logo and wordmark', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: Kz.theme(), home: const SplashScreen()));
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.image(const AssetImage(Kz.logo)), findsOneWidget);
    expect(find.text('KUZA VEHICLE', findRichText: true), findsOneWidget);
    expect(find.text('CASH BACKED BY YOUR VEHICLE'), findsOneWidget);
  });

  testWidgets('KzLogo renders the official logo asset', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: KzLogo()))));

    expect(find.image(const AssetImage(Kz.logo)), findsOneWidget);
  });
}
