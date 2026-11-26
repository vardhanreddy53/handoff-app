import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/utils/validators.dart';

void main() {
  group('isNortheasternEmail', () {
    test('accepts @northeastern.edu, ignoring case and spaces', () {
      expect(Validators.isNortheasternEmail('arjun.r@northeastern.edu'), isTrue);
      expect(Validators.isNortheasternEmail('  Arjun.R@Northeastern.EDU '), isTrue);
    });

    test('rejects other domains and look-alikes', () {
      for (final email in [
        'arjun@gmail.com',
        'arjun@neu.edu',
        'arjun@husky.northeastern.edu',
        'arjun@northeastern.edu.com',
        'arjun@northeastern.edu@gmail.com',
        '@northeastern.edu',
        'arjun r@northeastern.edu',
        'northeastern.edu',
        '',
      ]) {
        expect(Validators.isNortheasternEmail(email), isFalse, reason: email);
      }
    });
  });

  group('username', () {
    test('accepts typical Northeastern usernames', () {
      for (final username in ['arjun.r', 'pathuri.s', 'Antham.S', 'j_doe-2', ' arjun.r ']) {
        expect(Validators.northeasternUsername(username), isNull, reason: username);
      }
    });

    test('asks for a username when empty', () {
      expect(Validators.northeasternUsername(''), 'Enter your Northeastern username.');
    });

    test('rejects an @ with a hint to type only the username', () {
      expect(Validators.northeasternUsername('arjun@gmail.com'), 'Type only the part before @northeastern.edu.');
    });

    test('rejects spaces, other symbols, and misplaced dots', () {
      for (final username in ['arjun r', 'arjun#1', '.arjun', 'arjun.', 'ar..jun']) {
        expect(Validators.northeasternUsername(username), isNotNull, reason: username);
      }
    });

    test('builds the email from the username, lower-cased', () {
      expect(Validators.emailFromUsername(' Arjun.R '), 'arjun.r@northeastern.edu');
      expect(Validators.isNortheasternEmail(Validators.emailFromUsername('arjun.r')), isTrue);
    });

    test('strips the domain from a full Northeastern email', () {
      expect(Validators.usernameFromEmail('arjun.r@northeastern.edu'), 'arjun.r');
      expect(Validators.usernameFromEmail('Arjun.R@Northeastern.EDU'), 'Arjun.R');
      expect(Validators.usernameFromEmail('arjun@gmail.com'), 'arjun@gmail.com');
      expect(Validators.emailFromUsername('arjun.r@northeastern.edu'), 'arjun.r@northeastern.edu');
    });
  });

  test('northeasternEmail returns a message only when invalid', () {
    expect(Validators.northeasternEmail('arjun.r@northeastern.edu'), isNull);
    expect(Validators.northeasternEmail(''), 'Enter your Northeastern email.');
    expect(Validators.northeasternEmail('a@gmail.com'), 'Use your @northeastern.edu email.');
  });

  test('displayName is required and limited to 40 characters', () {
    expect(Validators.displayName('Arjun R.'), isNull);
    expect(Validators.displayName('   '), isNotNull);
    expect(Validators.displayName('a' * 41), isNotNull);
  });

  test('optionalPhone allows blank or 10 to 15 digits', () {
    expect(Validators.optionalPhone(''), isNull);
    expect(Validators.optionalPhone(null), isNull);
    expect(Validators.optionalPhone('+1 (617) 555-0142'), isNull);
    expect(Validators.optionalPhone('555-0142'), isNotNull);
    expect(Validators.optionalPhone('617-555-ABCD'), isNotNull);
  });

  test('signInCode needs exactly 6 digits', () {
    expect(Validators.signInCode('482173'), isNull);
    expect(Validators.signInCode('48217'), isNotNull);
    expect(Validators.signInCode('48217a'), isNotNull);
    expect(Validators.signInCode('4821730'), isNotNull);
  });
}
