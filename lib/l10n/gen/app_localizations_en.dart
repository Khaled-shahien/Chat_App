// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get cancel => 'Cancel';

  @override
  String get ok => 'OK';

  @override
  String get save => 'Save';

  @override
  String get tryAgain => 'Try again';

  @override
  String get retry => 'Retry';

  @override
  String get back => 'Back';

  @override
  String get more => 'More';

  @override
  String get send => 'Send';

  @override
  String get delete => 'Delete';

  @override
  String get groupFallback => 'Group';

  @override
  String get you => 'You';

  @override
  String get somethingWrong => 'Something went wrong. Please try again.';

  @override
  String nobodyFoundFor(String query) {
    return 'No one found for \"$query\".';
  }

  @override
  String get searchPeopleHint => 'Search by username or name';

  @override
  String get slowStart =>
      'Your account is taking long to load. Check your connection.';

  @override
  String get signOut => 'Sign out';

  @override
  String get enterEmailFirst => 'Enter your email first.';

  @override
  String get resetEmailSent => 'Password reset email sent.';

  @override
  String get createAccountTitle => 'Create your account';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String get email => 'Email';

  @override
  String get enterValidEmail => 'Enter a valid email.';

  @override
  String get password => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get passwordTooShort => 'At least 6 characters.';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get signUp => 'Sign up';

  @override
  String get signIn => 'Sign in';

  @override
  String get haveAccount => 'Already have an account? Sign in';

  @override
  String get newHere => 'New here? Create an account';

  @override
  String get setUpProfile => 'Set up your profile';

  @override
  String get setUpProfileBody =>
      'Others find you by your username. Your email stays private.';

  @override
  String get displayName => 'Display name';

  @override
  String get enterYourName => 'Enter your name.';

  @override
  String get username => 'Username';

  @override
  String get continueAction => 'Continue';

  @override
  String get editTooLate => 'This message can no longer be edited.';

  @override
  String get messageNotSent => 'This message could not be sent.';

  @override
  String get gallery => 'Gallery';

  @override
  String get camera => 'Camera';

  @override
  String get document => 'Document';

  @override
  String get documentHint =>
      'PDF, Word, Excel, PowerPoint, ZIP, TXT · up to 50 MB';

  @override
  String get location => 'Location';

  @override
  String get locationHint => 'Send where you are now, once';

  @override
  String get couldNotOpenPhotos => 'Could not open photos.';

  @override
  String get couldNotOpenFiles => 'Could not open files.';

  @override
  String fileTypeRefused(String name) {
    return '$name: this file type cannot be sent.';
  }

  @override
  String fileTooLarge(String name) {
    return '$name is larger than 50 MB.';
  }

  @override
  String get voiceTooLarge => 'Voice message is larger than 10 MB.';

  @override
  String get deleteForEveryoneTitle => 'Delete for everyone?';

  @override
  String get deleteForEveryoneBody =>
      'The message and any photo, voice note or file in it are removed for everyone in this chat. Notifications already shown on their devices may still display it.';

  @override
  String get deleteTooLate =>
      'This message can no longer be deleted for everyone.';

  @override
  String get deleteFailed => 'Could not delete the message. Try again.';

  @override
  String get reactionFailed => 'Your reaction could not be added.';

  @override
  String get forwarding => 'Forwarding…';

  @override
  String get forwardNotDelivered =>
      'A forwarded message could not be delivered.';

  @override
  String get forwardFailed =>
      'Could not forward. Check your connection and try again.';

  @override
  String get messageNotFound => 'Could not find that message.';

  @override
  String get pinsFailed => 'Pins could not be changed.';

  @override
  String get pinReplacedOldest => 'Pinned. The oldest pin was removed.';

  @override
  String get reply => 'Reply';

  @override
  String get copy => 'Copy';

  @override
  String get forward => 'Forward';

  @override
  String get star => 'Star';

  @override
  String get unstar => 'Unstar';

  @override
  String get starFailed => 'Could not change the star.';

  @override
  String get pin => 'Pin';

  @override
  String get unpin => 'Unpin';

  @override
  String get edit => 'Edit';

  @override
  String get deleteForEveryone => 'Delete for everyone';

  @override
  String get messageInfoAction => 'Info';

  @override
  String get deleteForMe => 'Delete for me';

  @override
  String get report => 'Report';

  @override
  String get searchMessages => 'Search messages';

  @override
  String get block => 'Block';

  @override
  String get unblock => 'Unblock';

  @override
  String get noMessages => 'No messages yet. Say hello 👋';

  @override
  String get groupUpdated => 'Group updated';

  @override
  String youBlocked(String name) {
    return 'You blocked $name.';
  }

  @override
  String get chatUnavailable => 'This chat is not available.';

  @override
  String get notMember => 'You are no longer a member of this group.';

  @override
  String get onlyAdminsSend => 'Only admins can send messages.';

  @override
  String get editMessage => 'Edit message';

  @override
  String get cancelEdit => 'Cancel edit';

  @override
  String get cancelReply => 'Cancel reply';

  @override
  String get attach => 'Attach';

  @override
  String get messageHint => 'Message';

  @override
  String get saveEdit => 'Save edit';

  @override
  String get recordVoice => 'Record voice message';

  @override
  String get forwardTo => 'Forward to';

  @override
  String forwardLimitReached(int count) {
    return 'You can pick up to $count chats.';
  }

  @override
  String forwardLimit(int count) {
    return 'Pick up to $count chats.';
  }

  @override
  String get noForwardTargets => 'No chats to forward to.';

  @override
  String get chatsNotLoaded => 'Could not load your chats.';

  @override
  String sendToCount(int count) {
    return 'Send to $count';
  }

  @override
  String get deleteForMeTitle => 'Delete for me?';

  @override
  String get deleteForMeBody =>
      'It disappears from this chat for you only. Others still see it.';

  @override
  String get clearChat => 'Clear chat';

  @override
  String get clearChatTitle => 'Clear this chat?';

  @override
  String get clearChatBody =>
      'All messages so far disappear for you only. Others still see them.';

  @override
  String get clear => 'Clear';

  @override
  String get chatCleared => 'Chat cleared.';

  @override
  String get findingLocation => 'Finding your location…';

  @override
  String get sendLocationQuestion => 'Send your current location to this chat?';

  @override
  String accurateTo(String distance) {
    return 'Accurate to $distance';
  }

  @override
  String get sendLocationNote =>
      'Everyone in this chat will see this exact point. It is sent once and is not updated.';

  @override
  String get locationOff => 'Location is turned off on this device.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get locationNeeded => 'Allow location access to share where you are.';

  @override
  String get locationBlocked =>
      'Location access is turned off for this app. You can allow it in the app settings.';

  @override
  String get appSettings => 'App settings';

  @override
  String get locationFailed =>
      'Could not find your location. Move to an open area and try again.';

  @override
  String get shareLocation => 'Share location';

  @override
  String locationLabel(String coordinates) {
    return 'Location $coordinates. Open in maps';
  }

  @override
  String get noMapsApp => 'No app on this device can open maps.';

  @override
  String get openInMaps => 'Open in maps';

  @override
  String get forwarded => 'Forwarded';

  @override
  String get starred => 'Starred';

  @override
  String get notSent => 'Not sent';

  @override
  String get statusSending => 'Sending';

  @override
  String get statusSent => 'Sent';

  @override
  String get statusDelivered => 'Delivered';

  @override
  String get statusRead => 'Read';

  @override
  String get show => 'Show';

  @override
  String get messageInfo => 'Message info';

  @override
  String get readBy => 'Read by';

  @override
  String get deliveredTo => 'Delivered to';

  @override
  String get notDelivered => 'Not delivered yet';

  @override
  String get deliveredNote =>
      'Delivered means it reached their app while the app was open.';

  @override
  String searchHelp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Search by whole words or the start of words, at least $count letters.',
    );
    return '$_temp0';
  }

  @override
  String get noMessagesFound => 'No messages found.';

  @override
  String get pinnedMessage => 'Pinned message';

  @override
  String pinnedMessageOf(int index, int count) {
    return 'Pinned message $index of $count';
  }

  @override
  String pinnedLabel(String title, String preview) {
    return '$title: $preview. Go to message';
  }

  @override
  String removeReaction(String emoji) {
    return 'Remove reaction $emoji';
  }

  @override
  String reactWith(String emoji) {
    return 'React with $emoji';
  }

  @override
  String get moreReactions => 'More reactions';

  @override
  String get typeOneEmoji => 'Type one emoji.';

  @override
  String get reactWithAny => 'React with any emoji';

  @override
  String get openEmojiKeyboard => 'Open the emoji keyboard';

  @override
  String get react => 'React';

  @override
  String get tapToRemove => 'Tap to remove';

  @override
  String get starredMessages => 'Starred messages';

  @override
  String get noStarred =>
      'No starred messages. Long-press a message and choose Star to find it here later.';

  @override
  String get messageUnavailable => 'This message is no longer available.';

  @override
  String get allowMicrophone =>
      'Allow microphone access to record voice messages.';

  @override
  String get recordingFailed => 'Could not start recording.';

  @override
  String get recordingTooShort => 'Recording too short.';

  @override
  String get recordingNotSaved => 'Could not save the recording.';

  @override
  String get discardRecording => 'Discard recording';

  @override
  String get recording => 'Recording';

  @override
  String get sendVoice => 'Send voice message';

  @override
  String get savingRecording => 'Saving recording';

  @override
  String voiceMessageLabel(String duration) {
    return 'Voice message, $duration';
  }

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get couldNotPlay => 'Could not play';

  @override
  String get retryUpload => 'Retry upload';

  @override
  String get uploading => 'Uploading';

  @override
  String get discard => 'Discard';

  @override
  String get notInviteLink => 'That is not an invite link.';

  @override
  String get signOutTitle => 'Sign out?';

  @override
  String get signOutBody =>
      'You will need your email and password to come back. Your chats stay in your account.';

  @override
  String get archived => 'Archived';

  @override
  String get chats => 'Chats';

  @override
  String get profile => 'Profile';

  @override
  String get joinWithLink => 'Join with link';

  @override
  String get privacy => 'Privacy';

  @override
  String get newChat => 'New chat';

  @override
  String get noChats =>
      'No chats yet.\nFind someone by name or username to start one.';

  @override
  String get startChat => 'Start a chat';

  @override
  String archivedCount(int count) {
    return 'Archived ($count)';
  }

  @override
  String get groupCreated => 'Group created';

  @override
  String get sayHello => 'Say hello 👋';

  @override
  String get unmute => 'Unmute';

  @override
  String get muteMore => 'Mute notifications…';

  @override
  String get markUnread => 'Mark as unread';

  @override
  String get archive => 'Archive';

  @override
  String get unarchive => 'Unarchive';

  @override
  String get pasteInviteLink => 'Paste the invite link';

  @override
  String get open => 'Open';

  @override
  String get muteNotifications => 'Mute notifications';

  @override
  String get muteMentionNote =>
      'You will still be notified when someone mentions you.';

  @override
  String get tapToUnmute => 'Tap to unmute';

  @override
  String get newGroup => 'New group';

  @override
  String get typeToFind => 'Or type at least 2 characters to find someone.';

  @override
  String get peopleYouKnow => 'People you know';

  @override
  String get typeTwoCharacters => 'Type at least 2 characters.';

  @override
  String couldNotAdd(String names) {
    return 'Could not add: $names';
  }

  @override
  String get addMembers => 'Add members';

  @override
  String get add => 'Add';

  @override
  String addCount(int count) {
    return 'Add ($count)';
  }

  @override
  String get leaveCreateTitle => 'Leave without creating the group?';

  @override
  String get leaveCreateBody =>
      'The name and the people you chose are not saved.';

  @override
  String get leave => 'Leave';

  @override
  String get create => 'Create';

  @override
  String get groupName => 'Group name';

  @override
  String addMembersCount(int count) {
    return 'Add members ($count)';
  }

  @override
  String get groupInfo => 'Group info';

  @override
  String get editGroupInfo => 'Edit group info';

  @override
  String get inviteViaLink => 'Invite via link';

  @override
  String get groupPermissions => 'Group permissions';

  @override
  String get permissionSend => 'Members can send messages';

  @override
  String get permissionAdd => 'Members can add members';

  @override
  String get permissionEdit => 'Members can edit group info';

  @override
  String get leaveGroup => 'Leave group';

  @override
  String get transferFirst => 'Transfer ownership first';

  @override
  String get transferFirstBody =>
      'You own this group. Make another member the owner from the members list, then leave.';

  @override
  String get onlyMemberBody =>
      'You own this group and are its only member. Add someone and make them the owner to leave.';

  @override
  String get leaveGroupBody =>
      'You will stop receiving messages from this group.';

  @override
  String get everyone => 'Everyone';

  @override
  String get adminsOnly => 'Admins only';

  @override
  String nameYou(String name) {
    return '$name (You)';
  }

  @override
  String get owner => 'Owner';

  @override
  String get admin => 'Admin';

  @override
  String messageName(String name) {
    return 'Message $name';
  }

  @override
  String get makeAdmin => 'Make group admin';

  @override
  String get dismissAdmin => 'Dismiss as admin';

  @override
  String get makeOwner => 'Make group owner';

  @override
  String makeOwnerTitle(String name) {
    return 'Make $name the owner?';
  }

  @override
  String get makeOwnerBody =>
      'You will become an admin. Only the new owner can undo this.';

  @override
  String get makeOwnerAction => 'Make owner';

  @override
  String get removeFromGroup => 'Remove from group';

  @override
  String removeTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String removeBody(String name) {
    return '$name will no longer see new messages in this group.';
  }

  @override
  String removeBodyLink(String name) {
    return '$name will no longer see new messages in this group. The invite link is replaced, so the old one cannot be used to come back.';
  }

  @override
  String get remove => 'Remove';

  @override
  String get descriptionOptional => 'Description (optional)';

  @override
  String get choosePhoto => 'Choose photo';

  @override
  String get removePhoto => 'Remove photo';

  @override
  String get changeGroupPhoto => 'Change group photo';

  @override
  String youCanAddUpTo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You can add up to $count people.',
      one: 'You can add 1 person.',
    );
    return '$_temp0';
  }

  @override
  String removeName(String name) {
    return 'Remove $name';
  }

  @override
  String get alreadyInGroup => 'Already in the group';

  @override
  String get inviteNotAllowed =>
      'Only people who may add members can share the link.';

  @override
  String get inviteWarning =>
      'Anyone signed in to Chat who has this link can join this group. Share it only with people you trust.';

  @override
  String get createInviteLink => 'Create invite link';

  @override
  String get shareLink => 'Share link';

  @override
  String get groupInvite => 'Group invite';

  @override
  String get copyLink => 'Copy link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get resetLink => 'Reset link';

  @override
  String get resetLinkNote => 'The current link stops working.';

  @override
  String get resetLinkTitle => 'Reset invite link?';

  @override
  String get resetLinkBody =>
      'People will no longer be able to join with the current link.';

  @override
  String get reset => 'Reset';

  @override
  String get turnOffLink => 'Turn off link';

  @override
  String get turnOffLinkTitle => 'Turn off invite link?';

  @override
  String get turnOffLinkBody => 'Nobody will be able to join with it.';

  @override
  String get turnOff => 'Turn off';

  @override
  String get inviteNotValid => 'This invite link is not valid.';

  @override
  String get joining => 'Joining…';

  @override
  String get joinGroup => 'Join group';

  @override
  String photoOf(String name) {
    return '$name photo';
  }

  @override
  String get photo => 'Photo';

  @override
  String get reloadPhoto => 'Reload photo';

  @override
  String get couldNotOpenFile => 'Could not open the file.';

  @override
  String get downloadFailed =>
      'Could not download the file. Check your connection and try again.';

  @override
  String get downloading => 'Downloading';

  @override
  String get sendPhoto => 'Send photo';

  @override
  String photoOfCount(int index, int count) {
    return 'Photo $index of $count';
  }

  @override
  String get addCaption => 'Add a caption';

  @override
  String get captionFirst => 'Caption (first photo)';

  @override
  String get showOnline => 'Show when I\'m online';

  @override
  String get showLastSeen => 'Show my last seen';

  @override
  String get nobody => 'Nobody';

  @override
  String get blockedTitle => 'Blocked';

  @override
  String get privacyNote =>
      'When hidden, other people cannot read this at all; the server rules refuse it. Typing indicators are shown only to members of the same chat.';

  @override
  String get readReceipts => 'Read receipts';

  @override
  String get readReceiptsNote =>
      'If turned off, people in direct chats won\'t see when you read their messages, and you won\'t see when they read yours. Group chats always send read receipts.';

  @override
  String get noBlocked => 'You have not blocked anyone.';

  @override
  String get contactInfo => 'Contact info';

  @override
  String get accountDeleted => 'This account was deleted.';

  @override
  String get deletedAccount => 'Deleted account';

  @override
  String get about => 'About';

  @override
  String get yourName => 'Your name';

  @override
  String get name => 'Name';

  @override
  String get aboutHint => 'Add a few words about yourself';

  @override
  String get photoVisibility =>
      'Your photo is visible to signed-in users, except people you blocked or who blocked you.';

  @override
  String get changeProfilePhoto => 'Change profile photo';

  @override
  String unblockName(String name) {
    return 'Unblock $name';
  }

  @override
  String blockName(String name) {
    return 'Block $name';
  }

  @override
  String reportName(String name) {
    return 'Report $name';
  }

  @override
  String blockTitle(String name) {
    return 'Block $name?';
  }

  @override
  String get blockBody =>
      'Neither of you will be able to send messages in your direct chat, and they cannot start a new chat with you or add you to groups. In groups you share, their messages are collapsed for you and you get no notifications from them. They are not told.';

  @override
  String nameBlocked(String name) {
    return '$name is blocked.';
  }

  @override
  String nameUnblocked(String name) {
    return '$name is unblocked.';
  }

  @override
  String get reportMessage => 'Report message';

  @override
  String reportedAndBlocked(String name) {
    return 'Reported and blocked $name.';
  }

  @override
  String get reportThanks => 'Thanks, your report was sent.';

  @override
  String get detailsOptional => 'Details (optional)';

  @override
  String get alsoBlock => 'Also block this person';

  @override
  String get sendReport => 'Send report';

  @override
  String get blockedMessage => 'Message from someone you blocked';

  @override
  String get reasonSpam => 'Spam';

  @override
  String get reasonHarassment => 'Harassment or bullying';

  @override
  String get reasonInappropriate => 'Inappropriate content';

  @override
  String get reasonImpersonation => 'Pretending to be someone else';

  @override
  String get reasonOther => 'Something else';

  @override
  String get invalidEmail => 'Invalid email address.';

  @override
  String get wrongCredentials => 'Wrong email or password.';

  @override
  String get emailInUse => 'This email is already registered.';

  @override
  String get weakPassword => 'Password is too weak (at least 6 characters).';

  @override
  String get tooManyAttempts => 'Too many attempts. Try again later.';

  @override
  String get noConnection => 'No connection. Check your internet.';

  @override
  String get usernameTaken => 'That username is taken.';

  @override
  String get notAllowed => 'You are not allowed to do that.';

  @override
  String get inviteExpired => 'This invite link is not valid any more.';

  @override
  String get mediaTooLarge => 'That file is too large.';

  @override
  String get mediaUnsupported => 'That file type is not supported.';

  @override
  String get mediaRateLimited => 'Too many uploads. Wait a minute.';

  @override
  String get mediaGone => 'That file is no longer available.';

  @override
  String get uploadFailed => 'Upload failed. Check your connection.';

  @override
  String atLeastCharacters(int count) {
    return 'At least $count characters.';
  }

  @override
  String atMostCharacters(int count) {
    return 'At most $count characters.';
  }

  @override
  String get usernameCharacters => 'Use English letters, digits and _ only.';

  @override
  String get enterName => 'Enter a name.';

  @override
  String get enterGroupName => 'Enter a group name.';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get online => 'online';

  @override
  String lastSeenToday(String time) {
    return 'last seen today at $time';
  }

  @override
  String lastSeenYesterday(String time) {
    return 'last seen yesterday at $time';
  }

  @override
  String lastSeenDay(String day, String time) {
    return 'last seen $day at $time';
  }

  @override
  String lastSeenDate(String date) {
    return 'last seen $date';
  }

  @override
  String get typing => 'typing…';

  @override
  String nameTyping(String name) {
    return '$name is typing…';
  }

  @override
  String namesTyping(String first, String second) {
    return '$first and $second are typing…';
  }

  @override
  String manyTyping(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people are typing…',
    );
    return '$_temp0';
  }

  @override
  String get muteEightHours => '8 hours';

  @override
  String get muteOneWeek => '1 week';

  @override
  String get muteAlways => 'Always';

  @override
  String get muted => 'Muted';

  @override
  String mutedUntil(String time) {
    return 'Muted until $time';
  }

  @override
  String get edited => 'edited';

  @override
  String get tapForGroupInfo => 'tap for group info';

  @override
  String get youPrefix => 'You:';

  @override
  String get someone => 'someone';

  @override
  String eventYouAdded(String target) {
    return 'You added $target';
  }

  @override
  String eventAdded(String actor, String target) {
    return '$actor added $target';
  }

  @override
  String eventAddedYou(String actor) {
    return '$actor added you';
  }

  @override
  String get eventYouJoined => 'You joined via invite link';

  @override
  String eventJoined(String actor) {
    return '$actor joined via invite link';
  }

  @override
  String get eventYouLeft => 'You left';

  @override
  String eventLeft(String actor) {
    return '$actor left';
  }

  @override
  String eventYouRemoved(String target) {
    return 'You removed $target';
  }

  @override
  String eventRemoved(String actor, String target) {
    return '$actor removed $target';
  }

  @override
  String eventRemovedYou(String actor) {
    return '$actor removed you';
  }

  @override
  String eventYouPromoted(String target) {
    return 'You made $target an admin';
  }

  @override
  String eventPromoted(String actor, String target) {
    return '$actor made $target an admin';
  }

  @override
  String eventPromotedYou(String actor) {
    return '$actor made you an admin';
  }

  @override
  String eventYouDemoted(String target) {
    return 'You removed $target as admin';
  }

  @override
  String eventDemoted(String actor, String target) {
    return '$actor removed $target as admin';
  }

  @override
  String eventDemotedYou(String actor) {
    return '$actor removed you as admin';
  }

  @override
  String eventYouOwner(String target) {
    return 'You made $target the group owner';
  }

  @override
  String eventOwner(String actor, String target) {
    return '$actor made $target the group owner';
  }

  @override
  String eventOwnerYou(String actor) {
    return '$actor made you the group owner';
  }

  @override
  String eventYouRenamed(String name) {
    return 'You changed the group name to \"$name\"';
  }

  @override
  String eventRenamed(String actor, String name) {
    return '$actor changed the group name to \"$name\"';
  }

  @override
  String get eventYouPhoto => 'You changed the group photo';

  @override
  String eventPhoto(String actor) {
    return '$actor changed the group photo';
  }

  @override
  String get eventYouPhotoRemoved => 'You removed the group photo';

  @override
  String eventPhotoRemoved(String actor) {
    return '$actor removed the group photo';
  }

  @override
  String get eventYouUpdated => 'You updated the group';

  @override
  String eventUpdated(String actor) {
    return '$actor updated the group';
  }

  @override
  String get deletedMessage => 'This message was deleted';

  @override
  String get voiceMessage => 'Voice message';

  @override
  String get fileLabel => 'FILE';

  @override
  String documentLabel(String name, String size) {
    return 'Document $name, $size';
  }

  @override
  String membersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String peopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String filesSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files were skipped: unsupported type.',
      one: '1 file was skipped: unsupported type.',
    );
    return '$_temp0';
  }

  @override
  String photosTooLarge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos larger than 15 MB were not sent.',
      one: '1 photo larger than 15 MB was not sent.',
    );
    return '$_temp0';
  }

  @override
  String forwardedTo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Forwarded to $count chats',
      one: 'Forwarded',
    );
    return '$_temp0';
  }

  @override
  String forwardPartly(int failed, int total) {
    return 'Could not forward to $failed of $total chats.';
  }

  @override
  String reactionsLabel(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reactions',
      one: '1 reaction',
    );
    return '$_temp0: $list. Show who reacted';
  }

  @override
  String leaveGroupTitle(String name) {
    return 'Leave \"$name\"?';
  }

  @override
  String inviteMessage(String name, String link) {
    return 'Join \"$name\" on Chat: $link';
  }

  @override
  String noAppFor(String type) {
    return 'No app on this device can open $type files.';
  }

  @override
  String accuracyMetres(String distance) {
    return '±$distance m';
  }

  @override
  String accuracyKilometres(String distance) {
    return '±$distance km';
  }

  @override
  String get alreadyMemberOpen => 'You\'re already in this group · Open';

  @override
  String get settings => 'Settings';

  @override
  String get look => 'Appearance';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'Same as the phone';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'Same as the phone';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationContent => 'What notifications show';

  @override
  String get previewFull => 'Name and message';

  @override
  String get previewSenderOnly => 'Name only';

  @override
  String get previewGeneric => 'Only that there is a new message';

  @override
  String get notificationContentNote =>
      'Also applies to the lock screen. Kept in your account, so it is the same on all your phones.';

  @override
  String get account => 'Account';

  @override
  String get channelMessages => 'Messages';

  @override
  String get channelMessagesNote => 'New messages in private chats';

  @override
  String get channelGroups => 'Group messages';

  @override
  String get channelGroupsNote => 'New messages in groups';

  @override
  String get channelMentions => 'Mentions';

  @override
  String get channelMentionsNote => 'When someone mentions you';

  @override
  String unreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread messages',
      one: '1 unread message',
    );
    return '$_temp0';
  }

  @override
  String get unreadMarked => 'Marked as unread';

  @override
  String get pinnedChat => 'Pinned';

  @override
  String get draftPrefix => 'Draft:';

  @override
  String get toNewest => 'Go to the newest message';

  @override
  String newMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new messages',
      one: '1 new message',
    );
    return '$_temp0';
  }

  @override
  String get mentionPeople => 'People to mention';
}
