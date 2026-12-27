import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_id.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('id'),
  ];

  /// No description provided for @appName.
  ///
  /// In ar, this message translates to:
  /// **'تبتل'**
  String get appName;

  /// No description provided for @drawerSearch.
  ///
  /// In ar, this message translates to:
  /// **'البحث المتقدم'**
  String get drawerSearch;

  /// No description provided for @drawerSearchSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بحث في الآيات والموضوعات'**
  String get drawerSearchSubtitle;

  /// No description provided for @drawerIndex.
  ///
  /// In ar, this message translates to:
  /// **'الفهرس'**
  String get drawerIndex;

  /// No description provided for @drawerIndexSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'السور والأجزاء'**
  String get drawerIndexSubtitle;

  /// No description provided for @drawerBookmarks.
  ///
  /// In ar, this message translates to:
  /// **'العلامات المرجعية'**
  String get drawerBookmarks;

  /// No description provided for @drawerBookmarksSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الآيات المحفوظة'**
  String get drawerBookmarksSubtitle;

  /// No description provided for @drawerTafsir.
  ///
  /// In ar, this message translates to:
  /// **'التفسير الكامل'**
  String get drawerTafsir;

  /// No description provided for @drawerTafsirSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تفسير لجميع الآيات والسور'**
  String get drawerTafsirSubtitle;

  /// No description provided for @drawerTranslation.
  ///
  /// In ar, this message translates to:
  /// **'الترجمة'**
  String get drawerTranslation;

  /// No description provided for @drawerTranslationSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ترجمة لمعاني القرآن'**
  String get drawerTranslationSubtitle;

  /// No description provided for @drawerAudioManager.
  ///
  /// In ar, this message translates to:
  /// **'مدير الصوتيات'**
  String get drawerAudioManager;

  /// No description provided for @drawerAudioManagerSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تحميل وإدارة التلاوات'**
  String get drawerAudioManagerSubtitle;

  /// No description provided for @drawerLanguage.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get drawerLanguage;

  /// No description provided for @drawerLanguageSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'العربية / English / Indonesia'**
  String get drawerLanguageSubtitle;

  /// No description provided for @drawerThemeAndLanguage.
  ///
  /// In ar, this message translates to:
  /// **'المظهر واللغة'**
  String get drawerThemeAndLanguage;

  /// No description provided for @drawerThemeAndLanguageSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تخصيص المصحف والوضع الداكن • العربية / English / Indonesia'**
  String get drawerThemeAndLanguageSubtitle;

  /// No description provided for @themeAndLanguageTitle.
  ///
  /// In ar, this message translates to:
  /// **'المظهر واللغة'**
  String get themeAndLanguageTitle;

  /// No description provided for @menuTafsir.
  ///
  /// In ar, this message translates to:
  /// **'التفسير'**
  String get menuTafsir;

  /// No description provided for @menuTafsirTitle.
  ///
  /// In ar, this message translates to:
  /// **'التفسير'**
  String get menuTafsirTitle;

  /// No description provided for @menuTranslation.
  ///
  /// In ar, this message translates to:
  /// **'الترجمة'**
  String get menuTranslation;

  /// No description provided for @menuWordMeanings.
  ///
  /// In ar, this message translates to:
  /// **'معاني الكلمات'**
  String get menuWordMeanings;

  /// No description provided for @wordMeaningsTitle.
  ///
  /// In ar, this message translates to:
  /// **'معاني الكلمات'**
  String get wordMeaningsTitle;

  /// No description provided for @wordMeaningsEmptyState.
  ///
  /// In ar, this message translates to:
  /// **'جميع مفردات الآية الكريمة واضحة وجلية المعنى'**
  String get wordMeaningsEmptyState;

  /// No description provided for @wordMeaningsPronunciation.
  ///
  /// In ar, this message translates to:
  /// **'النطق الصوتي'**
  String get wordMeaningsPronunciation;

  /// No description provided for @wordMeaningsTranslation.
  ///
  /// In ar, this message translates to:
  /// **'المعنى'**
  String get wordMeaningsTranslation;

  /// No description provided for @menuListen.
  ///
  /// In ar, this message translates to:
  /// **'الاستماع للآيات'**
  String get menuListen;

  /// No description provided for @menuListenOnce.
  ///
  /// In ar, this message translates to:
  /// **'الاستماع لهذه الآية فقط'**
  String get menuListenOnce;

  /// No description provided for @menuGoToVerse.
  ///
  /// In ar, this message translates to:
  /// **'انتقال التلاوة لهذه الآية'**
  String get menuGoToVerse;

  /// No description provided for @menuBookmarkAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة علامة مرجعية'**
  String get menuBookmarkAdd;

  /// No description provided for @menuBookmarkRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة العلامة المرجعية'**
  String get menuBookmarkRemove;

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retry;

  /// No description provided for @noBookmarks.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد علامات مرجعية'**
  String get noBookmarks;

  /// No description provided for @noBookmarksHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على أي آية لإضافتها كعلامة مرجعية'**
  String get noBookmarksHint;

  /// No description provided for @noResults.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على نتائج'**
  String get noResults;

  /// No description provided for @searchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن آية، سورة، جزء، أو صفحة...'**
  String get searchHint;

  /// No description provided for @searchBy.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن طريق'**
  String get searchBy;

  /// No description provided for @searchByHint.
  ///
  /// In ar, this message translates to:
  /// **'النص القرآني • اسم السورة أو رقمها\nرقم الصفحة • رقم الجزء'**
  String get searchByHint;

  /// No description provided for @pagePrefix.
  ///
  /// In ar, this message translates to:
  /// **'صفحة'**
  String get pagePrefix;

  /// No description provided for @surahPrefix.
  ///
  /// In ar, this message translates to:
  /// **'سورة'**
  String get surahPrefix;

  /// No description provided for @juzPrefix.
  ///
  /// In ar, this message translates to:
  /// **'الجزء'**
  String get juzPrefix;

  /// No description provided for @ayahPrefix.
  ///
  /// In ar, this message translates to:
  /// **'الآية'**
  String get ayahPrefix;

  /// No description provided for @audioSpeed.
  ///
  /// In ar, this message translates to:
  /// **'سرعة التلاوة'**
  String get audioSpeed;

  /// No description provided for @themeCream.
  ///
  /// In ar, this message translates to:
  /// **'كريمي'**
  String get themeCream;

  /// No description provided for @themeWhite.
  ///
  /// In ar, this message translates to:
  /// **'أبيض'**
  String get themeWhite;

  /// No description provided for @themeMint.
  ///
  /// In ar, this message translates to:
  /// **'نعناعي'**
  String get themeMint;

  /// No description provided for @themeIceBlue.
  ///
  /// In ar, this message translates to:
  /// **'أزرق ثلجي'**
  String get themeIceBlue;

  /// No description provided for @themeParchment.
  ///
  /// In ar, this message translates to:
  /// **'عتيق'**
  String get themeParchment;

  /// No description provided for @themeRoseGold.
  ///
  /// In ar, this message translates to:
  /// **'روز جولد'**
  String get themeRoseGold;

  /// No description provided for @themeSlate.
  ///
  /// In ar, this message translates to:
  /// **'رخامي'**
  String get themeSlate;

  /// No description provided for @themeOlive.
  ///
  /// In ar, this message translates to:
  /// **'زيتوني'**
  String get themeOlive;

  /// No description provided for @themeEmerald.
  ///
  /// In ar, this message translates to:
  /// **'زمردي'**
  String get themeEmerald;

  /// No description provided for @themeSapphire.
  ///
  /// In ar, this message translates to:
  /// **'كحلي'**
  String get themeSapphire;

  /// No description provided for @themeBurgundy.
  ///
  /// In ar, this message translates to:
  /// **'عنابي'**
  String get themeBurgundy;

  /// No description provided for @themeDark.
  ///
  /// In ar, this message translates to:
  /// **'ليلي'**
  String get themeDark;

  /// No description provided for @themeScrollDirection.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه التمرير'**
  String get themeScrollDirection;

  /// No description provided for @themeScrollHorizontal.
  ///
  /// In ar, this message translates to:
  /// **'أفقي'**
  String get themeScrollHorizontal;

  /// No description provided for @themeScrollVertical.
  ///
  /// In ar, this message translates to:
  /// **'رأسي'**
  String get themeScrollVertical;

  /// No description provided for @hifzEnableMode.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل اختبار الحفظ'**
  String get hifzEnableMode;

  /// No description provided for @hifzDisableMode.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف اختبار الحفظ'**
  String get hifzDisableMode;

  /// No description provided for @hifzMaskFull.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء الآيات'**
  String get hifzMaskFull;

  /// No description provided for @hifzMaskWord.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء الكلمات'**
  String get hifzMaskWord;

  /// No description provided for @audioTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get audioTypeLabel;

  /// No description provided for @audioReciterLabel.
  ///
  /// In ar, this message translates to:
  /// **'القارئ'**
  String get audioReciterLabel;

  /// No description provided for @audioRepeatLabel.
  ///
  /// In ar, this message translates to:
  /// **'تكرار الآية'**
  String get audioRepeatLabel;

  /// No description provided for @audioRepeatContinuous.
  ///
  /// In ar, this message translates to:
  /// **'تكرار مستمر للآية'**
  String get audioRepeatContinuous;

  /// No description provided for @audioRepeatNone.
  ///
  /// In ar, this message translates to:
  /// **'بدون تكرار (استمرار)'**
  String get audioRepeatNone;

  /// No description provided for @audioRepeatTwice.
  ///
  /// In ar, this message translates to:
  /// **'تكرار مرتين'**
  String get audioRepeatTwice;

  /// No description provided for @audioRepeatThrice.
  ///
  /// In ar, this message translates to:
  /// **'تكرار ثلاث مرات'**
  String get audioRepeatThrice;

  /// No description provided for @audioStartListening.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ الاستماع'**
  String get audioStartListening;

  /// No description provided for @audioSaveSettings.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الإعدادات'**
  String get audioSaveSettings;

  /// No description provided for @audioSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات الاستماع'**
  String get audioSettingsTitle;

  /// No description provided for @audioDownloadAll.
  ///
  /// In ar, this message translates to:
  /// **'تحميل المصحف كامل'**
  String get audioDownloadAll;

  /// No description provided for @audioAllDownloaded.
  ///
  /// In ar, this message translates to:
  /// **'تم تحميل المصحف كامل'**
  String get audioAllDownloaded;

  /// No description provided for @audioManagerTitle.
  ///
  /// In ar, this message translates to:
  /// **'مدير الصوتيات'**
  String get audioManagerTitle;

  /// No description provided for @timerStop.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف المؤقت'**
  String get timerStop;

  /// No description provided for @timerMinutes5.
  ///
  /// In ar, this message translates to:
  /// **'5 دقائق'**
  String get timerMinutes5;

  /// No description provided for @timerMinutes10.
  ///
  /// In ar, this message translates to:
  /// **'10 دقائق'**
  String get timerMinutes10;

  /// No description provided for @timerMinutes15.
  ///
  /// In ar, this message translates to:
  /// **'15 دقيقة'**
  String get timerMinutes15;

  /// No description provided for @timerMinutes30.
  ///
  /// In ar, this message translates to:
  /// **'30 دقيقة'**
  String get timerMinutes30;

  /// No description provided for @timerMinutes60.
  ///
  /// In ar, this message translates to:
  /// **'60 دقيقة'**
  String get timerMinutes60;

  /// No description provided for @indexSurahsTab.
  ///
  /// In ar, this message translates to:
  /// **'السور'**
  String get indexSurahsTab;

  /// No description provided for @indexJuzsTab.
  ///
  /// In ar, this message translates to:
  /// **'الأجزاء'**
  String get indexJuzsTab;

  /// No description provided for @downloadingTafsir.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحميل التفسير... {percent}%'**
  String downloadingTafsir(int percent);

  /// No description provided for @downloadingTafsirBackground.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحميل باقي تفسير {tafsirName} في الخلفية...'**
  String downloadingTafsirBackground(String tafsirName);

  /// No description provided for @tafsirNotAvailableLocally.
  ///
  /// In ar, this message translates to:
  /// **'تفسير هذه الآية غير متوفر محليًا'**
  String get tafsirNotAvailableLocally;

  /// No description provided for @tafsirPartialDownloadHint.
  ///
  /// In ar, this message translates to:
  /// **'تم تحميل {percent}% من التفسير. هل ترغب في استكمال التحميل؟'**
  String tafsirPartialDownloadHint(int percent);

  /// No description provided for @continueDownload.
  ///
  /// In ar, this message translates to:
  /// **'استكمال التحميل'**
  String get continueDownload;

  /// No description provided for @noLocalData.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد بيانات في قاعدة البيانات المحلية'**
  String get noLocalData;

  /// No description provided for @noLocalTranslation.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد ترجمة في قاعدة البيانات المحلية'**
  String get noLocalTranslation;

  /// No description provided for @noTafsirAvailable.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد تفسير متاح'**
  String get noTafsirAvailable;

  /// No description provided for @indexLoadError.
  ///
  /// In ar, this message translates to:
  /// **'فشل تحميل الفهرس'**
  String get indexLoadError;

  /// No description provided for @downloadFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل التحميل: {name}'**
  String downloadFailed(String name);

  /// No description provided for @downloadFailedInternet.
  ///
  /// In ar, this message translates to:
  /// **'فشل تنزيل التفسير. يرجى التحقق من اتصالك بالإنترنت.'**
  String get downloadFailedInternet;

  /// No description provided for @downloadFailedServer.
  ///
  /// In ar, this message translates to:
  /// **'تعذر جلب المحتوى من الخادم. يرجى المحاولة مرة أخرى لاحقًا.'**
  String get downloadFailedServer;

  /// No description provided for @fullTafsirTitle.
  ///
  /// In ar, this message translates to:
  /// **'التفسير الكامل'**
  String get fullTafsirTitle;

  /// No description provided for @translationTitle.
  ///
  /// In ar, this message translates to:
  /// **'الترجمة'**
  String get translationTitle;

  /// No description provided for @bookmarksTitle.
  ///
  /// In ar, this message translates to:
  /// **'العلامات المرجعية'**
  String get bookmarksTitle;

  /// No description provided for @indexTitle.
  ///
  /// In ar, this message translates to:
  /// **'الفهرس'**
  String get indexTitle;

  /// No description provided for @surahBookmarkTitle.
  ///
  /// In ar, this message translates to:
  /// **'سورة {name}'**
  String surahBookmarkTitle(String name);

  /// No description provided for @verseBookmarkSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الآية {ayah}  •  صفحة {page}'**
  String verseBookmarkSubtitle(String ayah, String page);

  /// No description provided for @goToPageTitle.
  ///
  /// In ar, this message translates to:
  /// **'الذهاب للصفحة {num}'**
  String goToPageTitle(int num);

  /// No description provided for @goToJuzTitle.
  ///
  /// In ar, this message translates to:
  /// **'الذهاب للجزء {name} ({num}) — صفحة {page}'**
  String goToJuzTitle(String name, int num, int page);

  /// No description provided for @goToSurahTitle.
  ///
  /// In ar, this message translates to:
  /// **'الذهاب لسورة {name} ({num}) — صفحة {page}'**
  String goToSurahTitle(String name, int num, int page);

  /// No description provided for @outOfRange.
  ///
  /// In ar, this message translates to:
  /// **'الرقم {num} خارج النطاق المتاح'**
  String outOfRange(String num);

  /// No description provided for @surahListItem.
  ///
  /// In ar, this message translates to:
  /// **'سورة {name}'**
  String surahListItem(String name);

  /// No description provided for @juzListItem.
  ///
  /// In ar, this message translates to:
  /// **'الجزء {name}'**
  String juzListItem(String name);

  /// No description provided for @pageListItem.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {page}'**
  String pageListItem(String page);

  /// No description provided for @surahAndAyah.
  ///
  /// In ar, this message translates to:
  /// **'سورة {surah} - آية {ayah}'**
  String surahAndAyah(String surah, String ayah);

  /// No description provided for @languageArabic.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// No description provided for @languageEnglish.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageIndonesian.
  ///
  /// In ar, this message translates to:
  /// **'الإندونيسية'**
  String get languageIndonesian;

  /// No description provided for @languagePickerTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر اللغة'**
  String get languagePickerTitle;

  /// No description provided for @themeAppearanceTitle.
  ///
  /// In ar, this message translates to:
  /// **'المظهر'**
  String get themeAppearanceTitle;

  /// No description provided for @themeAppearanceSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تخصيص ألوان المصحف والوضع الليلي'**
  String get themeAppearanceSubtitle;

  /// No description provided for @themeDarkMode.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الليلي'**
  String get themeDarkMode;

  /// No description provided for @themeMushafColor.
  ///
  /// In ar, this message translates to:
  /// **'لون المصحف'**
  String get themeMushafColor;

  /// No description provided for @timerCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء المؤقت'**
  String get timerCancelled;

  /// No description provided for @audioErrorFileNotFound.
  ///
  /// In ar, this message translates to:
  /// **'الملف الصوتي غير متوفر.'**
  String get audioErrorFileNotFound;

  /// No description provided for @audioErrorNoInternet.
  ///
  /// In ar, this message translates to:
  /// **'هذه الآيات غير محملة مسبقًا وتتطلب اتصالًا بالإنترنت لتشغيلها.'**
  String get audioErrorNoInternet;

  /// No description provided for @audioErrorPlayback.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ أثناء تشغيل التلاوة.'**
  String get audioErrorPlayback;

  /// No description provided for @audioErrorPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ أثناء تشغيل القائمة.'**
  String get audioErrorPlaylist;

  /// No description provided for @audioVerseTimingsUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'خاصية تتبع وتظليل الآيات غير متاحة لهذه السورة مع هذا القارئ'**
  String get audioVerseTimingsUnavailable;

  /// No description provided for @sleepTimerStopped.
  ///
  /// In ar, this message translates to:
  /// **'سيتم إيقاف التلاوة بعد {minutes, plural, =1{دقيقة} =2{دقيقتين} few{{minutes} دقائق} other{{minutes} دقيقة}}'**
  String sleepTimerStopped(int minutes);

  /// No description provided for @ok.
  ///
  /// In ar, this message translates to:
  /// **'حسنًا'**
  String get ok;

  /// No description provided for @tafsirAlMuyassar.
  ///
  /// In ar, this message translates to:
  /// **'الميسر'**
  String get tafsirAlMuyassar;

  /// No description provided for @tafsirIbnKathir.
  ///
  /// In ar, this message translates to:
  /// **'ابن كثير'**
  String get tafsirIbnKathir;

  /// No description provided for @tafsirAlSaadi.
  ///
  /// In ar, this message translates to:
  /// **'السعدي'**
  String get tafsirAlSaadi;

  /// No description provided for @tafsirAlTabari.
  ///
  /// In ar, this message translates to:
  /// **'الطبري'**
  String get tafsirAlTabari;

  /// No description provided for @tafsirAlQurtubi.
  ///
  /// In ar, this message translates to:
  /// **'القرطبي'**
  String get tafsirAlQurtubi;

  /// No description provided for @tafsirAlWaseet.
  ///
  /// In ar, this message translates to:
  /// **'الوسيط'**
  String get tafsirAlWaseet;

  /// No description provided for @tafsirAlBaghawi.
  ///
  /// In ar, this message translates to:
  /// **'البغوي'**
  String get tafsirAlBaghawi;

  /// No description provided for @notificationChannelRecitations.
  ///
  /// In ar, this message translates to:
  /// **'تلاوات القرآن'**
  String get notificationChannelRecitations;

  /// No description provided for @tafsirEnIbnKathir.
  ///
  /// In ar, this message translates to:
  /// **'ابن كثير (مختصر)'**
  String get tafsirEnIbnKathir;

  /// No description provided for @tafsirEnAsSaadi.
  ///
  /// In ar, this message translates to:
  /// **'السعدي'**
  String get tafsirEnAsSaadi;

  /// No description provided for @tafsirEnMaarif.
  ///
  /// In ar, this message translates to:
  /// **'معارف القرآن'**
  String get tafsirEnMaarif;

  /// No description provided for @tafsirEnTazkirul.
  ///
  /// In ar, this message translates to:
  /// **'تذكير القرآن'**
  String get tafsirEnTazkirul;

  /// No description provided for @menuShareCard.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الآيات'**
  String get menuShareCard;

  /// No description provided for @verseCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الآيات'**
  String get verseCardTitle;

  /// No description provided for @verseCardTitleImage.
  ///
  /// In ar, this message translates to:
  /// **'تصميم بطاقة الآية'**
  String get verseCardTitleImage;

  /// No description provided for @verseCardTitleText.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة النص'**
  String get verseCardTitleText;

  /// No description provided for @verseCardTitleFullPage.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة صفحة المصحف'**
  String get verseCardTitleFullPage;

  /// No description provided for @verseCardShareImage.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة البطاقة'**
  String get verseCardShareImage;

  /// No description provided for @verseCardSaveImage.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الصورة'**
  String get verseCardSaveImage;

  /// No description provided for @verseCardShareText.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة النص'**
  String get verseCardShareText;

  /// No description provided for @verseCardCopyText.
  ///
  /// In ar, this message translates to:
  /// **'نسخ النص'**
  String get verseCardCopyText;

  /// No description provided for @verseCardCopiedSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ النص بنجاح'**
  String get verseCardCopiedSuccess;

  /// No description provided for @verseCardFormatLabel.
  ///
  /// In ar, this message translates to:
  /// **'نوع المشاركة'**
  String get verseCardFormatLabel;

  /// No description provided for @verseCardFormatVideo.
  ///
  /// In ar, this message translates to:
  /// **'مقطع فيديو'**
  String get verseCardFormatVideo;

  /// No description provided for @verseCardFormatImage.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة الآيات'**
  String get verseCardFormatImage;

  /// No description provided for @verseCardFormatText.
  ///
  /// In ar, this message translates to:
  /// **'نص قرآني'**
  String get verseCardFormatText;

  /// No description provided for @verseCardFormatFullPage.
  ///
  /// In ar, this message translates to:
  /// **'صفحة كاملة'**
  String get verseCardFormatFullPage;

  /// No description provided for @verseCardShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة البطاقة'**
  String get verseCardShare;

  /// No description provided for @verseCardSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الصورة'**
  String get verseCardSave;

  /// No description provided for @verseCardSavedSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الصورة بنجاح'**
  String get verseCardSavedSuccess;

  /// No description provided for @verseCardIncludeTafsir.
  ///
  /// In ar, this message translates to:
  /// **'إظهار التفسير الميسر'**
  String get verseCardIncludeTafsir;

  /// No description provided for @verseCardIncludeTranslation.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الترجمة الإنجليزية'**
  String get verseCardIncludeTranslation;

  /// No description provided for @verseCardTafsirBadge.
  ///
  /// In ar, this message translates to:
  /// **'التفسير الميسر'**
  String get verseCardTafsirBadge;

  /// No description provided for @verseCardTranslationBadge.
  ///
  /// In ar, this message translates to:
  /// **'الترجمة الإنجليزية'**
  String get verseCardTranslationBadge;

  /// No description provided for @verseCardIncludeBranding.
  ///
  /// In ar, this message translates to:
  /// **'شعار التطبيق'**
  String get verseCardIncludeBranding;

  /// No description provided for @verseCardVerseRange.
  ///
  /// In ar, this message translates to:
  /// **'نطاق الآيات'**
  String get verseCardVerseRange;

  /// No description provided for @verseCardStartAyah.
  ///
  /// In ar, this message translates to:
  /// **'اختر آية البداية'**
  String get verseCardStartAyah;

  /// No description provided for @verseCardEndAyah.
  ///
  /// In ar, this message translates to:
  /// **'اختر آية النهاية'**
  String get verseCardEndAyah;

  /// No description provided for @topicSectionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأقسام والموضوعات القرآنية'**
  String get topicSectionsTitle;

  /// No description provided for @topicSupplications.
  ///
  /// In ar, this message translates to:
  /// **'أدعية القرآن'**
  String get topicSupplications;

  /// No description provided for @topicTaqwa.
  ///
  /// In ar, this message translates to:
  /// **'التقوى والإحسان'**
  String get topicTaqwa;

  /// No description provided for @topicPatience.
  ///
  /// In ar, this message translates to:
  /// **'الصبر والفرج'**
  String get topicPatience;

  /// No description provided for @topicMercy.
  ///
  /// In ar, this message translates to:
  /// **'التبشير والرحمة'**
  String get topicMercy;

  /// No description provided for @topicWarning.
  ///
  /// In ar, this message translates to:
  /// **'الإنذار والوعيد'**
  String get topicWarning;

  /// No description provided for @topicProphets.
  ///
  /// In ar, this message translates to:
  /// **'قصص الأنبياء'**
  String get topicProphets;

  /// No description provided for @topicMorals.
  ///
  /// In ar, this message translates to:
  /// **'الأخلاق والمعاملات'**
  String get topicMorals;

  /// No description provided for @topicCreation.
  ///
  /// In ar, this message translates to:
  /// **'التفكر والخلق'**
  String get topicCreation;

  /// No description provided for @videoStudioTitle.
  ///
  /// In ar, this message translates to:
  /// **'صانع مقاطع القرآن'**
  String get videoStudioTitle;

  /// No description provided for @videoStudioSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تصميم وتصدير مقاطع التلاوات بجودة عالية'**
  String get videoStudioSubtitle;

  /// No description provided for @videoStudioSurahVerses.
  ///
  /// In ar, this message translates to:
  /// **'سورة {surahName} ({startAyah} - {endAyah})'**
  String videoStudioSurahVerses(String surahName, int startAyah, int endAyah);

  /// No description provided for @videoStudioThemeAndBg.
  ///
  /// In ar, this message translates to:
  /// **'المظهر والخلفية'**
  String get videoStudioThemeAndBg;

  /// No description provided for @videoStudioDimensions.
  ///
  /// In ar, this message translates to:
  /// **'أبعاد ومقاس الفيديو'**
  String get videoStudioDimensions;

  /// No description provided for @videoStudioVerseRange.
  ///
  /// In ar, this message translates to:
  /// **'نطاق الآيات'**
  String get videoStudioVerseRange;

  /// No description provided for @videoStudioFromAyah.
  ///
  /// In ar, this message translates to:
  /// **'من آية: {ayah}'**
  String videoStudioFromAyah(int ayah);

  /// No description provided for @videoStudioToAyah.
  ///
  /// In ar, this message translates to:
  /// **'إلى آية: {ayah}'**
  String videoStudioToAyah(int ayah);

  /// No description provided for @videoStudioReciter.
  ///
  /// In ar, this message translates to:
  /// **'القارئ والتلاوة'**
  String get videoStudioReciter;

  /// No description provided for @videoStudioQuality.
  ///
  /// In ar, this message translates to:
  /// **'دقة وجودة الفيديو'**
  String get videoStudioQuality;

  /// No description provided for @videoStudioDisplayOptions.
  ///
  /// In ar, this message translates to:
  /// **'خيارات العرض'**
  String get videoStudioDisplayOptions;

  /// No description provided for @videoStudioShowSurahBadge.
  ///
  /// In ar, this message translates to:
  /// **'إظهار اسم السورة'**
  String get videoStudioShowSurahBadge;

  /// No description provided for @videoStudioShowReciterName.
  ///
  /// In ar, this message translates to:
  /// **'إظهار اسم القارئ'**
  String get videoStudioShowReciterName;

  /// No description provided for @videoStudioShowCardFrame.
  ///
  /// In ar, this message translates to:
  /// **'إظهار إطار البطاقة (البرواز)'**
  String get videoStudioShowCardFrame;

  /// No description provided for @videoStudioShowTafsir.
  ///
  /// In ar, this message translates to:
  /// **'إظهار التفسير الميسر'**
  String get videoStudioShowTafsir;

  /// No description provided for @videoStudioShowTranslation.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الترجمة الإنجليزية'**
  String get videoStudioShowTranslation;

  /// No description provided for @videoStudioShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الفيديو'**
  String get videoStudioShare;

  /// No description provided for @videoStudioSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الفيديو'**
  String get videoStudioSave;

  /// No description provided for @videoStudioFullscreenPreview.
  ///
  /// In ar, this message translates to:
  /// **'معاينة بملء الشاشة'**
  String get videoStudioFullscreenPreview;

  /// No description provided for @videoStudioProgressTitle.
  ///
  /// In ar, this message translates to:
  /// **'جاري إعداد مقطع الفيديو'**
  String get videoStudioProgressTitle;

  /// No description provided for @videoStudioProgressCompleted.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء مقطع الفيديو بنجاح'**
  String get videoStudioProgressCompleted;

  /// No description provided for @videoStudioProgressFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر إعداد مقطع الفيديو'**
  String get videoStudioProgressFailed;

  /// No description provided for @videoStudioCancelExport.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الإعداد'**
  String get videoStudioCancelExport;

  /// No description provided for @videoStudioClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get videoStudioClose;

  /// No description provided for @videoStudioAyahOf.
  ///
  /// In ar, this message translates to:
  /// **'الآية {current} من {total}'**
  String videoStudioAyahOf(int current, int total);

  /// No description provided for @videoStudioAyahOfSurah.
  ///
  /// In ar, this message translates to:
  /// **'الآية {current} من {total} (سورة {surahName})'**
  String videoStudioAyahOfSurah(int current, int total, String surahName);

  /// No description provided for @videoStudioSavedSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ مقطع الفيديو في معرض الهاتف بنجاح'**
  String get videoStudioSavedSuccess;

  /// No description provided for @videoStudioSavedError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ الفيديو في المعرض'**
  String get videoStudioSavedError;

  /// No description provided for @videoStudioAudioLoadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل التلاوة الصوتية للقارئ المحدد'**
  String get videoStudioAudioLoadError;

  /// No description provided for @videoStudioShareCaption.
  ///
  /// In ar, this message translates to:
  /// **'تلاوة عطرة من تطبيق تبتل'**
  String get videoStudioShareCaption;

  /// No description provided for @videoStudioChooseReciter.
  ///
  /// In ar, this message translates to:
  /// **'اختر القارئ'**
  String get videoStudioChooseReciter;

  /// No description provided for @videoStudioAllReciters.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get videoStudioAllReciters;

  /// No description provided for @videoStudioViewAll.
  ///
  /// In ar, this message translates to:
  /// **'عرض الكل'**
  String get videoStudioViewAll;

  /// No description provided for @videoThemeCream.
  ///
  /// In ar, this message translates to:
  /// **'كريمي'**
  String get videoThemeCream;

  /// No description provided for @videoThemeWhite.
  ///
  /// In ar, this message translates to:
  /// **'أبيض'**
  String get videoThemeWhite;

  /// No description provided for @videoThemeVintage.
  ///
  /// In ar, this message translates to:
  /// **'عتيق'**
  String get videoThemeVintage;

  /// No description provided for @videoThemeRoseGold.
  ///
  /// In ar, this message translates to:
  /// **'روز جولد'**
  String get videoThemeRoseGold;

  /// No description provided for @videoThemeEmerald.
  ///
  /// In ar, this message translates to:
  /// **'زمردي'**
  String get videoThemeEmerald;

  /// No description provided for @videoThemeMidnight.
  ///
  /// In ar, this message translates to:
  /// **'كحلي ليلي'**
  String get videoThemeMidnight;

  /// No description provided for @videoThemeRoyalDark.
  ///
  /// In ar, this message translates to:
  /// **'ملكي داكن'**
  String get videoThemeRoyalDark;

  /// No description provided for @videoRatioStory.
  ///
  /// In ar, this message translates to:
  /// **'قصة (9:16)'**
  String get videoRatioStory;

  /// No description provided for @videoRatioSquare.
  ///
  /// In ar, this message translates to:
  /// **'مربع (1:1)'**
  String get videoRatioSquare;

  /// No description provided for @videoRatioLandscape.
  ///
  /// In ar, this message translates to:
  /// **'عرضي (16:9)'**
  String get videoRatioLandscape;

  /// No description provided for @videoQuality1080p.
  ///
  /// In ar, this message translates to:
  /// **'عالية (1080p)'**
  String get videoQuality1080p;

  /// No description provided for @videoQuality720p.
  ///
  /// In ar, this message translates to:
  /// **'سريعة (720p)'**
  String get videoQuality720p;

  /// No description provided for @videoQualityFast.
  ///
  /// In ar, this message translates to:
  /// **'سريعة'**
  String get videoQualityFast;

  /// No description provided for @videoQualityHigh.
  ///
  /// In ar, this message translates to:
  /// **'عالية الدقة'**
  String get videoQualityHigh;

  /// No description provided for @videoStudioDisplayMode.
  ///
  /// In ar, this message translates to:
  /// **'نمط عرض النصوص'**
  String get videoStudioDisplayMode;

  /// No description provided for @videoDisplayModeLineByLine.
  ///
  /// In ar, this message translates to:
  /// **'سطر بسطر'**
  String get videoDisplayModeLineByLine;

  /// No description provided for @videoDisplayModeStaticFull.
  ///
  /// In ar, this message translates to:
  /// **'الآية كاملة'**
  String get videoDisplayModeStaticFull;

  /// No description provided for @videoBgCustomVideo.
  ///
  /// In ar, this message translates to:
  /// **'فيديو مخصص'**
  String get videoBgCustomVideo;

  /// No description provided for @videoBgChooseVideoGallery.
  ///
  /// In ar, this message translates to:
  /// **'اختيار من المعرض'**
  String get videoBgChooseVideoGallery;

  /// No description provided for @videoBgChooseVideoGallerySub.
  ///
  /// In ar, this message translates to:
  /// **'اختر مقطع فيديو من جهازك ليكون خلفية متحركة'**
  String get videoBgChooseVideoGallerySub;

  /// No description provided for @videoBgVideoUrl.
  ///
  /// In ar, this message translates to:
  /// **'رابط فيديو مباشر'**
  String get videoBgVideoUrl;

  /// No description provided for @videoBgVideoUrlSub.
  ///
  /// In ar, this message translates to:
  /// **'ضع رابط مقطع فيديو مباشر من الإنترنت (MP4)'**
  String get videoBgVideoUrlSub;

  /// No description provided for @videoBgRemoveVideo.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الفيديو المخصص'**
  String get videoBgRemoveVideo;

  /// No description provided for @videoBgCustomVideoActive.
  ///
  /// In ar, this message translates to:
  /// **'فيديو مخصص نشط'**
  String get videoBgCustomVideoActive;

  /// No description provided for @videoBgLoadingVideo.
  ///
  /// In ar, this message translates to:
  /// **'جاري معالجة مقطع الفيديو...'**
  String get videoBgLoadingVideo;

  /// No description provided for @videoBgInvalidVideoUrl.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال رابط فيديو صالح (MP4)'**
  String get videoBgInvalidVideoUrl;

  /// No description provided for @videoBgCardDesign.
  ///
  /// In ar, this message translates to:
  /// **'تصميم البطاقة'**
  String get videoBgCardDesign;

  /// No description provided for @videoBgCustomPhoto.
  ///
  /// In ar, this message translates to:
  /// **'صورة مخصصة'**
  String get videoBgCustomPhoto;

  /// No description provided for @videoBgChangeVideo.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الفيديو'**
  String get videoBgChangeVideo;

  /// No description provided for @videoStudioDownloadVideo.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل الفيديو'**
  String get videoStudioDownloadVideo;

  /// No description provided for @videoStudioDownloadedSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تنزيل مقطع الفيديو بنجاح'**
  String get videoStudioDownloadedSuccess;

  /// No description provided for @videoStudioDownloadedError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تنزيل مقطع الفيديو'**
  String get videoStudioDownloadedError;

  /// No description provided for @videoStudioAudioWaveform.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الموجة الصوتية'**
  String get videoStudioAudioWaveform;

  /// No description provided for @videoStudioReplayFromStart.
  ///
  /// In ar, this message translates to:
  /// **'إعادة من البداية'**
  String get videoStudioReplayFromStart;

  /// No description provided for @videoStudioShowSurahBadgeAndAyah.
  ///
  /// In ar, this message translates to:
  /// **'إظهار اسم السورة ورقم الآية'**
  String get videoStudioShowSurahBadgeAndAyah;

  /// No description provided for @videoStudioThemeAndColors.
  ///
  /// In ar, this message translates to:
  /// **'المظهر والألوان'**
  String get videoStudioThemeAndColors;

  /// No description provided for @videoStudioBackgroundDimming.
  ///
  /// In ar, this message translates to:
  /// **'تعتيم الخلفية'**
  String get videoStudioBackgroundDimming;

  /// No description provided for @videoStudioCustomPhotoActive.
  ///
  /// In ar, this message translates to:
  /// **'صورة مخصصة نشطة'**
  String get videoStudioCustomPhotoActive;

  /// No description provided for @videoStudioCustomPhotoTitle.
  ///
  /// In ar, this message translates to:
  /// **'خلفية مخصصة'**
  String get videoStudioCustomPhotoTitle;

  /// No description provided for @videoStudioChooseImageGallery.
  ///
  /// In ar, this message translates to:
  /// **'اختيار من المعرض'**
  String get videoStudioChooseImageGallery;

  /// No description provided for @videoStudioChooseImageGallerySub.
  ///
  /// In ar, this message translates to:
  /// **'اختر أي صورة من جهازك لتكون خلفية'**
  String get videoStudioChooseImageGallerySub;

  /// No description provided for @videoStudioImageUrl.
  ///
  /// In ar, this message translates to:
  /// **'رابط صورة مباشر'**
  String get videoStudioImageUrl;

  /// No description provided for @videoStudioImageUrlSub.
  ///
  /// In ar, this message translates to:
  /// **'ضع رابط صورة مباشرة من الإنترنت'**
  String get videoStudioImageUrlSub;

  /// No description provided for @videoStudioApplyImage.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق الصورة'**
  String get videoStudioApplyImage;

  /// No description provided for @videoStudioApplyVideo.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق الفيديو'**
  String get videoStudioApplyVideo;

  /// No description provided for @videoStudioRemoveCustomImage.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الصورة المخصصة'**
  String get videoStudioRemoveCustomImage;

  /// No description provided for @videoStudioLoadingImage.
  ///
  /// In ar, this message translates to:
  /// **'جاري معالجة الصورة...'**
  String get videoStudioLoadingImage;

  /// No description provided for @videoStudioEnterImageUrl.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال رابط الصورة'**
  String get videoStudioEnterImageUrl;

  /// No description provided for @videoStudioEnterVideoUrl.
  ///
  /// In ar, this message translates to:
  /// **'يرجى إدخال رابط الفيديو'**
  String get videoStudioEnterVideoUrl;

  /// No description provided for @videoStudioFailedToLoadImage.
  ///
  /// In ar, this message translates to:
  /// **'فشل تحميل الصورة من الرابط'**
  String get videoStudioFailedToLoadImage;

  /// No description provided for @videoStudioFailedToLoadVideo.
  ///
  /// In ar, this message translates to:
  /// **'فشل تحميل الفيديو من الرابط'**
  String get videoStudioFailedToLoadVideo;

  /// No description provided for @videoStudioPickImageError.
  ///
  /// In ar, this message translates to:
  /// **'خطأ أثناء اختيار الصورة: {error}'**
  String videoStudioPickImageError(String error);

  /// No description provided for @videoStudioPickVideoError.
  ///
  /// In ar, this message translates to:
  /// **'خطأ أثناء اختيار الفيديو: {error}'**
  String videoStudioPickVideoError(String error);

  /// No description provided for @verseCardShareError.
  ///
  /// In ar, this message translates to:
  /// **'خطأ أثناء المشاركة: {error}'**
  String verseCardShareError(String error);

  /// No description provided for @verseCardSaveError.
  ///
  /// In ar, this message translates to:
  /// **'خطأ أثناء حفظ الصورة: {error}'**
  String verseCardSaveError(String error);

  /// No description provided for @verseCardImageDownloadedSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تنزيل الصورة بنجاح'**
  String get verseCardImageDownloadedSuccess;

  /// No description provided for @verseCardImageDownloadedError.
  ///
  /// In ar, this message translates to:
  /// **'خطأ أثناء تنزيل الصورة'**
  String get verseCardImageDownloadedError;

  /// No description provided for @verseCardImageSavedGallerySuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الصورة في المعرض بنجاح'**
  String get verseCardImageSavedGallerySuccess;

  /// No description provided for @verseCardImageSavedGalleryError.
  ///
  /// In ar, this message translates to:
  /// **'خطأ أثناء حفظ الصورة'**
  String get verseCardImageSavedGalleryError;

  /// No description provided for @verseCardCapturePageError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر التقاط صورة الصفحة'**
  String get verseCardCapturePageError;

  /// No description provided for @verseCardRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get verseCardRetry;

  /// No description provided for @videoStudioReciterCategoryMurattal.
  ///
  /// In ar, this message translates to:
  /// **'مرتل'**
  String get videoStudioReciterCategoryMurattal;

  /// No description provided for @videoStudioReciterCategoryMujawwad.
  ///
  /// In ar, this message translates to:
  /// **'مجود'**
  String get videoStudioReciterCategoryMujawwad;

  /// No description provided for @verseCardThemeWhite.
  ///
  /// In ar, this message translates to:
  /// **'أبيض'**
  String get verseCardThemeWhite;

  /// No description provided for @verseCardThemeParchment.
  ///
  /// In ar, this message translates to:
  /// **'عتيق'**
  String get verseCardThemeParchment;

  /// No description provided for @verseCardThemeRoseGold.
  ///
  /// In ar, this message translates to:
  /// **'روز جولد'**
  String get verseCardThemeRoseGold;

  /// No description provided for @verseCardThemeMint.
  ///
  /// In ar, this message translates to:
  /// **'نعناعي'**
  String get verseCardThemeMint;

  /// No description provided for @verseCardThemeOlive.
  ///
  /// In ar, this message translates to:
  /// **'زيتوني'**
  String get verseCardThemeOlive;

  /// No description provided for @verseCardThemeIceBlue.
  ///
  /// In ar, this message translates to:
  /// **'ثلجي'**
  String get verseCardThemeIceBlue;

  /// No description provided for @verseCardThemeSlate.
  ///
  /// In ar, this message translates to:
  /// **'رخامي'**
  String get verseCardThemeSlate;

  /// No description provided for @verseCardThemeEmerald.
  ///
  /// In ar, this message translates to:
  /// **'زمردي'**
  String get verseCardThemeEmerald;

  /// No description provided for @verseCardThemeBurgundy.
  ///
  /// In ar, this message translates to:
  /// **'عنابي'**
  String get verseCardThemeBurgundy;

  /// No description provided for @verseCardThemeDark.
  ///
  /// In ar, this message translates to:
  /// **'ليلي'**
  String get verseCardThemeDark;

  /// No description provided for @verseCardThemeCream.
  ///
  /// In ar, this message translates to:
  /// **'كريمي'**
  String get verseCardThemeCream;

  /// No description provided for @videoExportErrorConnection.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الاتصال بخادم تصدير الفيديو. يرجى التأكد من تشغيل خادم التصدير أو التحقق من الاتصال.'**
  String get videoExportErrorConnection;

  /// No description provided for @verseCardSurahSingleAyah.
  ///
  /// In ar, this message translates to:
  /// **'سورة {surahName} • آية {ayah}'**
  String verseCardSurahSingleAyah(String surahName, String ayah);

  /// No description provided for @verseCardSurahMultipleAyahs.
  ///
  /// In ar, this message translates to:
  /// **'سورة {surahName} • الآيات ({startAyah} - {endAyah})'**
  String verseCardSurahMultipleAyahs(
    String surahName,
    String startAyah,
    String endAyah,
  );

  /// No description provided for @verseCardFromAyah.
  ///
  /// In ar, this message translates to:
  /// **'من آية {ayah}'**
  String verseCardFromAyah(String ayah);

  /// No description provided for @verseCardToAyah.
  ///
  /// In ar, this message translates to:
  /// **'إلى آية {ayah}'**
  String verseCardToAyah(String ayah);

  /// No description provided for @verseCardAyah.
  ///
  /// In ar, this message translates to:
  /// **'آية {ayah}'**
  String verseCardAyah(String ayah);

  /// No description provided for @verseCardSurah.
  ///
  /// In ar, this message translates to:
  /// **'سورة {surahName}'**
  String verseCardSurah(String surahName);

  /// No description provided for @videoStudioProgressDownloadingAudio.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحميل التلاوة الصوتية...'**
  String get videoStudioProgressDownloadingAudio;

  /// No description provided for @videoStudioExportPreparing.
  ///
  /// In ar, this message translates to:
  /// **'جاري بدء إعداد مقطع الفيديو...'**
  String get videoStudioExportPreparing;

  /// No description provided for @videoStudioProgressReadingTimings.
  ///
  /// In ar, this message translates to:
  /// **'جاري قراءة توقيتات كلمات الآية ({ayah})...'**
  String videoStudioProgressReadingTimings(int ayah);

  /// No description provided for @videoStudioProgressCreatingBaseFrame.
  ///
  /// In ar, this message translates to:
  /// **'جاري إنشاء الإطار الأساسي للبطاقة...'**
  String get videoStudioProgressCreatingBaseFrame;

  /// No description provided for @videoStudioProgressRenderingLine.
  ///
  /// In ar, this message translates to:
  /// **'جاري رسم وتجهيز السطر ({currentLine} من {totalLines}) للآية ({ayah})...'**
  String videoStudioProgressRenderingLine(
    int currentLine,
    int totalLines,
    int ayah,
  );

  /// No description provided for @videoStudioProgressRenderingVerse.
  ///
  /// In ar, this message translates to:
  /// **'جاري رسم وتجهيز الآية ({ayah})...'**
  String videoStudioProgressRenderingVerse(int ayah);

  /// No description provided for @videoStudioProgressUploadingPayload.
  ///
  /// In ar, this message translates to:
  /// **'جاري رفع بيانات المقطع ({percent}%)...'**
  String videoStudioProgressUploadingPayload(int percent);

  /// No description provided for @videoStudioProgressServerMuxing.
  ///
  /// In ar, this message translates to:
  /// **'جاري معالجة وإنتاج مقطع الفيديو...'**
  String get videoStudioProgressServerMuxing;

  /// No description provided for @videoStudioProgressPreparingDownload.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحضير ملف الفيديو للتحميل...'**
  String get videoStudioProgressPreparingDownload;

  /// No description provided for @videoStudioProgressConcatenating.
  ///
  /// In ar, this message translates to:
  /// **'جاري تجميع وحفظ الفيديو النهائي...'**
  String get videoStudioProgressConcatenating;

  /// No description provided for @audioDownloadPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف التحميل'**
  String get audioDownloadPause;

  /// No description provided for @audioDownloadPaused.
  ///
  /// In ar, this message translates to:
  /// **'تم إيقاف التحميل مؤقتًا'**
  String get audioDownloadPaused;

  /// No description provided for @audioDownloadStartingAll.
  ///
  /// In ar, this message translates to:
  /// **'جاري بدء تحميل جميع السور...'**
  String get audioDownloadStartingAll;

  /// No description provided for @audioDownloadAllSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تحميل جميع السور بنجاح'**
  String get audioDownloadAllSuccess;

  /// No description provided for @audioDownloadFailedCount.
  ///
  /// In ar, this message translates to:
  /// **'فشل تحميل {count} سور'**
  String audioDownloadFailedCount(int count);

  /// No description provided for @videoStudioProgressPreparingAyahScenes.
  ///
  /// In ar, this message translates to:
  /// **'جاري إعداد مشاهد الآية ({current} من {total})...'**
  String videoStudioProgressPreparingAyahScenes(int current, int total);

  /// No description provided for @videoStudioEncodingProgress.
  ///
  /// In ar, this message translates to:
  /// **'{rendered} / {total}'**
  String videoStudioEncodingProgress(String rendered, String total);

  /// No description provided for @videoStudioEtaFewSeconds.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {seconds} ثوانٍ تقريبًا لإنهاء المعالجة'**
  String videoStudioEtaFewSeconds(int seconds);

  /// No description provided for @videoStudioEtaManySeconds.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {seconds} ثانية تقريبًا لإنهاء المعالجة'**
  String videoStudioEtaManySeconds(int seconds);

  /// No description provided for @videoStudioEtaOneSecond.
  ///
  /// In ar, this message translates to:
  /// **'متبقي ثانية واحدة تقريبًا لإنهاء المعالجة'**
  String get videoStudioEtaOneSecond;

  /// No description provided for @videoStudioEtaTwoSeconds.
  ///
  /// In ar, this message translates to:
  /// **'متبقي ثانيتان تقريبًا لإنهاء المعالجة'**
  String get videoStudioEtaTwoSeconds;

  /// No description provided for @videoStudioEtaMoments.
  ///
  /// In ar, this message translates to:
  /// **'متبقي لحظات لإنهاء المعالجة...'**
  String get videoStudioEtaMoments;

  /// No description provided for @videoStudioStartingEncoding.
  ///
  /// In ar, this message translates to:
  /// **'جاري بدء معالجة الفيديو بدقة {quality}...'**
  String videoStudioStartingEncoding(String quality);

  /// No description provided for @videoStudioMeasureDurationError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر قياس المدة الصوتية الدقيقة للآية {ayah}'**
  String videoStudioMeasureDurationError(int ayah);

  /// No description provided for @videoStudioCreateBaseFrameError.
  ///
  /// In ar, this message translates to:
  /// **'فشل في إنشاء الإطار الأساسي للبطاقة'**
  String get videoStudioCreateBaseFrameError;

  /// No description provided for @videoStudioRenderVerseTextError.
  ///
  /// In ar, this message translates to:
  /// **'فشل في رسم نصوص الآية {ayah}'**
  String videoStudioRenderVerseTextError(int ayah);

  /// No description provided for @videoStudioVideoNotFound.
  ///
  /// In ar, this message translates to:
  /// **'تعذر العثور على ملف الفيديو النهائي'**
  String get videoStudioVideoNotFound;

  /// No description provided for @videoStudioAudioTimelineIncomplete.
  ///
  /// In ar, this message translates to:
  /// **'قائمة مدد الآيات غير مكتملة'**
  String get videoStudioAudioTimelineIncomplete;

  /// No description provided for @videoStudioAudioMeasureFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل في قياس مدة الملف الصوتي للتلاوة'**
  String get videoStudioAudioMeasureFailed;

  /// No description provided for @videoStudioNetworkError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الاتصال بالخادم لجلب بيانات التلاوة. يُرجى التحقق من اتصالك بالإنترنت والمحاولة مجددًا.'**
  String get videoStudioNetworkError;

  /// No description provided for @videoStudioReciterTimingUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'لا تتوفر تسجيلات توقيت دقيقة بالكلمة لهذا القارئ حاليًا.'**
  String get videoStudioReciterTimingUnavailable;

  /// No description provided for @videoStudioVerseTimingError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر جلب التوقيت الحقيقي الدقيق لكلمات الآية من الخادم. يُرجى التحقق من اتصال الإنترنت.'**
  String get videoStudioVerseTimingError;

  /// No description provided for @videoStudioAudioDownloadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تنزيل الملف الصوتي للتلاوة. يُرجى التحقق من اتصالك بالإنترنت والمحاولة مجددًا.'**
  String get videoStudioAudioDownloadError;

  /// No description provided for @videoStudioAudioCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء تجهيز الملفات الصوتية.'**
  String get videoStudioAudioCancelled;

  /// No description provided for @videoStudioRenderProcessingError.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ أثناء معالجة وترميز الفيديو. يُرجى المحاولة مرة أخرى.'**
  String get videoStudioRenderProcessingError;

  /// No description provided for @videoStudioWebExportError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تصدير الفيديو في هذا المتصفح. يُرجى استخدام متصفح حديث مثل Google Chrome.'**
  String get videoStudioWebExportError;

  /// No description provided for @videoStudioRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get videoStudioRetry;

  /// No description provided for @videoStudioFileTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'حجم ملف الفيديو المخصص كبير جدًا (الحد الأقصى المسموح به 150 ميجابايت). يُرجى اختيار مقطع فيديو أصغر.'**
  String get videoStudioFileTooLarge;

  /// No description provided for @videoStudioExportServiceOffline.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الاتصال بخادم تصدير الفيديو على المنفذ 8080. يُرجى التحقق من تشغيل السيرفر والمحاولة مجددًا.'**
  String get videoStudioExportServiceOffline;

  /// No description provided for @videoStudioInvalidUrl.
  ///
  /// In ar, this message translates to:
  /// **'الرابط يجب أن يبدأ بـ http:// أو https://'**
  String get videoStudioInvalidUrl;

  /// No description provided for @videoStudioDownloadUrlFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل تحميل الفيديو من الرابط المحدد. يُرجى التحقق من الرابط والمحاولة مجددًا.'**
  String get videoStudioDownloadUrlFailed;

  /// No description provided for @videoStudioEmptyFile.
  ///
  /// In ar, this message translates to:
  /// **'ملف الفيديو المختار فارغ أو غير صالح. يُرجى اختيار مقطع فيديو آخر.'**
  String get videoStudioEmptyFile;

  /// No description provided for @videoStudioAudioFileNotFound.
  ///
  /// In ar, this message translates to:
  /// **'تعذر العثور على الملف الصوتي للآية {ayah}'**
  String videoStudioAudioFileNotFound(int ayah);

  /// No description provided for @videoStudioSurahNotDownloaded.
  ///
  /// In ar, this message translates to:
  /// **'السورة غير محملة محليًّا على هذا الجهاز للقارئ المحدد. يُرجى الاتصال بالإنترنت لتشغيلها.'**
  String get videoStudioSurahNotDownloaded;

  /// No description provided for @videoStudioCustomVideoNotFound.
  ///
  /// In ar, this message translates to:
  /// **'تعذر العثور على ملف الفيديو الخلفي المخصص. يُرجى اختياره مجددًا.'**
  String get videoStudioCustomVideoNotFound;

  /// No description provided for @videoStudioCustomImageNotFound.
  ///
  /// In ar, this message translates to:
  /// **'تعذر العثور على ملف الصورة الخلفية المخصصة. يُرجى اختيارها مجددًا.'**
  String get videoStudioCustomImageNotFound;

  /// No description provided for @searchFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get searchFilterAll;

  /// No description provided for @appVolume.
  ///
  /// In ar, this message translates to:
  /// **'صوت التطبيق'**
  String get appVolume;

  /// No description provided for @mute.
  ///
  /// In ar, this message translates to:
  /// **'كتم الصوت'**
  String get mute;

  /// No description provided for @unmute.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء كتم الصوت'**
  String get unmute;

  /// No description provided for @volumePercent.
  ///
  /// In ar, this message translates to:
  /// **'مستوى الصوت: {percent}٪'**
  String volumePercent(int percent);

  /// No description provided for @volumeTooltip.
  ///
  /// In ar, this message translates to:
  /// **'صوت التطبيق: {percent}٪ • انقر للكتم'**
  String volumeTooltip(int percent);

  /// No description provided for @volumeMutedTooltip.
  ///
  /// In ar, this message translates to:
  /// **'صوت التطبيق: مكتوم • انقر لإلغاء الكتم'**
  String get volumeMutedTooltip;

  /// No description provided for @audioSourceLive.
  ///
  /// In ar, this message translates to:
  /// **'بث'**
  String get audioSourceLive;

  /// No description provided for @audioSourceOffline.
  ///
  /// In ar, this message translates to:
  /// **'محلي'**
  String get audioSourceOffline;

  /// No description provided for @audioSourceLiveTooltip.
  ///
  /// In ar, this message translates to:
  /// **'بث مباشر عبر الإنترنت'**
  String get audioSourceLiveTooltip;

  /// No description provided for @audioSourceOfflineTooltip.
  ///
  /// In ar, this message translates to:
  /// **'محملة محليًا (بدون إنترنت)'**
  String get audioSourceOfflineTooltip;

  /// No description provided for @audioDownloadSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تحميل سورة {surahName} كاملةً بنجاح'**
  String audioDownloadSuccess(String surahName);

  /// No description provided for @audioDownloadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل السورة، يرجى التأكد من اتصال الإنترنت'**
  String get audioDownloadError;

  /// No description provided for @audioDeleteSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف ملف تلاوة سورة {surahName} من التخزين المحلي'**
  String audioDeleteSuccess(String surahName);

  /// No description provided for @audioSurahDownloadedTitle.
  ///
  /// In ar, this message translates to:
  /// **'سورة {surahName} محملة محليًا'**
  String audioSurahDownloadedTitle(String surahName);

  /// No description provided for @audioSurahDownloadedSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'جاهزة للاستماع فورًا دون إنترنت'**
  String get audioSurahDownloadedSubtitle;

  /// No description provided for @audioDeleteFromDeviceTooltip.
  ///
  /// In ar, this message translates to:
  /// **'حذف من الجهاز'**
  String get audioDeleteFromDeviceTooltip;

  /// No description provided for @audioLiveStreamTitle.
  ///
  /// In ar, this message translates to:
  /// **'بث مباشر (يتطلب اتصالًا بالإنترنت)'**
  String get audioLiveStreamTitle;

  /// No description provided for @audioLiveStreamSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك تحميل سورة {surahName} للاستماع دون اتصال'**
  String audioLiveStreamSubtitle(String surahName);

  /// No description provided for @audioDownloadSurahButton.
  ///
  /// In ar, this message translates to:
  /// **'تحميل سورة {surahName} للاستماع بدون إنترنت'**
  String audioDownloadSurahButton(String surahName);

  /// No description provided for @audioDownloadingProgress.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحميل سورة {surahName}... {percent}٪'**
  String audioDownloadingProgress(String surahName, int percent);

  /// No description provided for @audioCancelDownloadTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التحميل'**
  String get audioCancelDownloadTooltip;

  /// No description provided for @tafsirIndonesianKemenag.
  ///
  /// In ar, this message translates to:
  /// **'ترجمة الشؤون الدينية (إندونيسي)'**
  String get tafsirIndonesianKemenag;

  /// No description provided for @tafsirAlMuyassarWithLang.
  ///
  /// In ar, this message translates to:
  /// **'التفسير الميسر (عربي)'**
  String get tafsirAlMuyassarWithLang;

  /// No description provided for @tafsirIbnKathirWithLang.
  ///
  /// In ar, this message translates to:
  /// **'تفسير ابن كثير (عربي)'**
  String get tafsirIbnKathirWithLang;

  /// No description provided for @tafsirAlSaadiWithLang.
  ///
  /// In ar, this message translates to:
  /// **'تفسير السعدي (عربي)'**
  String get tafsirAlSaadiWithLang;

  /// No description provided for @audioRecitersAvailable.
  ///
  /// In ar, this message translates to:
  /// **'{count} قارئًا متاحًا'**
  String audioRecitersAvailable(int count);

  /// No description provided for @audioReciterFavorites.
  ///
  /// In ar, this message translates to:
  /// **'القراء المفضلون'**
  String get audioReciterFavorites;

  /// No description provided for @audioReciterWithTracking.
  ///
  /// In ar, this message translates to:
  /// **'تلاوات مع تتبع الآيات'**
  String get audioReciterWithTracking;

  /// No description provided for @audioReciterWithoutTracking.
  ///
  /// In ar, this message translates to:
  /// **'تلاوات بدون تتبع الآيات'**
  String get audioReciterWithoutTracking;

  /// No description provided for @audioReciterAllAlphabetical.
  ///
  /// In ar, this message translates to:
  /// **'جميع القراء أبجديًا'**
  String get audioReciterAllAlphabetical;

  /// No description provided for @audioReciterSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن اسم القارئ...'**
  String get audioReciterSearchHint;

  /// No description provided for @audioReciterNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على قراء مطابقين'**
  String get audioReciterNoResults;

  /// No description provided for @audioReciterSearchTryAgain.
  ///
  /// In ar, this message translates to:
  /// **'جرّب البحث باسم آخر أو جزء من الاسم'**
  String get audioReciterSearchTryAgain;

  /// No description provided for @audioReciterNoTrackingTag.
  ///
  /// In ar, this message translates to:
  /// **'بدون تتبع'**
  String get audioReciterNoTrackingTag;

  /// No description provided for @audioReciterAddToFavorites.
  ///
  /// In ar, this message translates to:
  /// **'إضافة إلى المفضلة'**
  String get audioReciterAddToFavorites;

  /// No description provided for @audioReciterRemoveFromFavorites.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من المفضلة'**
  String get audioReciterRemoveFromFavorites;

  /// No description provided for @verseCardSurahLabel.
  ///
  /// In ar, this message translates to:
  /// **'السورة'**
  String get verseCardSurahLabel;

  /// No description provided for @verseCardSelectSurah.
  ///
  /// In ar, this message translates to:
  /// **'اختر السورة'**
  String get verseCardSelectSurah;

  /// No description provided for @verseCardSearchSurahHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم السورة أو رقمها...'**
  String get verseCardSearchSurahHint;

  /// No description provided for @verseCardNoSurahResults.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على سور مطابقة'**
  String get verseCardNoSurahResults;

  /// No description provided for @indexSearchJuzHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم الجزء أو رقمه...'**
  String get indexSearchJuzHint;

  /// No description provided for @indexNoJuzResults.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم العثور على أجزاء مطابقة'**
  String get indexNoJuzResults;

  /// No description provided for @errorNetworkConnection.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الاتصال بالإنترنت. يُرجى التحقق من اتصالك والمحاولة مجددًا.'**
  String get errorNetworkConnection;

  /// No description provided for @errorServerFetch.
  ///
  /// In ar, this message translates to:
  /// **'تعذر جلب المحتوى من الخادم. يُرجى المحاولة لاحقًا.'**
  String get errorServerFetch;

  /// No description provided for @errorLocalDataLoad.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل البيانات المحلية. يُرجى المحاولة مجددًا.'**
  String get errorLocalDataLoad;

  /// No description provided for @errorContentUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى غير متاح مؤقتًا. يُرجى المحاولة لاحقًا.'**
  String get errorContentUnavailable;

  /// No description provided for @errorUnexpected.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ غير متوقع. يُرجى المحاولة مجددًا.'**
  String get errorUnexpected;

  /// No description provided for @tafsirGroupContinuation.
  ///
  /// In ar, this message translates to:
  /// **'تابع تفسير الآيات ({range})'**
  String tafsirGroupContinuation(String range);

  /// No description provided for @tafsirGroupRange.
  ///
  /// In ar, this message translates to:
  /// **'تفسير الآيات ({range})'**
  String tafsirGroupRange(String range);

  /// No description provided for @listeningOnlySurahTitle.
  ///
  /// In ar, this message translates to:
  /// **'تلاوة استماع (لهذه السورة)'**
  String get listeningOnlySurahTitle;

  /// No description provided for @listeningOnlySurahDesc.
  ///
  /// In ar, this message translates to:
  /// **'التتبع اللحظي غير متاح لهذه السورة مع ({reciter}) لعدم توفر توقيتات في هذا التسجيل، ويمكنك اختيار قارئ آخر لتفعيل التتبع المتزامن.'**
  String listeningOnlySurahDesc(String reciter);

  /// No description provided for @listeningOnlyReciterTitle.
  ///
  /// In ar, this message translates to:
  /// **'تلاوة استماع (خاصة بهذا القارئ)'**
  String get listeningOnlyReciterTitle;

  /// No description provided for @listeningOnlyReciterDesc.
  ///
  /// In ar, this message translates to:
  /// **'تسجيلات ({reciter}) تعمل بالتلاوة الكاملة دون تتبع متزامن للآيات، ويمكنك اختيار قارئ آخر في أي وقت لتفعيل التتبع والتظليل المتزامن.'**
  String listeningOnlyReciterDesc(String reciter);

  /// No description provided for @listeningOnlyCategoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'قراء بنمط الاستماع (بدون تتبع للآيات)'**
  String get listeningOnlyCategoryTitle;

  /// No description provided for @listeningOnlyCategoryDesc.
  ///
  /// In ar, this message translates to:
  /// **'تسجيلات هؤلاء القراء تعمل بالتلاوة الكاملة دون تتبع متزامن للآيات، ويمكنك اختيار قارئ من الفئات الأخرى لتفعيل التتبع والتظليل المتزامن.'**
  String get listeningOnlyCategoryDesc;

  /// No description provided for @videoStudioCloudExportError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الاتصال بخادم معالجة الفيديو السحابي أو انقطع الاتصال أثناء الرندرة. يُرجى التحقق من اتصال الإنترنت أو تقليل عدد الآيات والمحاولة مجددًا.'**
  String get videoStudioCloudExportError;

  /// No description provided for @videoBgPlayFileError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تشغيل ملف الفيديو المحدد.'**
  String get videoBgPlayFileError;

  /// No description provided for @videoBgPlayFileWebError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تشغيل ملف الفيديو، يُرجى التأكد من اختيار صيغة مدعومة (مثل MP4 أو WebM).'**
  String get videoBgPlayFileWebError;

  /// No description provided for @videoBgPlayUrlWebError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تشغيل الفيديو من هذا الرابط، يُرجى التأكد من أنه رابط مباشر (MP4).'**
  String get videoBgPlayUrlWebError;

  /// No description provided for @scrollbarPageShort.
  ///
  /// In ar, this message translates to:
  /// **'ص {page}'**
  String scrollbarPageShort(String page);

  /// No description provided for @scrollbarJuzShort.
  ///
  /// In ar, this message translates to:
  /// **'ج {juz}'**
  String scrollbarJuzShort(String juz);

  /// No description provided for @audioModeContinuous.
  ///
  /// In ar, this message translates to:
  /// **'تلاوة متواصلة'**
  String get audioModeContinuous;

  /// No description provided for @audioModeAyahRange.
  ///
  /// In ar, this message translates to:
  /// **'تكرار نطاق آيات'**
  String get audioModeAyahRange;

  /// No description provided for @audioRangeFromAyah.
  ///
  /// In ar, this message translates to:
  /// **'من آية'**
  String get audioRangeFromAyah;

  /// No description provided for @audioRangeToAyah.
  ///
  /// In ar, this message translates to:
  /// **'إلى آية'**
  String get audioRangeToAyah;

  /// No description provided for @audioRangeRepeatLabel.
  ///
  /// In ar, this message translates to:
  /// **'تكرار النطاق'**
  String get audioRangeRepeatLabel;

  /// No description provided for @audioRangePerAyahRepeatLabel.
  ///
  /// In ar, this message translates to:
  /// **'تكرار كل آية داخل النطاق'**
  String get audioRangePerAyahRepeatLabel;

  /// No description provided for @audioRangeRepeatOnce.
  ///
  /// In ar, this message translates to:
  /// **'مرة واحدة (توقف بعد النطاق)'**
  String get audioRangeRepeatOnce;

  /// No description provided for @audioRangeRepeatTimes.
  ///
  /// In ar, this message translates to:
  /// **'تكرار {count} مرات'**
  String audioRangeRepeatTimes(int count);

  /// No description provided for @audioRangeRepeatContinuous.
  ///
  /// In ar, this message translates to:
  /// **'تكرار مستمر للنطاق'**
  String get audioRangeRepeatContinuous;

  /// No description provided for @audioRangePerAyahOnce.
  ///
  /// In ar, this message translates to:
  /// **'بدون تكرار (مرة واحدة)'**
  String get audioRangePerAyahOnce;

  /// No description provided for @audioRangeSummary.
  ///
  /// In ar, this message translates to:
  /// **'سورة {surah} • {count} آيات'**
  String audioRangeSummary(String surah, int count);

  /// No description provided for @audioRangeClearTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف تكرار النطاق ومتابعة السورة'**
  String get audioRangeClearTooltip;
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
      <String>['ar', 'en', 'id'].contains(locale.languageCode);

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
    case 'id':
      return AppLocalizationsId();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
