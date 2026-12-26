// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get cancel => 'إلغاء';

  @override
  String get ok => 'حسنًا';

  @override
  String get save => 'حفظ';

  @override
  String get tryAgain => 'إعادة المحاولة';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get back => 'رجوع';

  @override
  String get more => 'المزيد';

  @override
  String get send => 'إرسال';

  @override
  String get delete => 'حذف';

  @override
  String get groupFallback => 'مجموعة';

  @override
  String get you => 'أنت';

  @override
  String get somethingWrong => 'حدث خطأ ما. حاول مرة أخرى.';

  @override
  String nobodyFoundFor(String query) {
    return 'لا توجد نتائج لـ \"$query\".';
  }

  @override
  String get searchPeopleHint => 'ابحث باسم المستخدم أو بالاسم';

  @override
  String get slowStart =>
      'تحميل حسابك يستغرق وقتًا أطول من المعتاد. تحقق من الاتصال.';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get enterEmailFirst => 'اكتب بريدك الإلكتروني أولًا.';

  @override
  String get resetEmailSent => 'أرسلنا إليك رسالة لإعادة تعيين كلمة المرور.';

  @override
  String get createAccountTitle => 'إنشاء حساب';

  @override
  String get welcomeBack => 'مرحبًا بعودتك';

  @override
  String get email => 'البريد الإلكتروني';

  @override
  String get enterValidEmail => 'اكتب بريدًا إلكترونيًا صحيحًا.';

  @override
  String get password => 'كلمة المرور';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String get passwordTooShort => '6 أحرف على الأقل.';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get signUp => 'إنشاء الحساب';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get haveAccount => 'لديك حساب؟ سجّل الدخول';

  @override
  String get newHere => 'ليس لديك حساب؟ أنشئ حسابًا';

  @override
  String get setUpProfile => 'إعداد ملفك الشخصي';

  @override
  String get setUpProfileBody =>
      'يصل إليك الآخرون باسم المستخدم. بريدك الإلكتروني لا يظهر لأحد.';

  @override
  String get displayName => 'الاسم الظاهر';

  @override
  String get enterYourName => 'اكتب اسمك.';

  @override
  String get username => 'اسم المستخدم';

  @override
  String get continueAction => 'متابعة';

  @override
  String get editTooLate => 'انتهت مدة تعديل هذه الرسالة.';

  @override
  String get messageNotSent => 'تعذّر إرسال هذه الرسالة.';

  @override
  String get gallery => 'المعرض';

  @override
  String get camera => 'الكاميرا';

  @override
  String get document => 'مستند';

  @override
  String get documentHint =>
      '‏PDF وWord وExcel وPowerPoint وZIP وTXT · حتى 50 MB';

  @override
  String get location => 'الموقع';

  @override
  String get locationHint => 'أرسل مكانك الآن مرة واحدة';

  @override
  String get couldNotOpenPhotos => 'تعذّر فتح الصور.';

  @override
  String get couldNotOpenFiles => 'تعذّر فتح الملفات.';

  @override
  String fileTypeRefused(String name) {
    return '$name: لا يمكن إرسال هذا النوع من الملفات.';
  }

  @override
  String fileTooLarge(String name) {
    return 'حجم $name أكبر من 50 MB.';
  }

  @override
  String get voiceTooLarge => 'حجم الرسالة الصوتية أكبر من 10 MB.';

  @override
  String get deleteForEveryoneTitle => 'حذف لدى الجميع؟';

  @override
  String get deleteForEveryoneBody =>
      'ستُحذف الرسالة وما فيها من صور أو تسجيلات أو ملفات لدى كل من في المحادثة. قد تبقى ظاهرة في الإشعارات التي وصلت إلى أجهزتهم.';

  @override
  String get deleteTooLate => 'انتهت مدة حذف هذه الرسالة لدى الجميع.';

  @override
  String get deleteFailed => 'تعذّر حذف الرسالة. حاول مرة أخرى.';

  @override
  String get reactionFailed => 'تعذّرت إضافة تفاعلك.';

  @override
  String get forwarding => 'جارٍ إعادة التوجيه…';

  @override
  String get forwardNotDelivered => 'تعذّر تسليم رسالة أُعيد توجيهها.';

  @override
  String get forwardFailed =>
      'تعذّرت إعادة التوجيه. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get messageNotFound => 'تعذّر العثور على هذه الرسالة.';

  @override
  String get pinsFailed => 'تعذّر تغيير الرسائل المثبتة.';

  @override
  String get pinReplacedOldest => 'تم التثبيت، وأُزيلت أقدم رسالة مثبتة.';

  @override
  String get reply => 'رد';

  @override
  String get copy => 'نسخ';

  @override
  String get forward => 'إعادة توجيه';

  @override
  String get star => 'تمييز بنجمة';

  @override
  String get unstar => 'إزالة النجمة';

  @override
  String get starFailed => 'تعذّر تغيير النجمة.';

  @override
  String get pin => 'تثبيت';

  @override
  String get unpin => 'إلغاء التثبيت';

  @override
  String get edit => 'تعديل';

  @override
  String get deleteForEveryone => 'حذف لدى الجميع';

  @override
  String get messageInfoAction => 'معلومات';

  @override
  String get deleteForMe => 'حذف لديّ';

  @override
  String get report => 'إبلاغ';

  @override
  String get searchMessages => 'البحث في الرسائل';

  @override
  String get block => 'حظر';

  @override
  String get unblock => 'إلغاء الحظر';

  @override
  String get noMessages => 'لا توجد رسائل بعد. ابدأ بالسلام 👋';

  @override
  String get groupUpdated => 'تم تحديث المجموعة';

  @override
  String youBlocked(String name) {
    return 'لقد حظرت $name.';
  }

  @override
  String get chatUnavailable => 'هذه المحادثة غير متاحة.';

  @override
  String get notMember => 'لم تعد عضوًا في هذه المجموعة.';

  @override
  String get onlyAdminsSend => 'المشرفون فقط يمكنهم إرسال الرسائل.';

  @override
  String get editMessage => 'تعديل الرسالة';

  @override
  String get cancelEdit => 'إلغاء التعديل';

  @override
  String get cancelReply => 'إلغاء الرد';

  @override
  String get attach => 'إرفاق';

  @override
  String get messageHint => 'رسالة';

  @override
  String get saveEdit => 'حفظ التعديل';

  @override
  String get recordVoice => 'تسجيل رسالة صوتية';

  @override
  String get forwardTo => 'إعادة توجيه إلى';

  @override
  String forwardLimitReached(int count) {
    return 'يمكنك اختيار $count محادثات كحد أقصى.';
  }

  @override
  String forwardLimit(int count) {
    return 'اختر حتى $count محادثات.';
  }

  @override
  String get noForwardTargets => 'لا توجد محادثات لإعادة التوجيه إليها.';

  @override
  String get chatsNotLoaded => 'تعذّر تحميل محادثاتك.';

  @override
  String sendToCount(int count) {
    return 'إرسال إلى $count';
  }

  @override
  String get deleteForMeTitle => 'حذف لديك فقط؟';

  @override
  String get deleteForMeBody =>
      'ستختفي من المحادثة لديك فقط، وسيظل الآخرون يرونها.';

  @override
  String get clearChat => 'مسح المحادثة';

  @override
  String get clearChatTitle => 'مسح هذه المحادثة؟';

  @override
  String get clearChatBody =>
      'ستختفي كل الرسائل الحالية لديك فقط، وسيظل الآخرون يرونها.';

  @override
  String get clear => 'مسح';

  @override
  String get chatCleared => 'تم مسح المحادثة.';

  @override
  String get findingLocation => 'جارٍ تحديد موقعك…';

  @override
  String get sendLocationQuestion => 'إرسال موقعك الحالي إلى هذه المحادثة؟';

  @override
  String accurateTo(String distance) {
    return 'الدقة $distance';
  }

  @override
  String get sendLocationNote =>
      'سيرى كل من في المحادثة هذه النقطة بالتحديد. تُرسل مرة واحدة ولا تُحدَّث بعد ذلك.';

  @override
  String get locationOff => 'خدمة الموقع متوقفة على هذا الجهاز.';

  @override
  String get openSettings => 'فتح الإعدادات';

  @override
  String get locationNeeded => 'اسمح بالوصول إلى الموقع لتشارك مكانك.';

  @override
  String get locationBlocked =>
      'الوصول إلى الموقع غير مسموح لهذا التطبيق. يمكنك السماح به من إعدادات التطبيق.';

  @override
  String get appSettings => 'إعدادات التطبيق';

  @override
  String get locationFailed =>
      'تعذّر تحديد موقعك. انتقل إلى مكان مفتوح وحاول مرة أخرى.';

  @override
  String get shareLocation => 'مشاركة الموقع';

  @override
  String locationLabel(String coordinates) {
    return 'الموقع $coordinates. فتح في الخرائط';
  }

  @override
  String get noMapsApp => 'لا يوجد تطبيق خرائط على هذا الجهاز.';

  @override
  String get openInMaps => 'فتح في الخرائط';

  @override
  String get forwarded => 'أُعيد توجيهها';

  @override
  String get starred => 'مميزة بنجمة';

  @override
  String get notSent => 'لم تُرسل';

  @override
  String get statusSending => 'جارٍ الإرسال';

  @override
  String get statusSent => 'أُرسلت';

  @override
  String get statusDelivered => 'وصلت';

  @override
  String get statusRead => 'قُرئت';

  @override
  String get show => 'إظهار';

  @override
  String get messageInfo => 'معلومات الرسالة';

  @override
  String get readBy => 'قرأها';

  @override
  String get deliveredTo => 'وصلت إلى';

  @override
  String get notDelivered => 'لم تصل بعد إلى';

  @override
  String get deliveredNote =>
      '«وصلت» تعني أن الرسالة وصلت إلى التطبيق عندهم وهو مفتوح.';

  @override
  String searchHelp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ابحث بكلمة كاملة أو ببدايتها، بـ $count حرفًا على الأقل.',
      few: 'ابحث بكلمة كاملة أو ببدايتها، بـ $count أحرف على الأقل.',
      two: 'ابحث بكلمة كاملة أو ببدايتها، بحرفين على الأقل.',
    );
    return '$_temp0';
  }

  @override
  String get noMessagesFound => 'لا توجد رسائل مطابقة.';

  @override
  String get pinnedMessage => 'رسالة مثبتة';

  @override
  String pinnedMessageOf(int index, int count) {
    return 'رسالة مثبتة $index من $count';
  }

  @override
  String pinnedLabel(String title, String preview) {
    return '$title: $preview. الانتقال إلى الرسالة';
  }

  @override
  String removeReaction(String emoji) {
    return 'إزالة التفاعل $emoji';
  }

  @override
  String reactWith(String emoji) {
    return 'التفاعل بـ $emoji';
  }

  @override
  String get moreReactions => 'تفاعلات أخرى';

  @override
  String get typeOneEmoji => 'اكتب رمزًا تعبيريًا واحدًا.';

  @override
  String get reactWithAny => 'التفاعل بأي رمز تعبيري';

  @override
  String get openEmojiKeyboard => 'افتح لوحة الرموز التعبيرية';

  @override
  String get react => 'تفاعل';

  @override
  String get tapToRemove => 'اضغط للإزالة';

  @override
  String get starredMessages => 'الرسائل المميزة بنجمة';

  @override
  String get noStarred =>
      'لا توجد رسائل مميزة. اضغط مطولًا على رسالة واختر «تمييز بنجمة» لتجدها هنا لاحقًا.';

  @override
  String get messageUnavailable => 'هذه الرسالة لم تعد متاحة.';

  @override
  String get allowMicrophone =>
      'اسمح بالوصول إلى الميكروفون لتسجيل الرسائل الصوتية.';

  @override
  String get recordingFailed => 'تعذّر بدء التسجيل.';

  @override
  String get recordingTooShort => 'التسجيل قصير جدًا.';

  @override
  String get recordingNotSaved => 'تعذّر حفظ التسجيل.';

  @override
  String get discardRecording => 'حذف التسجيل';

  @override
  String get recording => 'جارٍ التسجيل';

  @override
  String get sendVoice => 'إرسال الرسالة الصوتية';

  @override
  String get savingRecording => 'جارٍ حفظ التسجيل';

  @override
  String voiceMessageLabel(String duration) {
    return 'رسالة صوتية، $duration';
  }

  @override
  String get play => 'تشغيل';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get couldNotPlay => 'تعذّر التشغيل';

  @override
  String get retryUpload => 'إعادة محاولة الرفع';

  @override
  String get uploading => 'جارٍ الرفع';

  @override
  String get discard => 'تجاهل';

  @override
  String get notInviteLink => 'هذا ليس رابط دعوة.';

  @override
  String get signOutTitle => 'تسجيل الخروج؟';

  @override
  String get signOutBody =>
      'ستحتاج إلى بريدك وكلمة المرور للعودة. تبقى محادثاتك محفوظة في حسابك.';

  @override
  String get archived => 'المؤرشفة';

  @override
  String get chats => 'المحادثات';

  @override
  String get profile => 'الملف الشخصي';

  @override
  String get joinWithLink => 'الانضمام برابط';

  @override
  String get privacy => 'الخصوصية';

  @override
  String get newChat => 'محادثة جديدة';

  @override
  String get noChats =>
      'لا توجد محادثات بعد.\nابحث عن شخص بالاسم أو باسم المستخدم لتبدأ.';

  @override
  String get startChat => 'بدء محادثة';

  @override
  String archivedCount(int count) {
    return 'المؤرشفة ($count)';
  }

  @override
  String get groupCreated => 'أُنشئت المجموعة';

  @override
  String get sayHello => 'ابدأ بالسلام 👋';

  @override
  String get unmute => 'إلغاء الكتم';

  @override
  String get muteMore => 'كتم الإشعارات…';

  @override
  String get markUnread => 'تعليم كغير مقروءة';

  @override
  String get archive => 'أرشفة';

  @override
  String get unarchive => 'إلغاء الأرشفة';

  @override
  String get pasteInviteLink => 'الصق رابط الدعوة';

  @override
  String get open => 'فتح';

  @override
  String get muteNotifications => 'كتم الإشعارات';

  @override
  String get muteMentionNote => 'سيظل يصلك إشعار عندما يذكرك أحد.';

  @override
  String get tapToUnmute => 'اضغط لإلغاء الكتم';

  @override
  String get newGroup => 'مجموعة جديدة';

  @override
  String get typeToFind => 'أو اكتب حرفين على الأقل للبحث عن شخص.';

  @override
  String get peopleYouKnow => 'أشخاص تعرفهم';

  @override
  String get typeTwoCharacters => 'اكتب حرفين على الأقل.';

  @override
  String couldNotAdd(String names) {
    return 'تعذّرت إضافة: $names';
  }

  @override
  String get addMembers => 'إضافة أعضاء';

  @override
  String get add => 'إضافة';

  @override
  String addCount(int count) {
    return 'إضافة ($count)';
  }

  @override
  String get leaveCreateTitle => 'الخروج دون إنشاء المجموعة؟';

  @override
  String get leaveCreateBody => 'لن يُحفظ الاسم ولا الأشخاص الذين اخترتهم.';

  @override
  String get leave => 'مغادرة';

  @override
  String get create => 'إنشاء';

  @override
  String get groupName => 'اسم المجموعة';

  @override
  String addMembersCount(int count) {
    return 'إضافة أعضاء ($count)';
  }

  @override
  String get groupInfo => 'معلومات المجموعة';

  @override
  String get editGroupInfo => 'تعديل معلومات المجموعة';

  @override
  String get inviteViaLink => 'دعوة برابط';

  @override
  String get groupPermissions => 'صلاحيات المجموعة';

  @override
  String get permissionSend => 'يمكن للأعضاء إرسال الرسائل';

  @override
  String get permissionAdd => 'يمكن للأعضاء إضافة أعضاء';

  @override
  String get permissionEdit => 'يمكن للأعضاء تعديل معلومات المجموعة';

  @override
  String get leaveGroup => 'مغادرة المجموعة';

  @override
  String get transferFirst => 'انقل الملكية أولًا';

  @override
  String get transferFirstBody =>
      'أنت مالك هذه المجموعة. اجعل عضوًا آخر مالكًا من قائمة الأعضاء، ثم غادر.';

  @override
  String get onlyMemberBody =>
      'أنت مالك هذه المجموعة وعضوها الوحيد. أضف شخصًا واجعله المالك لتتمكن من المغادرة.';

  @override
  String get leaveGroupBody => 'لن تصلك رسائل هذه المجموعة بعد الآن.';

  @override
  String get everyone => 'الجميع';

  @override
  String get adminsOnly => 'المشرفون فقط';

  @override
  String nameYou(String name) {
    return '$name (أنت)';
  }

  @override
  String get owner => 'المالك';

  @override
  String get admin => 'مشرف';

  @override
  String messageName(String name) {
    return 'مراسلة $name';
  }

  @override
  String get makeAdmin => 'تعيين كمشرف';

  @override
  String get dismissAdmin => 'إلغاء الإشراف';

  @override
  String get makeOwner => 'نقل الملكية إليه';

  @override
  String makeOwnerTitle(String name) {
    return 'جعل $name مالك المجموعة؟';
  }

  @override
  String get makeOwnerBody =>
      'ستصبح مشرفًا. المالك الجديد وحده يمكنه التراجع عن ذلك.';

  @override
  String get makeOwnerAction => 'نقل الملكية';

  @override
  String get removeFromGroup => 'إزالة من المجموعة';

  @override
  String removeTitle(String name) {
    return 'إزالة $name؟';
  }

  @override
  String removeBody(String name) {
    return 'لن تظهر لـ $name الرسائل الجديدة في هذه المجموعة.';
  }

  @override
  String removeBodyLink(String name) {
    return 'لن تظهر لـ $name الرسائل الجديدة في هذه المجموعة. سيُستبدل رابط الدعوة حتى لا يصلح القديم للعودة.';
  }

  @override
  String get remove => 'إزالة';

  @override
  String get descriptionOptional => 'الوصف (اختياري)';

  @override
  String get choosePhoto => 'اختيار صورة';

  @override
  String get removePhoto => 'إزالة الصورة';

  @override
  String get changeGroupPhoto => 'تغيير صورة المجموعة';

  @override
  String youCanAddUpTo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يمكنك إضافة $count شخص كحد أقصى.',
      many: 'يمكنك إضافة $count شخصًا كحد أقصى.',
      few: 'يمكنك إضافة $count أشخاص كحد أقصى.',
      two: 'يمكنك إضافة شخصين كحد أقصى.',
      one: 'يمكنك إضافة شخص واحد فقط.',
    );
    return '$_temp0';
  }

  @override
  String removeName(String name) {
    return 'إزالة $name';
  }

  @override
  String get alreadyInGroup => 'موجود في المجموعة';

  @override
  String get inviteNotAllowed =>
      'مشاركة الرابط متاحة فقط لمن يحق له إضافة أعضاء.';

  @override
  String get inviteWarning =>
      'أي شخص لديه حساب في Chat وهذا الرابط يمكنه الانضمام إلى المجموعة. شاركه مع من تثق بهم فقط.';

  @override
  String get createInviteLink => 'إنشاء رابط دعوة';

  @override
  String get shareLink => 'مشاركة الرابط';

  @override
  String get groupInvite => 'دعوة إلى مجموعة';

  @override
  String get copyLink => 'نسخ الرابط';

  @override
  String get linkCopied => 'تم نسخ الرابط';

  @override
  String get resetLink => 'تغيير الرابط';

  @override
  String get resetLinkNote => 'لن يعمل الرابط الحالي بعد ذلك.';

  @override
  String get resetLinkTitle => 'تغيير رابط الدعوة؟';

  @override
  String get resetLinkBody => 'لن يتمكن أحد من الانضمام بالرابط الحالي.';

  @override
  String get reset => 'تغيير';

  @override
  String get turnOffLink => 'إيقاف الرابط';

  @override
  String get turnOffLinkTitle => 'إيقاف رابط الدعوة؟';

  @override
  String get turnOffLinkBody => 'لن يتمكن أحد من الانضمام به.';

  @override
  String get turnOff => 'إيقاف';

  @override
  String get inviteNotValid => 'رابط الدعوة هذا غير صالح.';

  @override
  String get joining => 'جارٍ الانضمام…';

  @override
  String get joinGroup => 'الانضمام إلى المجموعة';

  @override
  String photoOf(String name) {
    return 'صورة $name';
  }

  @override
  String get photo => 'صورة';

  @override
  String get reloadPhoto => 'إعادة تحميل الصورة';

  @override
  String get couldNotOpenFile => 'تعذّر فتح الملف.';

  @override
  String get downloadFailed =>
      'تعذّر تنزيل الملف. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get downloading => 'جارٍ التنزيل';

  @override
  String get sendPhoto => 'إرسال صورة';

  @override
  String photoOfCount(int index, int count) {
    return 'صورة $index من $count';
  }

  @override
  String get addCaption => 'أضف تعليقًا';

  @override
  String get captionFirst => 'تعليق (على الصورة الأولى)';

  @override
  String get showOnline => 'إظهار أنني متصل';

  @override
  String get showLastSeen => 'إظهار آخر ظهور لي';

  @override
  String get nobody => 'لا أحد';

  @override
  String get blockedTitle => 'المحظورون';

  @override
  String get privacyNote =>
      'عند الإخفاء لا يمكن لأحد قراءة هذه المعلومات إطلاقًا، فقواعد الخادم ترفض ذلك. مؤشر الكتابة يظهر فقط لأعضاء المحادثة نفسها.';

  @override
  String get readReceipts => 'مؤشرات القراءة';

  @override
  String get readReceiptsNote =>
      'عند إيقافها لن يعرف الآخرون في المحادثات الفردية متى قرأت رسائلهم، ولن تعرف متى قرؤوا رسائلك. مؤشرات القراءة تعمل دائمًا في المجموعات.';

  @override
  String get noBlocked => 'لم تحظر أحدًا.';

  @override
  String get contactInfo => 'معلومات جهة الاتصال';

  @override
  String get accountDeleted => 'حُذف هذا الحساب.';

  @override
  String get deletedAccount => 'حساب محذوف';

  @override
  String get about => 'نبذة';

  @override
  String get yourName => 'اسمك';

  @override
  String get name => 'الاسم';

  @override
  String get aboutHint => 'أضف كلمات قليلة عن نفسك';

  @override
  String get photoVisibility =>
      'تظهر صورتك لكل من لديه حساب، ما عدا من حظرتهم ومن حظروك.';

  @override
  String get changeProfilePhoto => 'تغيير الصورة الشخصية';

  @override
  String unblockName(String name) {
    return 'إلغاء حظر $name';
  }

  @override
  String blockName(String name) {
    return 'حظر $name';
  }

  @override
  String reportName(String name) {
    return 'الإبلاغ عن $name';
  }

  @override
  String blockTitle(String name) {
    return 'حظر $name؟';
  }

  @override
  String get blockBody =>
      'لن يتمكن أي منكما من إرسال رسائل في محادثتكما، ولن يمكنه بدء محادثة جديدة معك أو إضافتك إلى مجموعات. في المجموعات المشتركة ستُطوى رسائله لديك ولن تصلك إشعارات منه. ولن يعرف أنك حظرته.';

  @override
  String nameBlocked(String name) {
    return 'تم حظر $name.';
  }

  @override
  String nameUnblocked(String name) {
    return 'تم إلغاء حظر $name.';
  }

  @override
  String get reportMessage => 'الإبلاغ عن رسالة';

  @override
  String reportedAndBlocked(String name) {
    return 'تم الإبلاغ عن $name وحظره.';
  }

  @override
  String get reportThanks => 'شكرًا، وصلنا بلاغك.';

  @override
  String get detailsOptional => 'التفاصيل (اختياري)';

  @override
  String get alsoBlock => 'حظر هذا الشخص أيضًا';

  @override
  String get sendReport => 'إرسال البلاغ';

  @override
  String get blockedMessage => 'رسالة من شخص حظرته';

  @override
  String get reasonSpam => 'رسائل مزعجة';

  @override
  String get reasonHarassment => 'مضايقة أو تنمر';

  @override
  String get reasonInappropriate => 'محتوى غير لائق';

  @override
  String get reasonImpersonation => 'انتحال شخصية';

  @override
  String get reasonOther => 'سبب آخر';

  @override
  String get invalidEmail => 'عنوان البريد الإلكتروني غير صحيح.';

  @override
  String get wrongCredentials => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get emailInUse => 'هذا البريد مسجّل بالفعل.';

  @override
  String get weakPassword => 'كلمة المرور ضعيفة (6 أحرف على الأقل).';

  @override
  String get tooManyAttempts => 'محاولات كثيرة. حاول لاحقًا.';

  @override
  String get noConnection => 'لا يوجد اتصال. تحقق من الإنترنت.';

  @override
  String get usernameTaken => 'اسم المستخدم هذا محجوز.';

  @override
  String get notAllowed => 'ليس لديك صلاحية لفعل ذلك.';

  @override
  String get inviteExpired => 'رابط الدعوة هذا لم يعد صالحًا.';

  @override
  String get mediaTooLarge => 'هذا الملف كبير جدًا.';

  @override
  String get mediaUnsupported => 'هذا النوع من الملفات غير مدعوم.';

  @override
  String get mediaRateLimited => 'عمليات رفع كثيرة. انتظر دقيقة.';

  @override
  String get mediaGone => 'هذا الملف لم يعد متاحًا.';

  @override
  String get uploadFailed => 'فشل الرفع. تحقق من الاتصال.';

  @override
  String atLeastCharacters(int count) {
    return '$count أحرف على الأقل.';
  }

  @override
  String atMostCharacters(int count) {
    return '$count حرفًا كحد أقصى.';
  }

  @override
  String get usernameCharacters => 'استخدم الحروف الإنجليزية والأرقام و _ فقط.';

  @override
  String get enterName => 'اكتب اسمًا.';

  @override
  String get enterGroupName => 'اكتب اسم المجموعة.';

  @override
  String get today => 'اليوم';

  @override
  String get yesterday => 'أمس';

  @override
  String get online => 'متصل الآن';

  @override
  String lastSeenToday(String time) {
    return 'آخر ظهور اليوم $time';
  }

  @override
  String lastSeenYesterday(String time) {
    return 'آخر ظهور أمس $time';
  }

  @override
  String lastSeenDay(String day, String time) {
    return 'آخر ظهور $day $time';
  }

  @override
  String lastSeenDate(String date) {
    return 'آخر ظهور $date';
  }

  @override
  String get typing => 'يكتب الآن…';

  @override
  String nameTyping(String name) {
    return '$name يكتب الآن…';
  }

  @override
  String namesTyping(String first, String second) {
    return '$first و$second يكتبان الآن…';
  }

  @override
  String manyTyping(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخص يكتبون الآن…',
      many: '$count شخصًا يكتبون الآن…',
      few: '$count أشخاص يكتبون الآن…',
    );
    return '$_temp0';
  }

  @override
  String get muteEightHours => '8 ساعات';

  @override
  String get muteOneWeek => 'أسبوع';

  @override
  String get muteAlways => 'دائمًا';

  @override
  String get muted => 'الإشعارات مكتومة';

  @override
  String mutedUntil(String time) {
    return 'الإشعارات مكتومة حتى $time';
  }

  @override
  String get edited => 'معدّلة';

  @override
  String get tapForGroupInfo => 'اضغط لمعلومات المجموعة';

  @override
  String get youPrefix => 'أنت:';

  @override
  String get someone => 'شخص ما';

  @override
  String eventYouAdded(String target) {
    return 'أضفت $target';
  }

  @override
  String eventAdded(String actor, String target) {
    return 'تمت إضافة $target بواسطة $actor';
  }

  @override
  String eventAddedYou(String actor) {
    return 'أضافك $actor';
  }

  @override
  String get eventYouJoined => 'انضممت برابط الدعوة';

  @override
  String eventJoined(String actor) {
    return 'انضم $actor برابط الدعوة';
  }

  @override
  String get eventYouLeft => 'غادرت المجموعة';

  @override
  String eventLeft(String actor) {
    return 'غادر $actor المجموعة';
  }

  @override
  String eventYouRemoved(String target) {
    return 'أزلت $target';
  }

  @override
  String eventRemoved(String actor, String target) {
    return 'تمت إزالة $target بواسطة $actor';
  }

  @override
  String eventRemovedYou(String actor) {
    return 'أزالك $actor';
  }

  @override
  String eventYouPromoted(String target) {
    return 'عيّنت $target مشرفًا';
  }

  @override
  String eventPromoted(String actor, String target) {
    return 'تم تعيين $target مشرفًا بواسطة $actor';
  }

  @override
  String eventPromotedYou(String actor) {
    return 'عيّنك $actor مشرفًا';
  }

  @override
  String eventYouDemoted(String target) {
    return 'ألغيت إشراف $target';
  }

  @override
  String eventDemoted(String actor, String target) {
    return 'ألغى $actor إشراف $target';
  }

  @override
  String eventDemotedYou(String actor) {
    return 'ألغى $actor إشرافك';
  }

  @override
  String eventYouOwner(String target) {
    return 'نقلت ملكية المجموعة إلى $target';
  }

  @override
  String eventOwner(String actor, String target) {
    return 'نقل $actor ملكية المجموعة إلى $target';
  }

  @override
  String eventOwnerYou(String actor) {
    return 'نقل $actor ملكية المجموعة إليك';
  }

  @override
  String eventYouRenamed(String name) {
    return 'غيّرت اسم المجموعة إلى \"$name\"';
  }

  @override
  String eventRenamed(String actor, String name) {
    return 'غيّر $actor اسم المجموعة إلى \"$name\"';
  }

  @override
  String get eventYouPhoto => 'غيّرت صورة المجموعة';

  @override
  String eventPhoto(String actor) {
    return 'غيّر $actor صورة المجموعة';
  }

  @override
  String get eventYouPhotoRemoved => 'أزلت صورة المجموعة';

  @override
  String eventPhotoRemoved(String actor) {
    return 'أزال $actor صورة المجموعة';
  }

  @override
  String get eventYouUpdated => 'حدّثت المجموعة';

  @override
  String eventUpdated(String actor) {
    return 'حدّث $actor المجموعة';
  }

  @override
  String get deletedMessage => 'حُذفت هذه الرسالة';

  @override
  String get voiceMessage => 'رسالة صوتية';

  @override
  String get fileLabel => 'ملف';

  @override
  String documentLabel(String name, String size) {
    return 'مستند $name، $size';
  }

  @override
  String membersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عضو',
      many: '$count عضوًا',
      few: '$count أعضاء',
      two: 'عضوان',
      one: 'عضو واحد',
    );
    return '$_temp0';
  }

  @override
  String peopleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخص',
      many: '$count شخصًا',
      few: '$count أشخاص',
      two: 'شخصان',
      one: 'شخص واحد',
    );
    return '$_temp0';
  }

  @override
  String filesSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم تخطي $count ملف لأن نوعها غير مدعوم.',
      many: 'تم تخطي $count ملفًا لأن نوعها غير مدعوم.',
      few: 'تم تخطي $count ملفات لأن نوعها غير مدعوم.',
      two: 'تم تخطي ملفين لأن نوعهما غير مدعوم.',
      one: 'تم تخطي ملف واحد لأن نوعه غير مدعوم.',
    );
    return '$_temp0';
  }

  @override
  String photosTooLarge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تعذّر إرسال $count صورة لأن حجمها أكبر من 15 MB.',
      many: 'تعذّر إرسال $count صورة لأن حجمها أكبر من 15 MB.',
      few: 'تعذّر إرسال $count صور لأن حجمها أكبر من 15 MB.',
      two: 'تعذّر إرسال صورتين لأن حجمهما أكبر من 15 MB.',
      one: 'تعذّر إرسال صورة واحدة لأن حجمها أكبر من 15 MB.',
    );
    return '$_temp0';
  }

  @override
  String forwardedTo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تمت إعادة التوجيه إلى $count محادثة',
      many: 'تمت إعادة التوجيه إلى $count محادثة',
      few: 'تمت إعادة التوجيه إلى $count محادثات',
      two: 'تمت إعادة التوجيه إلى محادثتين',
      one: 'تمت إعادة التوجيه',
    );
    return '$_temp0';
  }

  @override
  String forwardPartly(int failed, int total) {
    return 'تعذّرت إعادة التوجيه إلى بعض المحادثات ($failed من $total).';
  }

  @override
  String reactionsLabel(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تفاعل',
      many: '$count تفاعلًا',
      few: '$count تفاعلات',
      two: 'تفاعلان',
      one: 'تفاعل واحد',
    );
    return '$_temp0: $list. عرض من تفاعل';
  }

  @override
  String leaveGroupTitle(String name) {
    return 'مغادرة \"$name\"؟';
  }

  @override
  String inviteMessage(String name, String link) {
    return 'انضم إلى \"$name\" على Chat: $link';
  }

  @override
  String noAppFor(String type) {
    return 'لا يوجد تطبيق على هذا الجهاز يفتح ملفات $type.';
  }

  @override
  String accuracyMetres(String distance) {
    return '±$distance م';
  }

  @override
  String accuracyKilometres(String distance) {
    return '±$distance كم';
  }

  @override
  String get alreadyMemberOpen => 'أنت في هذه المجموعة بالفعل · فتح';

  @override
  String get settings => 'الإعدادات';

  @override
  String get look => 'المظهر';

  @override
  String get theme => 'الوضع';

  @override
  String get themeSystem => 'حسب إعداد الهاتف';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get language => 'اللغة';

  @override
  String get languageSystem => 'لغة الهاتف';

  @override
  String get notifications => 'الإشعارات';

  @override
  String get notificationContent => 'ما يظهر في الإشعارات';

  @override
  String get previewFull => 'الاسم والرسالة';

  @override
  String get previewSenderOnly => 'الاسم فقط';

  @override
  String get previewGeneric => 'مجرد وجود رسالة جديدة';

  @override
  String get notificationContentNote =>
      'ينطبق أيضًا على شاشة القفل. يُحفظ في حسابك، فيكون نفسه على كل هواتفك.';

  @override
  String get account => 'الحساب';

  @override
  String get channelMessages => 'الرسائل';

  @override
  String get channelMessagesNote => 'رسائل جديدة في المحادثات الخاصة';

  @override
  String get channelGroups => 'رسائل المجموعات';

  @override
  String get channelGroupsNote => 'رسائل جديدة في المجموعات';

  @override
  String get channelMentions => 'الإشارات إليك';

  @override
  String get channelMentionsNote => 'عندما يذكرك أحد';

  @override
  String unreadCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count رسالة غير مقروءة',
      many: '$count رسالة غير مقروءة',
      few: '$count رسائل غير مقروءة',
      two: 'رسالتان غير مقروءتين',
      one: 'رسالة واحدة غير مقروءة',
    );
    return '$_temp0';
  }

  @override
  String get unreadMarked => 'محددة كغير مقروءة';

  @override
  String get pinnedChat => 'مثبتة';

  @override
  String get draftPrefix => 'مسودة:';

  @override
  String get toNewest => 'الانتقال إلى أحدث رسالة';

  @override
  String newMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count رسالة جديدة',
      many: '$count رسالة جديدة',
      few: '$count رسائل جديدة',
      two: 'رسالتان جديدتان',
      one: 'رسالة جديدة',
    );
    return '$_temp0';
  }

  @override
  String get mentionPeople => 'أشخاص يمكنك ذكرهم';
}
