import 'package:intl/intl.dart';

import '../core/failure.dart';
import '../core/text_problem.dart';
import '../core/time_format.dart';
import '../core/written_text.dart';
import '../features/chat/domain/message.dart';
import '../features/conversations/domain/conversation.dart';
import '../features/conversations/domain/mute.dart';
import '../features/presence/domain/presence.dart';
import '../features/profile/domain/profile.dart';
import '../features/safety/domain/safety.dart';
import 'gen/app_localizations.dart';

/// Texts that depend on more than a name or a number. The domain says what happened; this
/// says it in the language on screen.
extension AppTexts on AppLocalizations {
  /// What went wrong, for a person. Never shows technical details.
  String failure(Object error) => switch (AppFailure.from(error)) {
    AuthFailure(:final kind) => switch (kind) {
      AuthFailureKind.invalidEmail => invalidEmail,
      AuthFailureKind.wrongCredentials => wrongCredentials,
      AuthFailureKind.emailInUse => emailInUse,
      AuthFailureKind.weakPassword => weakPassword,
      AuthFailureKind.tooManyRequests => tooManyAttempts,
      AuthFailureKind.network => noConnection,
      AuthFailureKind.unknown => somethingWrong,
    },
    NetworkFailure() => noConnection,
    UsernameTakenFailure() => usernameTaken,
    PermissionFailure() => notAllowed,
    InviteNotFoundFailure() => inviteExpired,
    MediaFailure(:final kind) => switch (kind) {
      MediaFailureKind.tooLarge => mediaTooLarge,
      MediaFailureKind.unsupportedType => mediaUnsupported,
      MediaFailureKind.rateLimited => mediaRateLimited,
      MediaFailureKind.notFound => mediaGone,
      MediaFailureKind.uploadFailed => uploadFailed,
    },
    UnknownFailure() => somethingWrong,
  };

  // ---- Form fields: null when the text is fine ----

  String? usernameProblem(String input) =>
      switch (UsernamePolicy.validate(input)) {
        null => null,
        TextProblem.tooLong => atMostCharacters(UsernamePolicy.maxLength),
        TextProblem.characters => usernameCharacters,
        _ => atLeastCharacters(UsernamePolicy.minLength),
      };

  String? personNameProblem(String input) =>
      switch (ProfilePolicy.validateName(input)) {
        null => null,
        TextProblem.tooLong => atMostCharacters(ProfilePolicy.maxName),
        _ => enterName,
      };

  String? bioProblem(String input) => ProfilePolicy.validateBio(input) == null
      ? null
      : atMostCharacters(ProfilePolicy.maxBio);

  String? groupNameProblem(String? input) =>
      switch (GroupPolicy.validateName(input)) {
        null => null,
        TextProblem.tooLong => atMostCharacters(GroupPolicy.maxNameLength),
        _ => enterGroupName,
      };

  // ---- Times ----

  /// Conversation-list timestamp: time today, weekday this week, else date.
  String listTime(DateTime? t, {DateTime? now}) {
    if (t == null) return '';
    final local = t.toLocal();
    return switch (daysAgo(t, now: now)) {
      <= 0 => DateFormat.Hm(localeName).format(local),
      1 => yesterday,
      < 7 => DateFormat.E(localeName).format(local),
      _ => DateFormat.yMd(localeName).format(local),
    };
  }

  /// Date separator inside a chat.
  String day(DateTime t, {DateTime? now}) => switch (daysAgo(t, now: now)) {
    0 => today,
    1 => yesterday,
    _ => DateFormat.yMMMMd(localeName).format(t.toLocal()),
  };

  String clock(DateTime t) => DateFormat.Hm(localeName).format(t.toLocal());

  // ---- Presence ----

  /// Header line of a direct chat: "online", "last seen …", or null when nothing may be shown.
  String? presence(Presence p, {DateTime? now}) {
    if (p.online && !p.onlineHidden) return online;
    final seen = p.lastSeen;
    if (seen == null || p.lastSeenHidden) return null;
    final local = seen.toLocal();
    return switch (daysAgo(seen, now: now)) {
      <= 0 => lastSeenToday(clock(seen)),
      1 => lastSeenYesterday(clock(seen)),
      < 7 => lastSeenDay(
        DateFormat.EEEE(localeName).format(local),
        clock(seen),
      ),
      _ => lastSeenDate(DateFormat.yMMMd(localeName).format(local)),
    };
  }

  /// "typing…" for a direct chat; names for a group. Null when nobody types.
  String? typingBy(List<String> names, {required bool group}) =>
      switch (names) {
        [] => null,
        _ when !group => typing,
        [final one] => nameTyping(one),
        [final one, final two] => namesTyping(one, two),
        _ => manyTyping(names.length),
      };

