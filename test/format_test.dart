import 'package:flutter_test/flutter_test.dart';
import 'package:kuza_vehicle/core/format.dart';

void main() {
  test('formats TZS like the web app', () {
    expect(tzs(4200000), 'TZS 4,200,000');
    expect(tzs(6000000, short: true), 'TZS 6M');
    expect(tzs(5460000, short: true), 'TZS 5.5M');
  });

  test('stage order matches the backend flow', () {
    expect(stageOrder.first, 'draft');
    expect(stageOrder.last, 'active');
    expect(humanize('credit_review'), 'Credit review');
  });
}
