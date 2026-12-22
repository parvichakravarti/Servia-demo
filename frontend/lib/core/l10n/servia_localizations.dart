import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Lightweight in-app localisation for Servia (English + Hindi).
///
/// Strings are keyed by their English text so every existing call site keeps
/// working untouched and simply falls back to English when a translation is
/// missing or when no [ServiaLocalizations] delegate is installed (e.g. in
/// isolated widget tests). Use [tr] for static text and [trArgs] for text
/// with `{placeholders}`.
class ServiaLocalizations {
  final Locale locale;
  const ServiaLocalizations(this.locale);

  static const supportedLocales = <Locale>[Locale('en'), Locale('hi')];

  static const LocalizationsDelegate<ServiaLocalizations> delegate =
      _ServiaLocalizationsDelegate();

  static ServiaLocalizations? maybeOf(BuildContext context) =>
      Localizations.of<ServiaLocalizations>(context, ServiaLocalizations);

  static bool isHindi(BuildContext context) =>
      maybeOf(context)?.locale.languageCode == 'hi';

  static String translate(Locale locale, String key) {
    if (locale.languageCode != 'hi') return key;
    return _hindi[key] ?? key;
  }
}

class _ServiaLocalizationsDelegate
    extends LocalizationsDelegate<ServiaLocalizations> {
  const _ServiaLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'hi';

  @override
  Future<ServiaLocalizations> load(Locale locale) =>
      SynchronousFuture<ServiaLocalizations>(ServiaLocalizations(locale));

  @override
  bool shouldReload(_ServiaLocalizationsDelegate old) => false;
}

/// Translates [key] (the English source string) for the current locale.
String tr(BuildContext context, String key) {
  final loc = ServiaLocalizations.maybeOf(context);
  if (loc == null || loc.locale.languageCode != 'hi') return key;
  return _hindi[key] ?? key;
}

/// Translates [key] and substitutes `{name}` placeholders.
String trArgs(BuildContext context, String key, Map<String, String> args) {
  var out = tr(context, key);
  args.forEach((k, v) => out = out.replaceAll('{$k}', v));
  return out;
}

