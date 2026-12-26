import 'package:budget/struct/throttler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const Duration duration = Duration(milliseconds: 200);

  test('allows the first call and blocks calls within the duration', () async {
    final throttler = Throttler(duration: duration);
    expect(throttler.canProceed(), isTrue);
    expect(throttler.canProceed(), isFalse);
    await Future.delayed(const Duration(milliseconds: 20));
    expect(throttler.canProceed(), isFalse);
  });

  test('allows a call after the duration, then throttles again', () async {
    final throttler = Throttler(duration: duration);
    expect(throttler.canProceed(), isTrue);
    await Future.delayed(const Duration(milliseconds: 300));
    expect(throttler.canProceed(), isTrue);
    expect(throttler.canProceed(), isFalse);
  });
}
