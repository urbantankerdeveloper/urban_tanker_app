import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/core/formatting/date_time_format.dart';

void main() {
  test('date-only values stay date-only', () {
    expect(formatCompactDateTimeValue('2026-12-01'), '1 Dec 2026');
  });

  test(
    'timestamps use a compact date and 12-hour time, including midnight',
    () {
      expect(
        formatCompactDateTime(DateTime(2026, 12, 1, 0, 5)),
        '1 Dec 2026 · 12:05 AM',
      );
      expect(
        formatCompactDateTime(DateTime(2026, 12, 1, 13, 6)),
        '1 Dec 2026 · 1:06 PM',
      );
    },
  );
}
