import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/time_format.dart';

void main() {
  test('formats durations as m:ss', () {
    expect(formatDuration(Duration.zero), '0:00');
    expect(formatDuration(const Duration(seconds: 5)), '0:05');
    expect(formatDuration(const Duration(seconds: 65)), '1:05');
    expect(formatDuration(const Duration(minutes: 12, seconds: 34)), '12:34');
  });

  test('clamps negative to zero', () {
    expect(formatDuration(const Duration(seconds: -3)), '0:00');
  });
}
