import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ar'),
  ];

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @groupFallback.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get groupFallback;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @somethingWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get somethingWrong;

  /// No description provided for @nobodyFoundFor.
  ///
  /// In en, this message translates to:
  /// **'No one found for \"{query}\".'**
  String nobodyFoundFor(String query);

  /// No description provided for @searchPeopleHint.
  ///
  /// In en, this message translates to:
  /// **'Search by username or name'**
  String get searchPeopleHint;

  /// No description provided for @slowStart.
  ///
  /// In en, this message translates to:
  /// **'Your account is taking long to load. Check your connection.'**
  String get slowStart;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @enterEmailFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter your email first.'**
  String get enterEmailFirst;

  /// No description provided for @resetEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset email sent.'**
  String get resetEmailSent;

  /// No description provided for @createAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get createAccountTitle;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @enterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email.'**
  String get enterValidEmail;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'At least 6 characters.'**
  String get passwordTooShort;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get haveAccount;

  /// No description provided for @newHere.
  ///
  /// In en, this message translates to:
  /// **'New here? Create an account'**
  String get newHere;

  /// No description provided for @setUpProfile.
  ///
  /// In en, this message translates to:
  /// **'Set up your profile'**
  String get setUpProfile;

  /// No description provided for @setUpProfileBody.
  ///
  /// In en, this message translates to:
  /// **'Others find you by your username. Your email stays private.'**
  String get setUpProfileBody;

  /// No description provided for @displayName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// No description provided for @enterYourName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name.'**
  String get enterYourName;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @editTooLate.
  ///
  /// In en, this message translates to:
  /// **'This message can no longer be edited.'**
  String get editTooLate;

  /// No description provided for @messageNotSent.
  ///
  /// In en, this message translates to:
  /// **'This message could not be sent.'**
  String get messageNotSent;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @document.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get document;

  /// No description provided for @documentHint.
  ///
  /// In en, this message translates to:
  /// **'PDF, Word, Excel, PowerPoint, ZIP, TXT · up to 50 MB'**
  String get documentHint;

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @locationHint.
  ///
  /// In en, this message translates to:
  /// **'Send where you are now, once'**
  String get locationHint;

  /// No description provided for @couldNotOpenPhotos.
  ///
  /// In en, this message translates to:
  /// **'Could not open photos.'**
  String get couldNotOpenPhotos;

  /// No description provided for @couldNotOpenFiles.
  ///
  /// In en, this message translates to:
  /// **'Could not open files.'**
  String get couldNotOpenFiles;

  /// No description provided for @fileTypeRefused.
  ///
  /// In en, this message translates to:
  /// **'{name}: this file type cannot be sent.'**
  String fileTypeRefused(String name);

  /// No description provided for @fileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'{name} is larger than 50 MB.'**
  String fileTooLarge(String name);

  /// No description provided for @voiceTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Voice message is larger than 10 MB.'**
  String get voiceTooLarge;

  /// No description provided for @deleteForEveryoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete for everyone?'**
  String get deleteForEveryoneTitle;

  /// No description provided for @deleteForEveryoneBody.
  ///
  /// In en, this message translates to:
  /// **'The message and any photo, voice note or file in it are removed for everyone in this chat. Notifications already shown on their devices may still display it.'**
  String get deleteForEveryoneBody;

  /// No description provided for @deleteTooLate.
  ///
  /// In en, this message translates to:
  /// **'This message can no longer be deleted for everyone.'**
  String get deleteTooLate;

  /// No description provided for @deleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the message. Try again.'**
  String get deleteFailed;

  /// No description provided for @reactionFailed.
  ///
  /// In en, this message translates to:
  /// **'Your reaction could not be added.'**
  String get reactionFailed;

  /// No description provided for @forwarding.
  ///
  /// In en, this message translates to:
  /// **'Forwarding…'**
  String get forwarding;

  /// No description provided for @forwardNotDelivered.
  ///
  /// In en, this message translates to:
  /// **'A forwarded message could not be delivered.'**
  String get forwardNotDelivered;

  /// No description provided for @forwardFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not forward. Check your connection and try again.'**
  String get forwardFailed;

  /// No description provided for @messageNotFound.
  ///
  /// In en, this message translates to:
  /// **'Could not find that message.'**
  String get messageNotFound;

  /// No description provided for @pinsFailed.
  ///
  /// In en, this message translates to:
  /// **'Pins could not be changed.'**
  String get pinsFailed;

  /// No description provided for @pinReplacedOldest.
  ///
  /// In en, this message translates to:
  /// **'Pinned. The oldest pin was removed.'**
  String get pinReplacedOldest;

  /// No description provided for @reply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get reply;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @forward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get forward;

  /// No description provided for @star.
  ///
  /// In en, this message translates to:
  /// **'Star'**
  String get star;

  /// No description provided for @unstar.
  ///
  /// In en, this message translates to:
  /// **'Unstar'**
  String get unstar;

  /// No description provided for @starFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not change the star.'**
  String get starFailed;

  /// No description provided for @pin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pin;

  /// No description provided for @unpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpin;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @deleteForEveryone.
  ///
  /// In en, this message translates to:
  /// **'Delete for everyone'**
  String get deleteForEveryone;

  /// No description provided for @messageInfoAction.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get messageInfoAction;

  /// No description provided for @deleteForMe.
  ///
  /// In en, this message translates to:
  /// **'Delete for me'**
  String get deleteForMe;

  /// No description provided for @report.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get report;

  /// No description provided for @searchMessages.
  ///
  /// In en, this message translates to:
  /// **'Search messages'**
  String get searchMessages;

  /// No description provided for @block.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get block;

  /// No description provided for @unblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get unblock;

  /// No description provided for @noMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Say hello 👋'**
  String get noMessages;

  /// No description provided for @groupUpdated.
  ///
  /// In en, this message translates to:
  /// **'Group updated'**
  String get groupUpdated;

  /// No description provided for @youBlocked.
  ///
  /// In en, this message translates to:
  /// **'You blocked {name}.'**
  String youBlocked(String name);

  /// No description provided for @chatUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This chat is not available.'**
  String get chatUnavailable;

  /// No description provided for @notMember.
  ///
  /// In en, this message translates to:
  /// **'You are no longer a member of this group.'**
  String get notMember;

  /// No description provided for @onlyAdminsSend.
  ///
  /// In en, this message translates to:
  /// **'Only admins can send messages.'**
  String get onlyAdminsSend;

  /// No description provided for @editMessage.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get editMessage;

  /// No description provided for @cancelEdit.
  ///
  /// In en, this message translates to:
  /// **'Cancel edit'**
  String get cancelEdit;

  /// No description provided for @cancelReply.
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get cancelReply;

  /// No description provided for @attach.
  ///
  /// In en, this message translates to:
  /// **'Attach'**
  String get attach;

  /// No description provided for @messageHint.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get messageHint;

  /// No description provided for @saveEdit.
  ///
  /// In en, this message translates to:
  /// **'Save edit'**
  String get saveEdit;

  /// No description provided for @recordVoice.
  ///
  /// In en, this message translates to:
  /// **'Record voice message'**
  String get recordVoice;

  /// No description provided for @forwardTo.
  ///
  /// In en, this message translates to:
  /// **'Forward to'**
  String get forwardTo;

  /// No description provided for @forwardLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You can pick up to {count} chats.'**
  String forwardLimitReached(int count);

  /// No description provided for @forwardLimit.
  ///
  /// In en, this message translates to:
  /// **'Pick up to {count} chats.'**
  String forwardLimit(int count);

  /// No description provided for @noForwardTargets.
  ///
  /// In en, this message translates to:
  /// **'No chats to forward to.'**
  String get noForwardTargets;

  /// No description provided for @chatsNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'Could not load your chats.'**
  String get chatsNotLoaded;

  /// No description provided for @sendToCount.
  ///
  /// In en, this message translates to:
  /// **'Send to {count}'**
  String sendToCount(int count);

  /// No description provided for @deleteForMeTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete for me?'**
  String get deleteForMeTitle;

  /// No description provided for @deleteForMeBody.
  ///
  /// In en, this message translates to:
  /// **'It disappears from this chat for you only. Others still see it.'**
  String get deleteForMeBody;

  /// No description provided for @clearChat.
  ///
  /// In en, this message translates to:
  /// **'Clear chat'**
  String get clearChat;

  /// No description provided for @clearChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear this chat?'**
  String get clearChatTitle;

  /// No description provided for @clearChatBody.
  ///
  /// In en, this message translates to:
  /// **'All messages so far disappear for you only. Others still see them.'**
  String get clearChatBody;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @chatCleared.
  ///
  /// In en, this message translates to:
  /// **'Chat cleared.'**
  String get chatCleared;

  /// No description provided for @findingLocation.
  ///
  /// In en, this message translates to:
  /// **'Finding your location…'**
  String get findingLocation;

  /// No description provided for @sendLocationQuestion.
  ///
  /// In en, this message translates to:
  /// **'Send your current location to this chat?'**
  String get sendLocationQuestion;

  /// No description provided for @accurateTo.
  ///
  /// In en, this message translates to:
  /// **'Accurate to {distance}'**
  String accurateTo(String distance);

  /// No description provided for @sendLocationNote.
  ///
  /// In en, this message translates to:
  /// **'Everyone in this chat will see this exact point. It is sent once and is not updated.'**
  String get sendLocationNote;

  /// No description provided for @locationOff.
  ///
  /// In en, this message translates to:
  /// **'Location is turned off on this device.'**
  String get locationOff;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @locationNeeded.
  ///
  /// In en, this message translates to:
  /// **'Allow location access to share where you are.'**
  String get locationNeeded;

  /// No description provided for @locationBlocked.
  ///
  /// In en, this message translates to:
  /// **'Location access is turned off for this app. You can allow it in the app settings.'**
  String get locationBlocked;

  /// No description provided for @appSettings.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get appSettings;

  /// No description provided for @locationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not find your location. Move to an open area and try again.'**
  String get locationFailed;

  /// No description provided for @shareLocation.
  ///
  /// In en, this message translates to:
  /// **'Share location'**
  String get shareLocation;

  /// No description provided for @locationLabel.
  ///
  /// In en, this message translates to:
  /// **'Location {coordinates}. Open in maps'**
  String locationLabel(String coordinates);

  /// No description provided for @noMapsApp.
  ///
  /// In en, this message translates to:
  /// **'No app on this device can open maps.'**
  String get noMapsApp;

  /// No description provided for @openInMaps.
  ///
  /// In en, this message translates to:
  /// **'Open in maps'**
  String get openInMaps;

  /// No description provided for @forwarded.
  ///
  /// In en, this message translates to:
  /// **'Forwarded'**
  String get forwarded;

  /// No description provided for @starred.
  ///
  /// In en, this message translates to:
  /// **'Starred'**
  String get starred;

  /// No description provided for @notSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get notSent;

  /// No description provided for @statusSending.
  ///
  /// In en, this message translates to:
  /// **'Sending'**
  String get statusSending;

  /// No description provided for @statusSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get statusSent;

  /// No description provided for @statusDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get statusDelivered;

  /// No description provided for @statusRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get statusRead;

  /// No description provided for @show.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get show;

  /// No description provided for @messageInfo.
  ///
  /// In en, this message translates to:
  /// **'Message info'**
  String get messageInfo;

  /// No description provided for @readBy.
  ///
  /// In en, this message translates to:
  /// **'Read by'**
  String get readBy;

  /// No description provided for @deliveredTo.
  ///
  /// In en, this message translates to:
  /// **'Delivered to'**
  String get deliveredTo;

  /// No description provided for @notDelivered.
  ///
  /// In en, this message translates to:
  /// **'Not delivered yet'**
  String get notDelivered;

  /// No description provided for @deliveredNote.
  ///
  /// In en, this message translates to:
  /// **'Delivered means it reached their app while the app was open.'**
  String get deliveredNote;

  /// No description provided for @searchHelp.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Search by whole words or the start of words, at least {count} letters.}}'**
  String searchHelp(int count);

  /// No description provided for @noMessagesFound.
  ///
  /// In en, this message translates to:
  /// **'No messages found.'**
  String get noMessagesFound;

  /// No description provided for @pinnedMessage.
  ///
  /// In en, this message translates to:
  /// **'Pinned message'**
  String get pinnedMessage;

  /// No description provided for @pinnedMessageOf.
  ///
  /// In en, this message translates to:
  /// **'Pinned message {index} of {count}'**
  String pinnedMessageOf(int index, int count);

  /// No description provided for @pinnedLabel.
  ///
  /// In en, this message translates to:
  /// **'{title}: {preview}. Go to message'**
  String pinnedLabel(String title, String preview);

  /// No description provided for @removeReaction.
  ///
  /// In en, this message translates to:
  /// **'Remove reaction {emoji}'**
  String removeReaction(String emoji);

  /// No description provided for @reactWith.
  ///
  /// In en, this message translates to:
  /// **'React with {emoji}'**
  String reactWith(String emoji);

  /// No description provided for @moreReactions.
  ///
  /// In en, this message translates to:
  /// **'More reactions'**
  String get moreReactions;

  /// No description provided for @typeOneEmoji.
  ///
  /// In en, this message translates to:
  /// **'Type one emoji.'**
  String get typeOneEmoji;

  /// No description provided for @reactWithAny.
  ///
  /// In en, this message translates to:
  /// **'React with any emoji'**
  String get reactWithAny;

  /// No description provided for @openEmojiKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Open the emoji keyboard'**
  String get openEmojiKeyboard;

  /// No description provided for @react.
  ///
  /// In en, this message translates to:
  /// **'React'**
  String get react;

  /// No description provided for @tapToRemove.
  ///
  /// In en, this message translates to:
  /// **'Tap to remove'**
  String get tapToRemove;

  /// No description provided for @starredMessages.
  ///
  /// In en, this message translates to:
  /// **'Starred messages'**
  String get starredMessages;

  /// No description provided for @noStarred.
  ///
  /// In en, this message translates to:
  /// **'No starred messages. Long-press a message and choose Star to find it here later.'**
  String get noStarred;

  /// No description provided for @messageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This message is no longer available.'**
  String get messageUnavailable;

  /// No description provided for @allowMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone access to record voice messages.'**
  String get allowMicrophone;

  /// No description provided for @recordingFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start recording.'**
  String get recordingFailed;

  /// No description provided for @recordingTooShort.
  ///
  /// In en, this message translates to:
  /// **'Recording too short.'**
  String get recordingTooShort;

  /// No description provided for @recordingNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Could not save the recording.'**
  String get recordingNotSaved;

  /// No description provided for @discardRecording.
  ///
  /// In en, this message translates to:
  /// **'Discard recording'**
  String get discardRecording;

  /// No description provided for @recording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get recording;

  /// No description provided for @sendVoice.
  ///
  /// In en, this message translates to:
  /// **'Send voice message'**
  String get sendVoice;

  /// No description provided for @savingRecording.
  ///
  /// In en, this message translates to:
  /// **'Saving recording'**
  String get savingRecording;

  /// No description provided for @voiceMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Voice message, {duration}'**
  String voiceMessageLabel(String duration);

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @couldNotPlay.
  ///
  /// In en, this message translates to:
  /// **'Could not play'**
  String get couldNotPlay;

  /// No description provided for @retryUpload.
  ///
  /// In en, this message translates to:
  /// **'Retry upload'**
  String get retryUpload;

  /// No description provided for @uploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading'**
  String get uploading;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @notInviteLink.
  ///
  /// In en, this message translates to:
  /// **'That is not an invite link.'**
  String get notInviteLink;

  /// No description provided for @signOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutTitle;

  /// No description provided for @signOutBody.
  ///
  /// In en, this message translates to:
  /// **'You will need your email and password to come back. Your chats stay in your account.'**
  String get signOutBody;

  /// No description provided for @archived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archived;

  /// No description provided for @chats.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get chats;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @joinWithLink.
  ///
  /// In en, this message translates to:
  /// **'Join with link'**
  String get joinWithLink;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get newChat;

  /// No description provided for @noChats.
  ///
  /// In en, this message translates to:
  /// **'No chats yet.\nFind someone by name or username to start one.'**
  String get noChats;

  /// No description provided for @startChat.
  ///
  /// In en, this message translates to:
  /// **'Start a chat'**
  String get startChat;

  /// No description provided for @archivedCount.
  ///
  /// In en, this message translates to:
  /// **'Archived ({count})'**
  String archivedCount(int count);

  /// No description provided for @groupCreated.
  ///
  /// In en, this message translates to:
  /// **'Group created'**
  String get groupCreated;

  /// No description provided for @sayHello.
  ///
  /// In en, this message translates to:
  /// **'Say hello 👋'**
  String get sayHello;

  /// No description provided for @unmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get unmute;

  /// No description provided for @muteMore.
  ///
  /// In en, this message translates to:
  /// **'Mute notifications…'**
  String get muteMore;

  /// No description provided for @markUnread.
  ///
  /// In en, this message translates to:
  /// **'Mark as unread'**
  String get markUnread;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @unarchive.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get unarchive;

  /// No description provided for @pasteInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Paste the invite link'**
  String get pasteInviteLink;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @muteNotifications.
  ///
  /// In en, this message translates to:
  /// **'Mute notifications'**
  String get muteNotifications;

  /// No description provided for @muteMentionNote.
  ///
  /// In en, this message translates to:
  /// **'You will still be notified when someone mentions you.'**
  String get muteMentionNote;

  /// No description provided for @tapToUnmute.
  ///
  /// In en, this message translates to:
  /// **'Tap to unmute'**
  String get tapToUnmute;

  /// No description provided for @newGroup.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get newGroup;

  /// No description provided for @typeToFind.
  ///
  /// In en, this message translates to:
  /// **'Or type at least 2 characters to find someone.'**
  String get typeToFind;

  /// No description provided for @peopleYouKnow.
  ///
  /// In en, this message translates to:
  /// **'People you know'**
  String get peopleYouKnow;

  /// No description provided for @typeTwoCharacters.
  ///
  /// In en, this message translates to:
  /// **'Type at least 2 characters.'**
  String get typeTwoCharacters;

  /// No description provided for @couldNotAdd.
  ///
  /// In en, this message translates to:
  /// **'Could not add: {names}'**
  String couldNotAdd(String names);

  /// No description provided for @addMembers.
  ///
  /// In en, this message translates to:
  /// **'Add members'**
  String get addMembers;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @addCount.
  ///
  /// In en, this message translates to:
  /// **'Add ({count})'**
  String addCount(int count);

  /// No description provided for @leaveCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave without creating the group?'**
  String get leaveCreateTitle;

  /// No description provided for @leaveCreateBody.
  ///
  /// In en, this message translates to:
  /// **'The name and the people you chose are not saved.'**
  String get leaveCreateBody;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @groupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get groupName;

  /// No description provided for @addMembersCount.
  ///
  /// In en, this message translates to:
  /// **'Add members ({count})'**
  String addMembersCount(int count);

  /// No description provided for @groupInfo.
  ///
  /// In en, this message translates to:
  /// **'Group info'**
  String get groupInfo;

  /// No description provided for @editGroupInfo.
  ///
  /// In en, this message translates to:
  /// **'Edit group info'**
  String get editGroupInfo;

  /// No description provided for @inviteViaLink.
  ///
  /// In en, this message translates to:
  /// **'Invite via link'**
  String get inviteViaLink;

  /// No description provided for @groupPermissions.
  ///
  /// In en, this message translates to:
  /// **'Group permissions'**
  String get groupPermissions;

  /// No description provided for @permissionSend.
  ///
  /// In en, this message translates to:
  /// **'Members can send messages'**
  String get permissionSend;

  /// No description provided for @permissionAdd.
  ///
  /// In en, this message translates to:
  /// **'Members can add members'**
  String get permissionAdd;

  /// No description provided for @permissionEdit.
  ///
  /// In en, this message translates to:
  /// **'Members can edit group info'**
  String get permissionEdit;

  /// No description provided for @leaveGroup.
  ///
  /// In en, this message translates to:
  /// **'Leave group'**
  String get leaveGroup;

  /// No description provided for @transferFirst.
  ///
  /// In en, this message translates to:
  /// **'Transfer ownership first'**
  String get transferFirst;

  /// No description provided for @transferFirstBody.
  ///
  /// In en, this message translates to:
  /// **'You own this group. Make another member the owner from the members list, then leave.'**
  String get transferFirstBody;

  /// No description provided for @onlyMemberBody.
  ///
  /// In en, this message translates to:
  /// **'You own this group and are its only member. Add someone and make them the owner to leave.'**
  String get onlyMemberBody;

  /// No description provided for @leaveGroupBody.
  ///
  /// In en, this message translates to:
  /// **'You will stop receiving messages from this group.'**
  String get leaveGroupBody;

  /// No description provided for @everyone.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get everyone;

  /// No description provided for @adminsOnly.
  ///
  /// In en, this message translates to:
  /// **'Admins only'**
  String get adminsOnly;

  /// No description provided for @nameYou.
  ///
  /// In en, this message translates to:
  /// **'{name} (You)'**
  String nameYou(String name);

  /// No description provided for @owner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get owner;

  /// No description provided for @admin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get admin;

  /// No description provided for @messageName.
  ///
  /// In en, this message translates to:
  /// **'Message {name}'**
  String messageName(String name);

  /// No description provided for @makeAdmin.
  ///
  /// In en, this message translates to:
  /// **'Make group admin'**
  String get makeAdmin;

  /// No description provided for @dismissAdmin.
  ///
  /// In en, this message translates to:
  /// **'Dismiss as admin'**
  String get dismissAdmin;

  /// No description provided for @makeOwner.
  ///
  /// In en, this message translates to:
  /// **'Make group owner'**
  String get makeOwner;

  /// No description provided for @makeOwnerTitle.
  ///
  /// In en, this message translates to:
  /// **'Make {name} the owner?'**
  String makeOwnerTitle(String name);

  /// No description provided for @makeOwnerBody.
  ///
  /// In en, this message translates to:
  /// **'You will become an admin. Only the new owner can undo this.'**
  String get makeOwnerBody;

  /// No description provided for @makeOwnerAction.
  ///
  /// In en, this message translates to:
  /// **'Make owner'**
  String get makeOwnerAction;

  /// No description provided for @removeFromGroup.
  ///
  /// In en, this message translates to:
  /// **'Remove from group'**
  String get removeFromGroup;

  /// No description provided for @removeTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String removeTitle(String name);

  /// No description provided for @removeBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will no longer see new messages in this group.'**
  String removeBody(String name);

  /// No description provided for @removeBodyLink.
  ///
  /// In en, this message translates to:
  /// **'{name} will no longer see new messages in this group. The invite link is replaced, so the old one cannot be used to come back.'**
  String removeBodyLink(String name);

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @descriptionOptional.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get descriptionOptional;

  /// No description provided for @choosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get choosePhoto;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get removePhoto;

  /// No description provided for @changeGroupPhoto.
  ///
  /// In en, this message translates to:
  /// **'Change group photo'**
  String get changeGroupPhoto;

  /// No description provided for @youCanAddUpTo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You can add 1 person.} other{You can add up to {count} people.}}'**
  String youCanAddUpTo(int count);

  /// No description provided for @removeName.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String removeName(String name);

  /// No description provided for @alreadyInGroup.
  ///
  /// In en, this message translates to:
  /// **'Already in the group'**
  String get alreadyInGroup;

  /// No description provided for @inviteNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Only people who may add members can share the link.'**
  String get inviteNotAllowed;

  /// No description provided for @inviteWarning.
  ///
  /// In en, this message translates to:
  /// **'Anyone signed in to Chat who has this link can join this group. Share it only with people you trust.'**
  String get inviteWarning;

  /// No description provided for @createInviteLink.
  ///
  /// In en, this message translates to:
  /// **'Create invite link'**
  String get createInviteLink;

  /// No description provided for @shareLink.
  ///
  /// In en, this message translates to:
  /// **'Share link'**
  String get shareLink;

  /// No description provided for @groupInvite.
  ///
  /// In en, this message translates to:
  /// **'Group invite'**
  String get groupInvite;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @resetLink.
  ///
  /// In en, this message translates to:
  /// **'Reset link'**
  String get resetLink;

  /// No description provided for @resetLinkNote.
  ///
  /// In en, this message translates to:
  /// **'The current link stops working.'**
  String get resetLinkNote;

  /// No description provided for @resetLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset invite link?'**
  String get resetLinkTitle;

  /// No description provided for @resetLinkBody.
  ///
  /// In en, this message translates to:
  /// **'People will no longer be able to join with the current link.'**
  String get resetLinkBody;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @turnOffLink.
  ///
  /// In en, this message translates to:
  /// **'Turn off link'**
  String get turnOffLink;

  /// No description provided for @turnOffLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off invite link?'**
  String get turnOffLinkTitle;

  /// No description provided for @turnOffLinkBody.
  ///
  /// In en, this message translates to:
  /// **'Nobody will be able to join with it.'**
  String get turnOffLinkBody;

  /// No description provided for @turnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get turnOff;

  /// No description provided for @inviteNotValid.
  ///
  /// In en, this message translates to:
  /// **'This invite link is not valid.'**
  String get inviteNotValid;

  /// No description provided for @joining.
  ///
  /// In en, this message translates to:
  /// **'Joining…'**
  String get joining;

  /// No description provided for @joinGroup.
  ///
  /// In en, this message translates to:
  /// **'Join group'**
  String get joinGroup;

  /// No description provided for @photoOf.
  ///
  /// In en, this message translates to:
  /// **'{name} photo'**
  String photoOf(String name);

  /// No description provided for @photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// No description provided for @reloadPhoto.
  ///
  /// In en, this message translates to:
  /// **'Reload photo'**
  String get reloadPhoto;

  /// No description provided for @couldNotOpenFile.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file.'**
  String get couldNotOpenFile;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not download the file. Check your connection and try again.'**
  String get downloadFailed;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get downloading;

  /// No description provided for @sendPhoto.
  ///
  /// In en, this message translates to:
  /// **'Send photo'**
  String get sendPhoto;

  /// No description provided for @photoOfCount.
  ///
  /// In en, this message translates to:
  /// **'Photo {index} of {count}'**
  String photoOfCount(int index, int count);

  /// No description provided for @addCaption.
  ///
  /// In en, this message translates to:
  /// **'Add a caption'**
  String get addCaption;

  /// No description provided for @captionFirst.
  ///
  /// In en, this message translates to:
  /// **'Caption (first photo)'**
  String get captionFirst;

  /// No description provided for @showOnline.
  ///
  /// In en, this message translates to:
  /// **'Show when I\'m online'**
  String get showOnline;

  /// No description provided for @showLastSeen.
  ///
  /// In en, this message translates to:
  /// **'Show my last seen'**
  String get showLastSeen;

  /// No description provided for @nobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody'**
  String get nobody;

  /// No description provided for @blockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get blockedTitle;

  /// No description provided for @privacyNote.
  ///
  /// In en, this message translates to:
  /// **'When hidden, other people cannot read this at all; the server rules refuse it. Typing indicators are shown only to members of the same chat.'**
  String get privacyNote;

  /// No description provided for @readReceipts.
  ///
  /// In en, this message translates to:
  /// **'Read receipts'**
  String get readReceipts;

  /// No description provided for @readReceiptsNote.
  ///
  /// In en, this message translates to:
  /// **'If turned off, people in direct chats won\'t see when you read their messages, and you won\'t see when they read yours. Group chats always send read receipts.'**
  String get readReceiptsNote;

  /// No description provided for @noBlocked.
  ///
  /// In en, this message translates to:
  /// **'You have not blocked anyone.'**
  String get noBlocked;

  /// No description provided for @contactInfo.
  ///
  /// In en, this message translates to:
  /// **'Contact info'**
  String get contactInfo;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'This account was deleted.'**
  String get accountDeleted;

  /// No description provided for @deletedAccount.
  ///
  /// In en, this message translates to:
  /// **'Deleted account'**
  String get deletedAccount;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @aboutHint.
  ///
  /// In en, this message translates to:
  /// **'Add a few words about yourself'**
  String get aboutHint;

  /// No description provided for @photoVisibility.
  ///
  /// In en, this message translates to:
  /// **'Your photo is visible to signed-in users, except people you blocked or who blocked you.'**
  String get photoVisibility;

  /// No description provided for @changeProfilePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change profile photo'**
  String get changeProfilePhoto;

  /// No description provided for @unblockName.
  ///
  /// In en, this message translates to:
  /// **'Unblock {name}'**
  String unblockName(String name);

  /// No description provided for @blockName.
  ///
  /// In en, this message translates to:
  /// **'Block {name}'**
  String blockName(String name);

  /// No description provided for @reportName.
  ///
  /// In en, this message translates to:
  /// **'Report {name}'**
  String reportName(String name);

  /// No description provided for @blockTitle.
  ///
  /// In en, this message translates to:
  /// **'Block {name}?'**
  String blockTitle(String name);

  /// No description provided for @blockBody.
  ///
  /// In en, this message translates to:
  /// **'Neither of you will be able to send messages in your direct chat, and they cannot start a new chat with you or add you to groups. In groups you share, their messages are collapsed for you and you get no notifications from them. They are not told.'**
  String get blockBody;

  /// No description provided for @nameBlocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is blocked.'**
  String nameBlocked(String name);

  /// No description provided for @nameUnblocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is unblocked.'**
  String nameUnblocked(String name);

  /// No description provided for @reportMessage.
  ///
  /// In en, this message translates to:
  /// **'Report message'**
  String get reportMessage;

  /// No description provided for @reportedAndBlocked.
  ///
  /// In en, this message translates to:
  /// **'Reported and blocked {name}.'**
  String reportedAndBlocked(String name);

  /// No description provided for @reportThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks, your report was sent.'**
  String get reportThanks;

  /// No description provided for @detailsOptional.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get detailsOptional;

  /// No description provided for @alsoBlock.
  ///
  /// In en, this message translates to:
  /// **'Also block this person'**
  String get alsoBlock;

  /// No description provided for @sendReport.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get sendReport;

  /// No description provided for @blockedMessage.
  ///
  /// In en, this message translates to:
  /// **'Message from someone you blocked'**
  String get blockedMessage;

  /// No description provided for @reasonSpam.
  ///
  /// In en, this message translates to:
  /// **'Spam'**
  String get reasonSpam;

  /// No description provided for @reasonHarassment.
  ///
  /// In en, this message translates to:
  /// **'Harassment or bullying'**
  String get reasonHarassment;

  /// No description provided for @reasonInappropriate.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate content'**
  String get reasonInappropriate;

  /// No description provided for @reasonImpersonation.
  ///
  /// In en, this message translates to:
  /// **'Pretending to be someone else'**
  String get reasonImpersonation;

  /// No description provided for @reasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reasonOther;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'Invalid email address.'**
  String get invalidEmail;

  /// No description provided for @wrongCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password.'**
  String get wrongCredentials;

  /// No description provided for @emailInUse.
  ///
  /// In en, this message translates to:
  /// **'This email is already registered.'**
  String get emailInUse;

  /// No description provided for @weakPassword.
  ///
  /// In en, this message translates to:
  /// **'Password is too weak (at least 6 characters).'**
  String get weakPassword;

  /// No description provided for @tooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again later.'**
  String get tooManyAttempts;

  /// No description provided for @noConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet.'**
  String get noConnection;

  /// No description provided for @usernameTaken.
  ///
  /// In en, this message translates to:
  /// **'That username is taken.'**
  String get usernameTaken;

  /// No description provided for @notAllowed.
  ///
  /// In en, this message translates to:
  /// **'You are not allowed to do that.'**
  String get notAllowed;

  /// No description provided for @inviteExpired.
  ///
  /// In en, this message translates to:
  /// **'This invite link is not valid any more.'**
  String get inviteExpired;

  /// No description provided for @mediaTooLarge.
  ///
  /// In en, this message translates to:
  /// **'That file is too large.'**
  String get mediaTooLarge;

  /// No description provided for @mediaUnsupported.
  ///
  /// In en, this message translates to:
  /// **'That file type is not supported.'**
  String get mediaUnsupported;

  /// No description provided for @mediaRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many uploads. Wait a minute.'**
  String get mediaRateLimited;

  /// No description provided for @mediaGone.
  ///
  /// In en, this message translates to:
  /// **'That file is no longer available.'**
  String get mediaGone;

  /// No description provided for @uploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Upload failed. Check your connection.'**
  String get uploadFailed;

  /// No description provided for @atLeastCharacters.
  ///
  /// In en, this message translates to:
  /// **'At least {count} characters.'**
  String atLeastCharacters(int count);

  /// No description provided for @atMostCharacters.
  ///
  /// In en, this message translates to:
  /// **'At most {count} characters.'**
  String atMostCharacters(int count);

  /// No description provided for @usernameCharacters.
  ///
  /// In en, this message translates to:
  /// **'Use English letters, digits and _ only.'**
  String get usernameCharacters;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get enterName;

  /// No description provided for @enterGroupName.
  ///
  /// In en, this message translates to:
  /// **'Enter a group name.'**
  String get enterGroupName;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'online'**
  String get online;

  /// No description provided for @lastSeenToday.
  ///
  /// In en, this message translates to:
  /// **'last seen today at {time}'**
  String lastSeenToday(String time);

  /// No description provided for @lastSeenYesterday.
  ///
  /// In en, this message translates to:
  /// **'last seen yesterday at {time}'**
  String lastSeenYesterday(String time);

  /// No description provided for @lastSeenDay.
  ///
  /// In en, this message translates to:
  /// **'last seen {day} at {time}'**
  String lastSeenDay(String day, String time);

  /// No description provided for @lastSeenDate.
  ///
  /// In en, this message translates to:
  /// **'last seen {date}'**
  String lastSeenDate(String date);

  /// No description provided for @typing.
  ///
  /// In en, this message translates to:
  /// **'typing…'**
  String get typing;

  /// No description provided for @nameTyping.
  ///
  /// In en, this message translates to:
  /// **'{name} is typing…'**
  String nameTyping(String name);

  /// No description provided for @namesTyping.
  ///
  /// In en, this message translates to:
  /// **'{first} and {second} are typing…'**
  String namesTyping(String first, String second);

  /// No description provided for @manyTyping.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} people are typing…}}'**
  String manyTyping(int count);

  /// No description provided for @muteEightHours.
  ///
  /// In en, this message translates to:
  /// **'8 hours'**
  String get muteEightHours;

  /// No description provided for @muteOneWeek.
  ///
  /// In en, this message translates to:
  /// **'1 week'**
  String get muteOneWeek;

  /// No description provided for @muteAlways.
  ///
  /// In en, this message translates to:
  /// **'Always'**
  String get muteAlways;

  /// No description provided for @muted.
  ///
  /// In en, this message translates to:
  /// **'Muted'**
  String get muted;

  /// No description provided for @mutedUntil.
  ///
  /// In en, this message translates to:
  /// **'Muted until {time}'**
  String mutedUntil(String time);

  /// No description provided for @edited.
  ///
  /// In en, this message translates to:
  /// **'edited'**
  String get edited;

  /// No description provided for @tapForGroupInfo.
  ///
  /// In en, this message translates to:
  /// **'tap for group info'**
  String get tapForGroupInfo;

  /// No description provided for @youPrefix.
  ///
  /// In en, this message translates to:
  /// **'You:'**
  String get youPrefix;

  /// No description provided for @someone.
  ///
  /// In en, this message translates to:
  /// **'someone'**
  String get someone;

  /// No description provided for @eventYouAdded.
  ///
  /// In en, this message translates to:
  /// **'You added {target}'**
  String eventYouAdded(String target);

  /// No description provided for @eventAdded.
  ///
  /// In en, this message translates to:
  /// **'{actor} added {target}'**
  String eventAdded(String actor, String target);

  /// No description provided for @eventAddedYou.
  ///
  /// In en, this message translates to:
  /// **'{actor} added you'**
  String eventAddedYou(String actor);

  /// No description provided for @eventYouJoined.
  ///
  /// In en, this message translates to:
  /// **'You joined via invite link'**
  String get eventYouJoined;

  /// No description provided for @eventJoined.
  ///
  /// In en, this message translates to:
  /// **'{actor} joined via invite link'**
  String eventJoined(String actor);

  /// No description provided for @eventYouLeft.
  ///
  /// In en, this message translates to:
  /// **'You left'**
  String get eventYouLeft;

  /// No description provided for @eventLeft.
  ///
  /// In en, this message translates to:
  /// **'{actor} left'**
  String eventLeft(String actor);

  /// No description provided for @eventYouRemoved.
  ///
  /// In en, this message translates to:
  /// **'You removed {target}'**
  String eventYouRemoved(String target);

  /// No description provided for @eventRemoved.
  ///
  /// In en, this message translates to:
  /// **'{actor} removed {target}'**
  String eventRemoved(String actor, String target);

  /// No description provided for @eventRemovedYou.
  ///
  /// In en, this message translates to:
  /// **'{actor} removed you'**
  String eventRemovedYou(String actor);

  /// No description provided for @eventYouPromoted.
  ///
  /// In en, this message translates to:
  /// **'You made {target} an admin'**
  String eventYouPromoted(String target);

  /// No description provided for @eventPromoted.
  ///
  /// In en, this message translates to:
  /// **'{actor} made {target} an admin'**
  String eventPromoted(String actor, String target);

  /// No description provided for @eventPromotedYou.
  ///
  /// In en, this message translates to:
  /// **'{actor} made you an admin'**
  String eventPromotedYou(String actor);

  /// No description provided for @eventYouDemoted.
  ///
  /// In en, this message translates to:
  /// **'You removed {target} as admin'**
  String eventYouDemoted(String target);

  /// No description provided for @eventDemoted.
  ///
  /// In en, this message translates to:
  /// **'{actor} removed {target} as admin'**
  String eventDemoted(String actor, String target);

  /// No description provided for @eventDemotedYou.
  ///
  /// In en, this message translates to:
  /// **'{actor} removed you as admin'**
  String eventDemotedYou(String actor);

  /// No description provided for @eventYouOwner.
  ///
  /// In en, this message translates to:
  /// **'You made {target} the group owner'**
  String eventYouOwner(String target);

  /// No description provided for @eventOwner.
  ///
  /// In en, this message translates to:
  /// **'{actor} made {target} the group owner'**
  String eventOwner(String actor, String target);

  /// No description provided for @eventOwnerYou.
  ///
  /// In en, this message translates to:
  /// **'{actor} made you the group owner'**
  String eventOwnerYou(String actor);

  /// No description provided for @eventYouRenamed.
  ///
  /// In en, this message translates to:
  /// **'You changed the group name to \"{name}\"'**
  String eventYouRenamed(String name);

  /// No description provided for @eventRenamed.
  ///
  /// In en, this message translates to:
  /// **'{actor} changed the group name to \"{name}\"'**
  String eventRenamed(String actor, String name);

  /// No description provided for @eventYouPhoto.
  ///
  /// In en, this message translates to:
  /// **'You changed the group photo'**
  String get eventYouPhoto;

  /// No description provided for @eventPhoto.
  ///
  /// In en, this message translates to:
  /// **'{actor} changed the group photo'**
  String eventPhoto(String actor);

  /// No description provided for @eventYouPhotoRemoved.
  ///
  /// In en, this message translates to:
  /// **'You removed the group photo'**
  String get eventYouPhotoRemoved;

  /// No description provided for @eventPhotoRemoved.
  ///
  /// In en, this message translates to:
  /// **'{actor} removed the group photo'**
  String eventPhotoRemoved(String actor);

  /// No description provided for @eventYouUpdated.
  ///
  /// In en, this message translates to:
  /// **'You updated the group'**
  String get eventYouUpdated;

  /// No description provided for @eventUpdated.
  ///
  /// In en, this message translates to:
  /// **'{actor} updated the group'**
  String eventUpdated(String actor);

  /// No description provided for @deletedMessage.
  ///
  /// In en, this message translates to:
  /// **'This message was deleted'**
  String get deletedMessage;

  /// No description provided for @voiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get voiceMessage;

  /// No description provided for @fileLabel.
  ///
  /// In en, this message translates to:
  /// **'FILE'**
  String get fileLabel;

  /// No description provided for @documentLabel.
  ///
  /// In en, this message translates to:
  /// **'Document {name}, {size}'**
  String documentLabel(String name, String size);

  /// No description provided for @membersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member} other{{count} members}}'**
  String membersCount(int count);

  /// No description provided for @peopleCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String peopleCount(int count);

  /// No description provided for @filesSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file was skipped: unsupported type.} other{{count} files were skipped: unsupported type.}}'**
  String filesSkipped(int count);

  /// No description provided for @photosTooLarge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo larger than 15 MB was not sent.} other{{count} photos larger than 15 MB were not sent.}}'**
  String photosTooLarge(int count);

  /// No description provided for @forwardedTo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Forwarded} other{Forwarded to {count} chats}}'**
  String forwardedTo(int count);

  /// No description provided for @forwardPartly.
  ///
  /// In en, this message translates to:
  /// **'Could not forward to {failed} of {total} chats.'**
  String forwardPartly(int failed, int total);

  /// No description provided for @reactionsLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reaction} other{{count} reactions}}: {list}. Show who reacted'**
  String reactionsLabel(int count, String list);

  /// No description provided for @leaveGroupTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave \"{name}\"?'**
  String leaveGroupTitle(String name);

  /// No description provided for @inviteMessage.
  ///
  /// In en, this message translates to:
  /// **'Join \"{name}\" on Chat: {link}'**
  String inviteMessage(String name, String link);

  /// No description provided for @noAppFor.
  ///
  /// In en, this message translates to:
  /// **'No app on this device can open {type} files.'**
  String noAppFor(String type);

  /// No description provided for @accuracyMetres.
  ///
  /// In en, this message translates to:
  /// **'±{distance} m'**
  String accuracyMetres(String distance);

  /// No description provided for @accuracyKilometres.
  ///
  /// In en, this message translates to:
  /// **'±{distance} km'**
  String accuracyKilometres(String distance);

  /// No description provided for @alreadyMemberOpen.
  ///
  /// In en, this message translates to:
  /// **'You\'re already in this group · Open'**
  String get alreadyMemberOpen;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @look.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get look;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Same as the phone'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Same as the phone'**
  String get languageSystem;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationContent.
  ///
  /// In en, this message translates to:
  /// **'What notifications show'**
  String get notificationContent;

  /// No description provided for @previewFull.
  ///
  /// In en, this message translates to:
  /// **'Name and message'**
  String get previewFull;

  /// No description provided for @previewSenderOnly.
  ///
  /// In en, this message translates to:
  /// **'Name only'**
  String get previewSenderOnly;

  /// No description provided for @previewGeneric.
  ///
  /// In en, this message translates to:
  /// **'Only that there is a new message'**
  String get previewGeneric;

  /// No description provided for @notificationContentNote.
  ///
  /// In en, this message translates to:
  /// **'Also applies to the lock screen. Kept in your account, so it is the same on all your phones.'**
  String get notificationContentNote;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @channelMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get channelMessages;

  /// No description provided for @channelMessagesNote.
  ///
  /// In en, this message translates to:
  /// **'New messages in private chats'**
  String get channelMessagesNote;

  /// No description provided for @channelGroups.
  ///
  /// In en, this message translates to:
  /// **'Group messages'**
  String get channelGroups;

  /// No description provided for @channelGroupsNote.
  ///
  /// In en, this message translates to:
  /// **'New messages in groups'**
  String get channelGroupsNote;

  /// No description provided for @channelMentions.
  ///
  /// In en, this message translates to:
  /// **'Mentions'**
  String get channelMentions;

  /// No description provided for @channelMentionsNote.
  ///
  /// In en, this message translates to:
  /// **'When someone mentions you'**
  String get channelMentionsNote;

  /// No description provided for @unreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unread message} other{{count} unread messages}}'**
  String unreadCount(int count);

  /// No description provided for @unreadMarked.
  ///
  /// In en, this message translates to:
  /// **'Marked as unread'**
  String get unreadMarked;

  /// No description provided for @pinnedChat.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get pinnedChat;

  /// No description provided for @draftPrefix.
  ///
  /// In en, this message translates to:
  /// **'Draft:'**
  String get draftPrefix;

  /// No description provided for @toNewest.
  ///
  /// In en, this message translates to:
  /// **'Go to the newest message'**
  String get toNewest;

  /// No description provided for @newMessages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new message} other{{count} new messages}}'**
  String newMessages(int count);

  /// No description provided for @mentionPeople.
  ///
  /// In en, this message translates to:
  /// **'People to mention'**
  String get mentionPeople;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
