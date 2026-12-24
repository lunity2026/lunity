import 'package:flutter_test/flutter_test.dart';
import 'package:lunity/core/utils/student_id.dart';

void main() {
  // First and last ID of each group (first and last intake), from the approved list.
  const groups = {
    'A': ['0182210012101001', '0182710012101500'],
    'B': ['0182210004081001', '0182710004081500'],
    'C': ['0182210012131001', '0182710012131500'],
    'D (000216)': ['0182210002161001', '0182710002161500'],
    'D (100216)': ['0182211002161001', '0182711002161500'],
    'E': ['0182210012081001', '0182710012081500'],
  };

  for (final g in groups.entries) {
    final first = g.value.first, last = g.value.last;
    test('Group ${g.key}: first and last IDs are valid', () {
      expect(checkStudentId(first), StudentIdStatus.valid);
      expect(checkStudentId(last), StudentIdStatus.valid);
      expect(validateStudentId(first), isNull);
    });
    test('Group ${g.key}: IDs just outside the range are rejected', () {
      final below = '${first.substring(0, 12)}1000';
      final above = '${last.substring(0, 12)}1501';
      expect(checkStudentId(below), StudentIdStatus.outOfRange);
      expect(checkStudentId(above), StudentIdStatus.outOfRange);
      expect(validateStudentId(above), studentIdRangeMessage);
    });
    test('Group ${g.key}: missing or extra digits are rejected', () {
      expect(checkStudentId(first.substring(0, 15)), StudentIdStatus.wrongLength);
      expect(checkStudentId('${first}0'), StudentIdStatus.wrongLength);
      expect(validateStudentId(first.substring(0, 15)), studentIdLengthMessage);
    });
  }

  test('every intake of every group is covered', () {
    expect(approvedStudentIdRanges.length, 13 * 6); // A, B, C, E + two Group D codes
    for (final r in approvedStudentIdRanges) {
      expect(checkStudentId(r.first), StudentIdStatus.valid, reason: r.toString());
      expect(checkStudentId(r.last), StudentIdStatus.valid, reason: r.toString());
    }
  });

  test('unknown program, unknown intake, letters and the old 17-digit Group D form are rejected', () {
    expect(checkStudentId('0182210099991001'), StudentIdStatus.outOfRange); // unknown program
    expect(checkStudentId('0182330012101001'), StudentIdStatus.outOfRange); // intake 233 not listed
    expect(checkStudentId('01822100121010a1'), StudentIdStatus.notDigits);
    expect(checkStudentId('01822110002161001'), StudentIdStatus.wrongLength); // 17 digits as listed
    expect(checkStudentId(''), StudentIdStatus.empty);
    expect(validateStudentId(''), studentIdLengthMessage);
  });

  test('leading zeros are kept (IDs are compared as text)', () {
    expect(checkStudentId('182210012101001'), StudentIdStatus.wrongLength);
  });
}
