import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static const supportedLocales = [
    Locale('en'),
    Locale('te'),
  ];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    final instance = Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(instance != null, 'AppLocalizations not found in widget tree');
    return instance!;
  }

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'appTitle': 'TRA FPCL',
      'welcomeBack': 'Welcome Back',
      'loginToContinue': 'Login to continue',
      'roleRAE': 'RAE (Rural Agripreneur Executive)',
      'roleSME': 'SME / District Advisor',
      'roleSupplier': 'Input Supplier',
      'roleDeliveryPartner': 'Delivery Partner',
      'roleAdmin': 'FPCL Admin',
      'selectYourRole': 'Select Your Role *',
      'mobileNumber': 'Mobile Number *',
      'enter10DigitMobile': 'Enter 10 digit mobile number',
      'pleaseEnterMobile': 'Please enter your mobile number',
      'mobileMustBe10Digits': 'Mobile number must be 10 digits',
      'sendOtp': 'Send OTP',
      'otpInfo': 'You will receive an OTP on your registered mobile number',
      'verifyOtp': 'Verify OTP',
      'enterOtpSubtitle': 'Enter the 6-digit code sent to your mobile',
      'loggingInAs': 'Logging in as: ',
      'pleaseEnterAll6Digits': 'Please enter all 6 digits',
      'verifyContinue': 'Verify & Continue',
      'verifySignIn': 'Verify & Sign In',
      'resendOtp': 'Resend OTP',
      'didNotReceiveOtp': 'Didn\'t receive OTP?',
      'resendIn': 'Resend OTP in {seconds}s',
      'otpResent': 'OTP resent',
      'verificationFailed': 'Verification failed: {error}',
      'failedToResend': 'Failed to resend: {error}',
      'myProfile': 'My Profile',
      'edit': 'Edit',
      'save': 'Save',
      'saving': 'Saving...',
      'cancel': 'Cancel',
      'retry': 'Retry',
      'account': 'Account',
      'personalDetails': 'Personal Details',
      'district': 'District',
      'phone': 'Phone',
      'role': 'Role',
      'fullName': 'Full Name',
      'email': 'Email',
      'nameRequired': 'Name is required',
      'noNameSet': 'No name set',
      'syncNow': 'Sync Now',
      'lastSync': 'Last Sync',
      'neverSynced': 'Never synced',
      'lastSyncedAt': 'Last synced: {time}',
      'online': 'Online',
      'offline': 'Offline',
      'offlineDataSync': 'Offline Data Sync',
      'syncDescription':
          'Syncs products, orders, and your profile to local storage so the app works without internet.',
      'offlineSyncNotAvailableOnWeb': 'Offline sync is not available on web.',
      'noInternetSyncUnavailable': 'No internet connection — sync unavailable',
      'syncingData': 'Syncing data...',
      'syncComplete': 'Sync complete',
      'justNow': 'Just now',
      'minutesAgo': '{minutes}m ago',
      'hoursAgo': '{hours}h ago',
      'daysAgo': '{days}d ago',
      'notSignedIn': 'Not signed in.',
      'language': 'Language',
      'english': 'English',
      'telugu': 'తెలుగు',
      'signOut': 'Sign Out',
      'signOutConfirmTitle': 'Sign Out',
      'signOutConfirmMessage': 'Are you sure you want to sign out?',
      'profileUpdated': 'Profile updated successfully',
      'adminPortalWebOnly': 'Admin Portal - Web Only',
      'adminPortalWebOnlySubtitle':
          'The FPCL Admin dashboard is only available on the web portal.',
      'signOutRetry': 'Sign Out & Retry',
      'couldNotLoadProfile': 'Could not load your profile',
      'checkConnectionTryAgain': 'Check your internet connection and try again.',
    },
    'te': {
      'appTitle': 'టీఆర్ఏ ఎఫ్‌పీసీఎల్',
      'welcomeBack': 'మళ్లీ స్వాగతం',
      'loginToContinue': 'కొనసాగడానికి లాగిన్ చేయండి',
      'roleRAE': 'ఆర్ఏఈ (గ్రామీణ అగ్రిప్రెన్యూర్ ఎగ్జిక్యూటివ్)',
      'roleSME': 'ఎస్‌ఎమ్‌ఈ / జిల్లా సలహాదారు',
      'roleSupplier': 'ఇన్‌పుట్ సరఫరాదారు',
      'roleDeliveryPartner': 'డెలివరీ భాగస్వామి',
      'roleAdmin': 'ఎఫ్‌పీసీఎల్ అడ్మిన్',
      'selectYourRole': 'మీ పాత్రను ఎంచుకోండి *',
      'mobileNumber': 'మొబైల్ నంబర్ *',
      'enter10DigitMobile': '10 అంకెల మొబైల్ నంబర్ నమోదు చేయండి',
      'pleaseEnterMobile': 'మీ మొబైల్ నంబర్‌ను నమోదు చేయండి',
      'mobileMustBe10Digits': 'మొబైల్ నంబర్ 10 అంకెలు ఉండాలి',
      'sendOtp': 'ఓటీపీ పంపండి',
      'otpInfo': 'మీ నమోదిత మొబైల్ నంబర్‌కు ఓటీపీ పంపబడుతుంది',
      'verifyOtp': 'ఓటీపీ ధృవీకరించండి',
      'enterOtpSubtitle': 'మీ మొబైల్‌కు పంపిన 6 అంకెల కోడ్ నమోదు చేయండి',
      'loggingInAs': 'ఈ పాత్రతో లాగిన్ అవుతున్నారు: ',
      'pleaseEnterAll6Digits': 'దయచేసి 6 అంకెలన్నీ నమోదు చేయండి',
      'verifyContinue': 'ధృవీకరించి కొనసాగండి',
      'verifySignIn': 'ధృవీకరించి లాగిన్ అవ్వండి',
      'resendOtp': 'ఓటీపీ మళ్లీ పంపండి',
      'didNotReceiveOtp': 'ఓటీపీ రాలేదా?',
      'resendIn': '{seconds}s లో ఓటీపీ మళ్లీ పంపండి',
      'otpResent': 'ఓటీపీ మళ్లీ పంపబడింది',
      'verificationFailed': 'ధృవీకరణ విఫలమైంది: {error}',
      'failedToResend': 'మళ్లీ పంపడం విఫలమైంది: {error}',
      'myProfile': 'నా ప్రొఫైల్',
      'edit': 'సవరించు',
      'save': 'సేవ్ చేయి',
      'saving': 'సేవ్ అవుతోంది...',
      'cancel': 'రద్దు',
      'retry': 'మళ్లీ ప్రయత్నించండి',
      'account': 'ఖాతా',
      'personalDetails': 'వ్యక్తిగత వివరాలు',
      'district': 'జిల్లా',
      'phone': 'ఫోన్',
      'role': 'పాత్ర',
      'fullName': 'పూర్తి పేరు',
      'email': 'ఈమెయిల్',
      'nameRequired': 'పేరు తప్పనిసరి',
      'noNameSet': 'పేరు ఇవ్వలేదు',
      'syncNow': 'ఇప్పుడే సమకాలీకరించు',
      'lastSync': 'చివరి సమకాలీకరణ',
      'neverSynced': 'ఎప్పుడూ సమకాలీకరించలేదు',
      'lastSyncedAt': 'చివరి సమకాలీకరణ: {time}',
      'online': 'ఆన్‌లైన్',
      'offline': 'ఆఫ్‌లైన్',
      'offlineDataSync': 'ఆఫ్‌లైన్ డేటా సమకాలీకరణ',
      'syncDescription':
          'ఇంటర్నెట్ లేకపోయినా యాప్ పనిచేయడానికి ఉత్పత్తులు, ఆర్డర్లు, మీ ప్రొఫైల్‌ను లోకల్ స్టోరేజ్‌కు సమకాలీకరిస్తుంది.',
      'offlineSyncNotAvailableOnWeb': 'వెబ్‌లో ఆఫ్‌లైన్ సమకాలీకరణ అందుబాటులో లేదు.',
      'noInternetSyncUnavailable': 'ఇంటర్నెట్ కనెక్షన్ లేదు — సమకాలీకరణ అందుబాటులో లేదు',
      'syncingData': 'డేటా సమకాలీకరిస్తోంది...',
      'syncComplete': 'సమకాలీకరణ పూర్తైంది',
      'justNow': 'ఇప్పుడే',
      'minutesAgo': '{minutes}ని క్రితం',
      'hoursAgo': '{hours}గం క్రితం',
      'daysAgo': '{days}రోజుల క్రితం',
      'notSignedIn': 'సైన్ ఇన్ కాలేదు.',
      'language': 'భాష',
      'english': 'English',
      'telugu': 'తెలుగు',
      'signOut': 'సైన్ అవుట్',
      'signOutConfirmTitle': 'సైన్ అవుట్',
      'signOutConfirmMessage': 'మీరు ఖచ్చితంగా సైన్ అవుట్ చేయాలనుకుంటున్నారా?',
      'profileUpdated': 'ప్రొఫైల్ విజయవంతంగా నవీకరించబడింది',
      'adminPortalWebOnly': 'అడ్మిన్ పోర్టల్ - వెబ్‌లో మాత్రమే',
      'adminPortalWebOnlySubtitle':
          'ఎఫ్‌పీసీఎల్ అడ్మిన్ డాష్‌బోర్డ్ వెబ్ పోర్టల్‌లో మాత్రమే అందుబాటులో ఉంది.',
      'signOutRetry': 'సైన్ అవుట్ చేసి మళ్లీ ప్రయత్నించండి',
      'couldNotLoadProfile': 'మీ ప్రొఫైల్ లోడ్ చేయలేకపోయాము',
      'checkConnectionTryAgain': 'ఇంటర్నెట్ కనెక్షన్‌ను చూసి మళ్లీ ప్రయత్నించండి.',
    },
  };

  static final Map<String, String> _enTextToKey = {
    for (final entry in _localizedValues['en']!.entries) entry.value: entry.key,
  };

  /// Attempts to translate a literal English UI string using bundled
  /// localization maps, avoiding any async/network translation on startup.
  String? tryTranslateLiteral(String literal) {
    if (locale.languageCode == 'en') return literal;
    final key = _enTextToKey[literal];
    if (key == null) return null;
    return _localizedValues[locale.languageCode]?[key];
  }

  String t(String key) {
    final code = locale.languageCode;
    return _localizedValues[code]?[key] ?? _localizedValues['en']?[key] ?? key;
  }

  String tp(String key, Map<String, String> params) {
    var value = t(key);
    for (final entry in params.entries) {
      value = value.replaceAll('{${entry.key}}', entry.value);
    }
    return value;
  }
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedLocales.any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) => false;
}
