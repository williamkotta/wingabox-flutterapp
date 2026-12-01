import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'i18n.dart';
import 'theme.dart';

final _n = NumberFormat.decimalPattern('en_US');

/// 4200000 → "TZS 4,200,000"; short → "TZS 4.2M" (same as the web TzsPipe).
String tzs(num? v, {bool short = false}) {
  final n = v ?? 0;
  if (short && n.abs() >= 1000000) {
    final m = n / 1000000;
    return 'TZS ${n % 1000000 == 0 ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
  }
  return 'TZS ${_n.format(n)}';
}

/// Dates with month names in the chosen language.
String date(Object? value, [String pattern = 'd MMM y']) {
  if (value == null || value == '') return '—';
  final d = value is DateTime ? value : DateTime.tryParse('$value');
  return d == null ? '$value' : DateFormat(pattern, isSw ? 'sw' : 'en_US').format(d.toLocal());
}

int asInt(dynamic v) => v is int ? v : (v is double ? v.round() : int.tryParse('$v') ?? double.tryParse('$v')?.round() ?? 0);

const stageOrder = ['draft', 'credit_review', 'inspection', 'valuation', 'committee', 'contract_sent', 'security', 'active'];

const _stageLabel = {
  'draft': 'Apply & upload',
  'credit_review': 'Document verification',
  'info_requested': 'Re-upload requested',
  'inspection': 'Inspection',
  'valuation': 'Valuation',
  'committee': 'Management approval',
  'contract_sent': 'Agree & sign',
  'security': 'Securing the car',
  'active': 'Paid · repaying',
  'closed': 'Closed',
  'rejected': 'Declined',
};

String stageLabel(String stage) => t(_stageLabel[stage] ?? humanizeRaw(stage));

/// Chip colours per stage (background, text), as on the website.
(Color, Color) stageTone(String stage) => switch (stage) {
  'active' => (const Color(0xFFD1FAE5), const Color(0xFF065F46)),
  'rejected' => (const Color(0xFFFEE2E2), const Color(0xFF991B1B)),
  'closed' => (const Color(0xFFE2E8F0), const Color(0xFF334155)),
  'info_requested' => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
  'contract_sent' || 'security' => (Kz.sun200, Kz.blueDeep),
  _ => (Kz.tint, Kz.blue700),
};

const payoutChannels = {
  'mpesa': 'M-Pesa',
  'airtel_money': 'Airtel Money',
  'mixx_by_yas': 'Mixx by Yas',
  'halopesa': 'HaloPesa',
  'bank': 'Bank account',
  'employer_deduction': 'Employer deduction',
};

String humanizeRaw(String s) {
  final x = s.replaceAll(RegExp(r'[_-]+'), ' ');
  return x.isEmpty ? x : x[0].toUpperCase() + x.substring(1);
}

/// "info_requested" → "Info requested", then translated.
String humanize(String s) => t(humanizeRaw(s));
