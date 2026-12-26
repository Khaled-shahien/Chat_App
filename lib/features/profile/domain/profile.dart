import '../../../core/text_problem.dart';

/// Public profile (`profiles/{uid}`); never contains email or phone.
class Profile {
  const Profile({
    required this.uid,
    required this.displayName,
    required this.username,
    this.photoPath,
    this.bio,
  });

  final String uid;
  final String displayName;
  final String username;

  /// Storage path of the profile photo (`profiles/<uid>/<uuid>.<ext>`), shown via a signed URL.
  final String? photoPath;
  final String? bio;

  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    return parts
        .take(2)
        .map((p) => String.fromCharCode(p.runes.first).toUpperCase())
        .join();
  }
}

/// Username rules mirrored from `firestore.rules` (`^[a-z0-9_]{3,20}$`, stored lowercase).
abstract final class UsernamePolicy {
  static const minLength = 3;
  static const maxLength = 20;
  static final _pattern = RegExp(r'^[a-z0-9_]{3,20}$');

  static String normalize(String input) => input.trim().toLowerCase();

  static TextProblem? validate(String input) {
    final v = normalize(input);
    if (v.length < minLength) return TextProblem.tooShort;
    if (v.length > maxLength) return TextProblem.tooLong;
    if (!_pattern.hasMatch(v)) return TextProblem.characters;
    return null;
  }
}

/// Name and bio limits mirrored from `firestore.rules`.
abstract final class ProfilePolicy {
  static const maxName = 60;
  static const maxBio = 140;

  static TextProblem? validateName(String input) {
    final v = input.trim();
    if (v.isEmpty) return TextProblem.empty;
    if (v.length > maxName) return TextProblem.tooLong;
    return null;
  }

  static TextProblem? validateBio(String input) =>
      input.trim().length > maxBio ? TextProblem.tooLong : null;
}
