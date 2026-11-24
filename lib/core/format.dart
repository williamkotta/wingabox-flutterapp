import 'package:intl/intl.dart';

final _n = NumberFormat.decimalPattern('en_US');

String tzs(num? v, {bool short = false}) {
  final n = v ?? 0;
  if (short && n.abs() >= 1000000) {
    final m = n / 1000000;
    return 'TZS ${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
  }
  return 'TZS ${_n.format(n)}';
}

String date(String? iso, [String pattern = 'd MMM y']) {
  if (iso == null) return '—';
  final d = DateTime.tryParse(iso);
  return d == null ? iso : DateFormat(pattern).format(d.toLocal());
}

int asInt(dynamic v) => v is int ? v : int.tryParse('$v') ?? (v is double ? v.round() : 0);

const stageLabels = {
  'draft': 'Draft',
  'credit_review': 'Credit review',
  'info_requested': 'Info requested',
  'inspection': 'Inspection',
  'valuation': 'Valuation',
  'committee': 'Committee',
  'contract_sent': 'Contract sent',
  'security': 'Title & GPS',
  'active': 'Active limit',
  'closed': 'Closed',
  'rejected': 'Rejected',
};

const stageOrder = ['draft', 'credit_review', 'inspection', 'valuation', 'committee', 'contract_sent', 'security', 'active'];

String humanize(String s) {
  final x = s.replaceAll('_', ' ');
  return x.isEmpty ? x : x[0].toUpperCase() + x.substring(1);
}
