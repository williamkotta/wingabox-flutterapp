import 'session.dart';
import 'sw.dart';

/// English / Kiswahili, the same way the web app does it: every UI string is written in English
/// and used as the key into the Kiswahili dictionary. [webSw] is generated from the website's
/// dictionary (tool/sync_i18n.mjs) so both apps use identical wording; [mobileSw] covers the
/// few strings that only exist in the app. Anything missing falls back to English.
///
///   t('Sign in')                                  → "Ingia"
///   t('Hello, {name}', {'name': first})           → "Habari, Amina"
String t(String english, [Map<String, Object?>? params]) {
  final text = Session.instance.language == 'sw' ? (mobileSw[english] ?? webSw[english] ?? english) : english;
  if (params == null) return text;
  return text.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => '${params[m[1]] ?? m[0]}');
}

bool get isSw => Session.instance.language == 'sw';

/// App-only strings (not on the website). Keep {placeholders} unchanged.
const mobileSw = <String, String>{
  'Server': 'Seva',
  'Server address': 'Anwani ya seva',
  'The WingaBox API this app talks to, e.g. http://192.168.1.10:8000/api': 'API ya WingaBox ambayo programu hii inatumia, mf. http://192.168.1.10:8000/api',
  'Cannot reach WingaBox. Check your connection.': 'Imeshindwa kufikia WingaBox. Angalia muunganisho wako.',
  'WingaBox is taking too long to answer. Try again.': 'WingaBox inachukua muda mrefu kujibu. Jaribu tena.',
  'Connected to WingaBox.': 'Imeunganishwa na WingaBox.',
  'That address answers, but it is not the WingaBox API.': 'Anwani hiyo inajibu, lakini si API ya WingaBox.',
  'Code sent again.': 'Msimbo umetumwa tena.',
  'New here? Your account is created when you confirm the code.': 'Mgeni? Akaunti yako inafunguliwa ukithibitisha msimbo.',
  'Welcome back! Enter the code to sign in.': 'Karibu tena! Weka msimbo ili uingie.',
  'Enter your full name.': 'Weka jina lako kamili.',
  'Enter a valid phone number.': 'Weka namba sahihi ya simu.',
  'No notifications yet.': 'Bado hakuna arifa.',
  'Mark all read': 'Soma zote',
  'Choose from gallery': 'Chagua kutoka kwenye picha',
  'Sign out other devices': 'Toa vifaa vingine',
  'Pull down to refresh': 'Vuta chini kuonyesha upya',
  'A photo from your gallery': 'Picha kutoka kwenye picha zako',
  'A video from your gallery': 'Video kutoka kwenye video zako',
  'Last updated {time}': 'Imesasishwa {time}',
  // Same wording as the backend's branded emails.
  'WingaBox will never ask for your password or code by phone or email.': 'WingaBox haitakuomba kamwe nenosiri au nambari yako kwa simu au barua pepe.',
  'Too many attempts. Please wait a minute and try again.': 'Majaribio mengi mno. Tafadhali subiri dakika moja kisha ujaribu tena.',
  'month': 'mwezi',
  'Signing…': 'Inasaini…',
};