const _hindi = <String, String>{
  // Shell & navigation.
  'Servia': 'सर्विया',
  'Customer Portal': 'ग्राहक पोर्टल',
  'Provider Portal': 'प्रदाता पोर्टल',
  'Admin Portal': 'एडमिन पोर्टल',
  'Home': 'होम',
  'Services': 'सेवाएँ',
  'Bookings': 'बुकिंग',
  'Wallet': 'वॉलेट',
  'Profile': 'प्रोफ़ाइल',
  'Dashboard': 'डैशबोर्ड',
  'Jobs': 'काम',
  'Earnings': 'कमाई',
  'Users': 'उपयोगकर्ता',
  'Coupons': 'कूपन',
  'Refunds': 'रिफ़ंड',
  'Support': 'सहायता',
  'Safety & logs': 'सुरक्षा और लॉग',
  'Settings': 'सेटिंग्स',
  'Providers': 'प्रदाता',
  'Payouts': 'भुगतान',
  'Disputes': 'विवाद',
  'Demo studio': 'डेमो स्टूडियो',
  'Ops & exports': 'ऑप्स और निर्यात',
  'More': 'और',
  'All sections': 'सभी अनुभाग',
  'Toggle theme': 'थीम बदलें',
  'Logout': 'लॉग आउट',
  'Language': 'भाषा',
  'Language & accessibility': 'भाषा और सुगम्यता',
  'Minimise animations across the app': 'ऐप में एनिमेशन कम करें',
  'English': 'English',
  'Hindi': 'हिंदी',
  'Accessibility': 'सुगम्यता',
  'Text size': 'टेक्स्ट आकार',
  'Reduce motion': 'एनिमेशन कम करें',
  'Appearance': 'दिखावट',
  'Account': 'खाता',
  'Close': 'बंद करें',
  'Cancel': 'रद्द करें',
  'Save': 'सेव करें',
  'Submit': 'जमा करें',
  'Approve': 'स्वीकृत करें',
  'Reject': 'अस्वीकार करें',
  'Retry': 'पुनः प्रयास',
  'Refresh': 'रीफ़्रेश',
  'Copy': 'कॉपी',
  'Share': 'शेयर',
  'Download': 'डाउनलोड',
  'Search': 'खोजें',
  'Loading': 'लोड हो रहा है',
  'Notifications': 'सूचनाएँ',
  'Mark all read': 'सभी पढ़ी हुई चिह्नित करें',
  'No notifications yet': 'अभी कोई सूचना नहीं',
  'View all': 'सभी देखें',
  'Book now': 'अभी बुक करें',
  'Explore services': 'सेवाएँ देखें',
  'Book again': 'फिर से बुक करें',
  'Chat': 'चैट',
  'Track': 'ट्रैक करें',
  'Invoice': 'इनवॉइस',
  'Choose your language': 'अपनी भाषा चुनें',

  // Login.
  'Welcome to Servia': 'सर्विया में आपका स्वागत है',
  'Choose your portal and log in. New here? Create your account first.':
      'अपना पोर्टल चुनें और लॉग इन करें। नए हैं? पहले अपना खाता बनाएँ।',
  'Customer': 'ग्राहक',
  'Provider': 'प्रदाता',
  'Admin': 'एडमिन',
  'Customer login': 'ग्राहक लॉगिन',
  'Provider login': 'प्रदाता लॉगिन',
  'Admin login': 'एडमिन लॉगिन',
  'Full name': 'पूरा नाम',
  'Username': 'यूज़रनेम',
  'Phone number': 'फ़ोन नंबर',
  'Email (optional)': 'ईमेल (वैकल्पिक)',
  'Username or phone': 'यूज़रनेम या फ़ोन',
  'Admin username or phone': 'एडमिन यूज़रनेम या फ़ोन',
  'Password': 'पासवर्ड',
  'Confirm password': 'पासवर्ड की पुष्टि करें',
  'Show password': 'पासवर्ड दिखाएँ',
  'Hide password': 'पासवर्ड छिपाएँ',
  'Log in as {role}': '{role} के रूप में लॉग इन करें',
  'Create {role} account': '{role} खाता बनाएँ',
  'New to Servia? Create {role} account':
      'सर्विया पर नए हैं? {role} खाता बनाएँ',
  'No administrator yet? Create the first admin account':
      'अभी कोई प्रशासक नहीं? पहला एडमिन खाता बनाएँ',
  'Log in as Customer': 'ग्राहक के रूप में लॉग इन करें',
  'Log in as Provider': 'प्रदाता के रूप में लॉग इन करें',
  'Log in as Admin': 'एडमिन के रूप में लॉग इन करें',
  'New to Servia? Create Customer account':
      'सर्विया पर नए हैं? ग्राहक खाता बनाएँ',
  'New to Servia? Create Provider account':
      'सर्विया पर नए हैं? प्रदाता खाता बनाएँ',
  'Already have an account? Log in': 'पहले से खाता है? लॉग इन करें',
  'Create Customer account': 'ग्राहक खाता बनाएँ',
  'Create Provider account': 'प्रदाता खाता बनाएँ',
  'Create first administrator': 'पहला प्रशासक बनाएँ',
  'Create administrator account': 'प्रशासक खाता बनाएँ',
  'Sign in to book and manage home services.':
      'घरेलू सेवाएँ बुक करने और प्रबंधित करने के लिए साइन इन करें।',
  'Sign in to manage your jobs, schedule and payouts.':
      'अपने काम, शेड्यूल और भुगतान प्रबंधित करने के लिए साइन इन करें।',
  'Sign in to the Admin portal with your administrator credentials.':
      'अपने प्रशासक क्रेडेंशियल से एडमिन पोर्टल में साइन इन करें।',

  // Provider payouts & statements.
  'Payouts & statements': 'भुगतान और विवरण',
  'Request payout': 'भुगतान का अनुरोध करें',
  'Available to withdraw': 'निकासी के लिए उपलब्ध',
  'Payout requests': 'भुगतान अनुरोध',
  'No payout requests yet': 'अभी कोई भुगतान अनुरोध नहीं',
  'Download statement (PDF)': 'विवरण डाउनलोड करें (PDF)',
  'Payout requested': 'भुगतान का अनुरोध किया गया',
  'Amount': 'राशि',

  // Quotes / change orders.
  'Quotes & change orders': 'कोटेशन और परिवर्तन आदेश',
  'Request extra work quote': 'अतिरिक्त कार्य के लिए कोटेशन भेजें',
  'Submit quote': 'कोटेशन जमा करें',
  'Approve quote': 'कोटेशन स्वीकृत करें',
  'Reject quote': 'कोटेशन अस्वीकार करें',
  'No quotes yet': 'अभी कोई कोटेशन नहीं',
  'Quote approved': 'कोटेशन स्वीकृत',
  'Quote rejected': 'कोटेशन अस्वीकृत',

  // Recurring & AMC.
  'Recurring bookings & AMC': 'आवर्ती बुकिंग और AMC',
  'Create recurring plan': 'आवर्ती योजना बनाएँ',
  'Run due visits': 'देय विज़िट चलाएँ',
  'Pause': 'रोकें',
  'Resume': 'फिर शुरू करें',
  'Skip next visit': 'अगली विज़िट छोड़ें',
  'No recurring plans yet': 'अभी कोई आवर्ती योजना नहीं',
  'Weekly': 'साप्ताहिक',
  'Monthly': 'मासिक',

  // Disputes.
  'Dispute centre': 'विवाद केंद्र',
  'Raise a dispute': 'विवाद दर्ज करें',
  'My disputes': 'मेरे विवाद',
  'No disputes yet': 'अभी कोई विवाद नहीं',
  'Open': 'खुला',
  'Under review': 'समीक्षा में',
  'Resolved': 'समाधान हुआ',
  'Withdrawn': 'वापस लिया गया',
  'Add message': 'संदेश जोड़ें',
  'Send': 'भेजें',

  // Demo studio.
  'Demo Studio': 'डेमो स्टूडियो',
  'Load demo workspace': 'डेमो वर्कस्पेस लोड करें',
  'Reset workspace': 'वर्कस्पेस रीसेट करें',
  'Backup data': 'डेटा बैकअप',
  'Restore backup': 'बैकअप पुनर्स्थापित करें',
  'Validate backup': 'बैकअप जाँचें',
  'Export backup (JSON)': 'बैकअप निर्यात करें (JSON)',
  'Import backup': 'बैकअप आयात करें',

  // Chat & notifications.
  'Type a message...': 'संदेश लिखें...',
  'Quick replies': 'त्वरित उत्तर',
  'Attach image': 'छवि संलग्न करें',
  'Notification preferences': 'सूचना प्राथमिकताएँ',
  'Save preferences': 'प्राथमिकताएँ सेव करें',

  // Dispatch.
  'Dispatch simulator': 'डिस्पैच सिम्युलेटर',
  'Preview dispatch': 'डिस्पैच पूर्वावलोकन',
  'Run timeout sweep': 'टाइमआउट जाँच चलाएँ',
  'Reassign': 'पुनः असाइन करें',

  // Ops.
  'Ops scorecards': 'ऑप्स स्कोरकार्ड',
  'SLA queue': 'SLA कतार',
  'Export CSV': 'CSV निर्यात करें',
  'Provider scorecards': 'प्रदाता स्कोरकार्ड',
};
