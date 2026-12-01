import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:moga_finance/core/i18n.dart';
import 'package:moga_finance/core/session.dart';
import 'package:moga_finance/core/theme.dart';
import 'package:moga_finance/screens/apply.dart';
import 'package:moga_finance/screens/securing.dart';
import 'package:moga_finance/screens/contract.dart';
import 'package:moga_finance/screens/home.dart';
import 'package:moga_finance/screens/splash.dart';
import 'package:moga_finance/screens/welcome.dart';

/// Renders every customer screen on a small phone, in English and Kiswahili, with sample data
/// for each application stage. Catches layout errors (overflow, unbounded sizes) and crashes.
void main() {
  setUpAll(() => initializeDateFormatting());

  final product = {
    'max_loan': 10000000,
    'monthly_rate': 6.5,
    'term_months': 6,
    'fees': 330000,
    'income_documents': {
      'employee': {'tin_certificate': 'TIN certificate', 'employment_letter': 'Employment letter or payslip'},
    },
    'vehicle_shots': {'front_plate': 'Front + plate', 'rear_plate': 'Rear + plate', 'engine_number_plate': 'Engine number plate', 'chassis_plate': 'Chassis / VIN plate'},
  };

  Map<String, dynamic> app(String stage) => {
    'id': 7,
    'reference': 'MG-58321',
    'step': 4,
    'expected_cash_by': '2026-12-01T18:00:00Z',
    'payout_channel': 'mpesa',
    'payout_account': '0712345678',
    'payout_name': 'AMINA JUMA MRISHO',
    'locks': {'title': true, 'insurance': false, 'gps': false},
    'offer': {'principal': 4200000, 'fees': 330000, 'net_amount': 3870000, 'interest': 1638000, 'total_repayable': 5838000, 'instalment_amount': 973000, 'term_months': 6},
    'loans': [
      {
        'id': 1,
        'status': 'disbursed',
        'principal': 4200000,
        'net_amount': 3870000,
        'instalments': [
          {'number': 1, 'amount': 973000, 'paid_amount': 0, 'status': 'pending', 'due_date': '2026-12-19'},
        ],
      },
    ],
    'stage': stage,
    'account_type': 'employee',
    'requested_amount': 4200000,
    'approved_limit': 4200000,
    'pre_approved_limit': 6000000,
    'info_request': 'Please upload a clearer employer letter.',
    'rejection_reason': 'Vehicle older than 15 years',
    'checklist': {
      'statement_method': 'bank_email',
      'statements_inbox': 'statements@mogafinance.co.tz',
      'statement_received': false,
      'missing': ['selfie', 'front'],
    },
    'security': {'title_added_at': '2026-11-20T10:00:00Z', 'gps_live_at': null},
    'contract': {'limit_amount': 4200000, 'fees': 330000, 'net_amount': 3870000, 'monthly_rate': '6.50', 'term_months': 6, 'signed_at': stage == 'security' ? '2026-12-01T13:42:00Z' : null},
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
        for (final label in ['Amount', 'NIDA & face', 'TIN & income', 'Vehicle e-card', '12 photos', 'Payout', 'Submit']) {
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

      testWidgets('securing the car', (tester) async {
        Session.instance.application = app('security');
        await pump(tester, const SecuringScreen());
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