  // ---- Muting ----

  String muteOption(MuteDuration d) => switch (d) {
    MuteDuration.eightHours => muteEightHours,
    MuteDuration.oneWeek => muteOneWeek,
    MuteDuration.always => muteAlways,
  };

  /// "Muted", "Muted until 20:30" (today) or "Muted until Mon 21 Dec".
  String muteState(DateTime until, DateTime now) {
    if (until.year >= MutePolicy.forever.year) return muted;
    return mutedUntil(
      isSameDay(until, now)
          ? clock(until)
          : DateFormat('EEE d MMM', localeName).format(until.toLocal()),
    );
  }

  // ---- Messages ----

  /// One line for a group event, with the display names of who did it and to whom. [me] is
  /// my uid.
  String event(
    SystemEvent e, {
    required String actor,
    required String actorName,
    required String me,
    String? targetName,
  }) {
    final byMe = actor == me;
    final aboutMe = e.target == me;
    final target = targetName ?? someone;
    return switch (e.action) {
      'add' when byMe => eventYouAdded(target),
      'add' when aboutMe => eventAddedYou(actorName),
      'add' => eventAdded(actorName, target),
      'join' => byMe ? eventYouJoined : eventJoined(actorName),
      'remove' when e.target == actor =>
        byMe ? eventYouLeft : eventLeft(actorName),
      'remove' when byMe => eventYouRemoved(target),
      'remove' when aboutMe => eventRemovedYou(actorName),
      'remove' => eventRemoved(actorName, target),
      'promote' when byMe => eventYouPromoted(target),
      'promote' when aboutMe => eventPromotedYou(actorName),
      'promote' => eventPromoted(actorName, target),
      'demote' when byMe => eventYouDemoted(target),
      'demote' when aboutMe => eventDemotedYou(actorName),
      'demote' => eventDemoted(actorName, target),
      'owner' when byMe => eventYouOwner(target),
      'owner' when aboutMe => eventOwnerYou(actorName),
      'owner' => eventOwner(actorName, target),
      'rename' =>
        byMe
            ? eventYouRenamed(e.name ?? '')
            : eventRenamed(actorName, e.name ?? ''),
      'photo' => byMe ? eventYouPhoto : eventPhoto(actorName),
      'photo_removed' =>
        byMe ? eventYouPhotoRemoved : eventPhotoRemoved(actorName),
      _ => byMe ? eventYouUpdated : eventUpdated(actorName),
    };
  }

  /// One line describing [m], for quotes, pins, search results and starred messages.
  String summary(Message m) => m.deletedForEveryone
      ? deletedMessage
      : storedPreview(m.type, MessagePolicy.summary(m));

  /// A preview as it is stored on the server, in the language on screen.
  ///
  /// The stored ones are written once for everybody, in English. Only the words the app itself
  /// put there are translated: what a person typed (a text, a caption, a file name) stays.
  /// [type] is null for a quote, which does not keep it.
  String storedPreview(MessageType? type, String preview) => switch (type) {
    _ when preview == MessagePolicy.deletedText => deletedMessage,
    MessageType.image ||
    null when preview == MediaPolicy.previewFor(null) => '📷 $photo',
    MessageType.voice || null
        when preview.startsWith(MediaPolicy.voicePreview(null)) =>
      '🎤 $voiceMessage${preview.substring(MediaPolicy.voicePreview(null).length)}',
    MessageType.file ||
    null when preview == MediaPolicy.documentPreview(null) => '📄 $document',
    MessageType.location => '📍 $location',
    null when preview == LocationPolicy.preview => '📍 $location',
    _ => written(preview),
  };

  /// What a person wrote, inside a line of the app.
  String written(String text) => inline(text, rtl: localeName == 'ar');

  /// `±12 m`, `±1.5 km`
  String accuracy(double metres) => metres < 1000
      ? accuracyMetres('${metres.round()}')
      : accuracyKilometres(
          (metres / 1000).toStringAsFixed(metres < 10000 ? 1 : 0),
        );

  /// Short type label of a document, e.g. `PDF`.
  String documentType(String? name) =>
      MediaPolicy.documentExtension(name) ?? fileLabel;

  String reportReason(ReportReason r) => switch (r) {
    ReportReason.spam => reasonSpam,
    ReportReason.harassment => reasonHarassment,
    ReportReason.inappropriate => reasonInappropriate,
    ReportReason.impersonation => reasonImpersonation,
    ReportReason.other => reasonOther,
  };
}
