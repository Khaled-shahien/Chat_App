/// Public profile (`profiles/{uid}`); never contains email or phone.
class Profile {
  const Profile({
    required this.uid,
    required this.displayName,
    required this.username,
    this.photoUrl,
    this.photoPath,
    this.bio,
  });

  final String uid;
  final String displayName;
  final String username;
  final String? photoUrl;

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
  static final _pattern = RegExp(r'^[a-z0-9_]{3,20}$');

  static String normalize(String input) => input.trim().toLowerCase();

  static String? validate(String input) {
    final v = normalize(input);
    if (v.length < 3) return 'At least 3 characters.';
    if (v.length > 20) return 'At most 20 characters.';
    if (!_pattern.hasMatch(v)) return 'Use English letters, digits and _ only.';
    return null;
  }
}

/// Name and bio limits mirrored from `firestore.rules`.
abstract final class ProfilePolicy {
  static const maxName = 60;
  static const maxBio = 140;

  static String? validateName(String input) {
    final v = input.trim();
    if (v.isEmpty) return 'Enter a name.';
    if (v.length > maxName) return 'At most $maxName characters.';
    return null;
  }

  static String? validateBio(String input) =>
      input.trim().length > maxBio ? 'At most $maxBio characters.' : null;
}
