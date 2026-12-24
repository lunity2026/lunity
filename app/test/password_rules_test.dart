import 'package:flutter_test/flutter_test.dart';
import 'package:lunity/core/utils/password_rules.dart';

void main() {
  test('strong passwords pass', () {
    for (final p in ['Campus@2026', 'Abcdefg1!', 'X1#xxxxx', 'Leading-U9']) {
      expect(validatePassword(p), isNull, reason: p);
      expect(isStrongPassword(p), isTrue, reason: p);
    }
  });

  test('each missing rule is reported', () {
    expect(validatePassword('Ab1!'), contains('8+ characters'));
    expect(validatePassword('campus@2026'), contains('a capital letter'));
    expect(validatePassword('Campus@abcd'), contains('a number'));
    expect(validatePassword('Campus2026'), contains('a symbol'));
    expect(validatePassword(''), 'Password needs 8+ characters, a capital letter, a number, a symbol');
  });

  test('a space does not count as a symbol', () {
    expect(validatePassword('Campus 2026'), contains('a symbol'));
  });
}
