/// Student ID rules for sign-up (Leading University).
///
/// A Student ID is exactly 16 digits and must fall inside one of the approved
/// ranges. IDs are compared as Strings, never as numbers, so leading zeros are kept.
///
/// Every approved range has the same shape:
///   018 + <intake, e.g. 221> + <program code, 6 digits> + <serial 1001 to 1500>
///   e.g. 0182210012101001 ... 0182210012101500
library;

/// Intakes that appear in every group.
const studentIntakes = ['221', '222', '231', '232', '241', '242', '251', '252', '253', '261', '262', '263', '271'];

/// Program codes, one per group.
/// Group D was listed as 17-digit IDs (code 1000216); as agreed, both 16-digit
/// readings of it are accepted: 000216 and 100216.
const studentProgramGroups = <String, List<String>>{
  'A': ['001210'],
  'B': ['000408'],
  'C': ['001213'],
  'D': ['000216', '100216'],
  'E': ['001208'],
};

const _serialFirst = '1001';
const _serialLast = '1500';

/// One approved range, as 16-digit strings (inclusive).
class StudentIdRange {
  const StudentIdRange(this.group, this.first, this.last);
  final String group;
  final String first, last;

  bool contains(String id) => id.compareTo(first) >= 0 && id.compareTo(last) <= 0;

  @override
  String toString() => 'Group $group: $first – $last';
}

/// Every approved range (5 groups × 13 intakes; Group D has two program codes).
final List<StudentIdRange> approvedStudentIdRanges = [
  for (final g in studentProgramGroups.entries)
    for (final code in g.value)
      for (final intake in studentIntakes)
        StudentIdRange(g.key, '018$intake$code$_serialFirst', '018$intake$code$_serialLast'),
];

enum StudentIdStatus { empty, wrongLength, notDigits, outOfRange, valid }

final _digitsOnly = RegExp(r'^[0-9]+$');

/// Checks a Student ID: digits only, exactly 16 digits, inside an approved range.
StudentIdStatus checkStudentId(String? input) {
  final id = (input ?? '').trim();
  if (id.isEmpty) return StudentIdStatus.empty;
  if (!_digitsOnly.hasMatch(id)) return StudentIdStatus.notDigits;
  if (id.length != 16) return StudentIdStatus.wrongLength;
  for (final r in approvedStudentIdRanges) {
    if (r.contains(id)) return StudentIdStatus.valid;
  }
  return StudentIdStatus.outOfRange;
}

const studentIdValidMessage = 'Valid Student ID. You can continue registration.';
const studentIdLengthMessage = 'Student ID must contain exactly 16 digits.';
const studentIdRangeMessage = 'Invalid Student ID. Please enter an approved university Student ID.';

/// Form validator: null when valid, otherwise the message to show.
String? validateStudentId(String? input) {
  switch (checkStudentId(input)) {
    case StudentIdStatus.valid:
      return null;
    case StudentIdStatus.outOfRange:
      return studentIdRangeMessage;
    case StudentIdStatus.empty:
    case StudentIdStatus.notDigits:
    case StudentIdStatus.wrongLength:
      return studentIdLengthMessage;
  }
}
