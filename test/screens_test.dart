import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kuza_vehicle/core/i18n.dart';
import 'package:kuza_vehicle/core/session.dart';
import 'package:kuza_vehicle/core/theme.dart';
import 'package:kuza_vehicle/screens/apply.dart';
import 'package:kuza_vehicle/screens/cash.dart';
import 'package:kuza_vehicle/screens/contract.dart';
import 'package:kuza_vehicle/screens/home.dart';
import 'package:kuza_vehicle/screens/splash.dart';
import 'package:kuza_vehicle/screens/welcome.dart';

/// Renders every customer screen on a small phone, in English and Kiswahili, with sample data
/// for each application stage. Catches layout errors (overflow, unbounded sizes) and crashes.
void main() {
  setUpAll(() => initializeDateFormatting());

  final product = {
    'max_loan': 10000000,
    'monthly_rate': '10.00',
    'term_months': 3,
    'income_documents': {
      'employee': {'employment_contract': 'Employment contract', 'employer_letter': 'Employer consent letter'},
    },
    'vehicle_shots': {'front': 'Front', 'rear': 'Rear', 'engine_plate': 'Engine number plate', 'engine_video': 'Engine running video'},
  };

  Map<String, dynamic> app(String stage) => {
    'id': 7,
    'reference': 'KZA-2026-0007',
    'stage': stage,
    'account_type': 'employee',
    'requested_amount': 4000000,
    'approved_limit': 6000000,
    'available_limit': 5000000,
    'pre_approved_limit': 6000000,
    'info_request': 'Please upload a clearer employer letter.',
    'rejection_reason': 'Vehicle older than 15 years',
    'checklist': {
      'statement_method': 'bank_email',
      'statements_inbox': 'statements@kuza.co.tz',
      'statement_received': false,
      'missing': ['selfie', 'front'],
    },
    'security': {'title_added_at': '2026-11-20T10:00:00Z', 'gps_live_at': null},
    'contract': {'limit_amount': 6000000, 'monthly_rate': '10.00', 'term_months': 3, 'signed_at': null},
    'vehicle': {
      'plate_number': 'T 123 ABC',
      'make': 'Toyota',
      'model': 'IST',
      'chassis_number': 'NCP60-123',
      'pre_check': {
        'passed': false,
        'failures': ['Vehicle older than 15 years'],
        'estimated_value': 12000000,
        'condition_score': 72,
        'age': 17,
        'limit': 0,
      },
    },
    'documents': [
      {'id': 1, 'type': 'employment_contract', 'url': 'http://localhost:8000/storage/x.jpg'},
    ],
    'events': [
      {'event': 'submitted', 'message': 'Application submitted', 'created_at': '2026-11-20T09:00:00Z'},
      {'event': 'credit_review', 'message': null, 'created_at': '2026-11-21T09:00:00Z'},
    ],
  };

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: Kz.theme(), home: screen));
    await tester.pump(const Duration(milliseconds: 400));
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final s = Session.instance;
    s.product = product;
    s.token = 'test';
    s.user = {
      'id': 1,
      'name': 'AMINA JUMA MRISHO',
      'phone': '+255712345678',
      'language': 'en',
      'profile': {'nida_name': 'AMINA JUMA MRISHO', 'nida_number': '19900101123450000123', 'selfie_path': null},
    };
  });

  for (final lang in ['en', 'sw']) {
    group('[$lang]', () {
      setUp(() => Session.instance.language = lang);

      testWidgets('splash', (tester) async {
        await pump(tester, const SplashScreen());
        await tester.pump(const Duration(milliseconds: 1500)); // intro finished
        expect(tester.takeException(), isNull);
      });

      testWidgets('welcome', (tester) async {
        await pump(tester, const WelcomeScreen());
        expect(tester.takeException(), isNull);
      });

      testWidgets('home with no application', (tester) async {
        Session.instance.application = null;
        await pump(tester, const HomeScreen());
        expect(tester.takeException(), isNull);
      });

      for (final stage in ['draft', 'info_requested', 'credit_review', 'contract_sent', 'security', 'active', 'rejected', 'closed']) {
        testWidgets('home at $stage', (tester) async {
          Session.instance.application = app(stage);
          await pump(tester, const HomeScreen());
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('home tabs: loans and profile', (tester) async {
        Session.instance.application = app('active');
        await pump(tester, const HomeScreen());
        for (final icon in [Icons.receipt_long_outlined, Icons.person_outline_rounded]) {
          await tester.tap(find.byIcon(icon));
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull);
        }
      });

      testWidgets('application wizard, every step', (tester) async {
        Session.instance.application = app('draft');
        await pump(tester, const ApplyScreen());
        for (final label in ['Account type', 'NIDA & selfie', 'Income', 'Vehicle card', 'Photos & video', 'Submit']) {
          final chip = find.textContaining(t(label)).first;
          await tester.ensureVisible(chip);
          await tester.tap(chip);
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull, reason: label);
          // the step content itself, scrolled to the end
          await tester.drag(find.byType(ListView).last, const Offset(0, -2500));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$label (scrolled)');
          await tester.drag(find.byType(ListView).last, const Offset(0, 2500));
          await tester.pump();
        }
      });

      testWidgets('cash request', (tester) async {
        Session.instance.application = app('active');
        await pump(tester, const CashScreen());
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -900));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });

      testWidgets('contract', (tester) async {
        Session.instance.application = app('contract_sent');
        await pump(tester, const ContractScreen());
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -1500));
        await tester.pump();
        expect(tester.takeException(), isNull);
      });
    });
  }
}
