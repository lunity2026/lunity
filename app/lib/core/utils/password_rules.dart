/// Password rules for new accounts:
/// at least 8 characters, with at least one capital letter, one number and one symbol.
library;

class PasswordRule {
  const PasswordRule(this.label, this.test);
  final String label;
  final bool Function(String) test;
}

final _upper = RegExp(r'[A-Z]');
final _digit = RegExp(r'[0-9]');
// Symbol = anything that is not a letter, digit or space (e.g. ! @ # $ % & * ? _ -).
final _symbol = RegExp(r'[^A-Za-z0-9\s]');

final passwordRules = <PasswordRule>[
  PasswordRule('At least 8 characters', (s) => s.length >= 8),
  PasswordRule('A capital letter (A–Z)', (s) => _upper.hasMatch(s)),
  PasswordRule('A number (0–9)', (s) => _digit.hasMatch(s)),
  PasswordRule('A symbol (e.g. ! @ # \$ %)', (s) => _symbol.hasMatch(s)),
];

bool isStrongPassword(String s) => passwordRules.every((r) => r.test(s));

/// Form validator: null when every rule passes, otherwise what is still missing.
String? validatePassword(String? input) {
  final s = input ?? '';
  final missing = <String>[
    if (s.length < 8) '8+ characters',
    if (!_upper.hasMatch(s)) 'a capital letter',
    if (!_digit.hasMatch(s)) 'a number',
    if (!_symbol.hasMatch(s)) 'a symbol',
  ];
  if (missing.isEmpty) return null;
  return 'Password needs ${missing.join(', ')}';
}
