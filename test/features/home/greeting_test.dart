import 'package:flutter_test/flutter_test.dart';
import 'package:keykey/features/home/application/greeting.dart';

void main() {
  test('saat sınırları', () {
    Greeting at(int hour, int minute) =>
        greetingAt(DateTime(2026, 12, 5, hour, minute));
    expect(at(4, 59), Greeting.night);
    expect(at(5, 0), Greeting.morning);
    expect(at(11, 59), Greeting.morning);
    expect(at(12, 0), Greeting.day);
    expect(at(17, 59), Greeting.day);
    expect(at(18, 0), Greeting.evening);
    expect(at(22, 59), Greeting.evening);
    expect(at(23, 0), Greeting.night);
    expect(at(0, 0), Greeting.night);
  });
}
