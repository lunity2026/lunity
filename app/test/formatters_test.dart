import 'package:flutter_test/flutter_test.dart';
import 'package:lunity/core/utils/formatters.dart';

void main() {
  test('initials', () {
    expect(initials('Arif Khan'), 'AK');
    expect(initials('  maya  '), 'M');
    expect(initials(''), '?');
  });

  test('timeAgo', () {
    expect(timeAgo(DateTime.now()), 'just now');
    expect(timeAgo(DateTime.now().subtract(const Duration(minutes: 25))), '25 min ago');
    expect(timeAgo(DateTime.now().subtract(const Duration(hours: 1))), '1 hour ago');
  });

  test('roleLabel', () => expect(roleLabel('student'), 'Student'));
}
