import 'session.dart';

/// English / Kiswahili. Language is chosen on first launch and saved for the app, SMS and contract.
const _strings = <String, Map<String, String>>{
  'cash_backed': {'en': 'Cash backed by your vehicle', 'sw': 'Pesa kwa dhamana ya gari lako'},
  'tagline': {'en': 'Cash up to TZS 10M, backed by your vehicle', 'sw': 'Pesa hadi TZS 10M, dhamana ni gari lako'},
  'keep_driving': {'en': '10% per month · 3 months · you keep driving your vehicle', 'sw': '10% kwa mwezi · miezi 3 · unaendelea kutumia gari lako'},
  'get_started': {'en': 'Get started', 'sw': 'Anza sasa'},
  'phone_title': {'en': 'Your phone number', 'sw': 'Namba yako ya simu'},
  'phone_hint': {
    'en': 'Use the number linked to your mobile money wallet. It becomes your login.',
    'sw': 'Tumia namba iliyounganishwa na pochi yako ya pesa ya simu. Itakuwa njia yako ya kuingia.',
  },
  'send_code': {'en': 'Send code', 'sw': 'Tuma msimbo'},
  'enter_code': {'en': 'Enter the 6-digit code', 'sw': 'Weka msimbo wa tarakimu 6'},
  'nida_name': {'en': 'Full name exactly as on NIDA', 'sw': 'Jina kamili kama lilivyo kwenye NIDA'},
  'continue': {'en': 'Continue', 'sw': 'Endelea'},
  'home': {'en': 'Home', 'sw': 'Nyumbani'},
  'loans': {'en': 'My loans', 'sw': 'Mikopo yangu'},
  'start_application': {'en': 'Start application', 'sw': 'Anza maombi'},
  'continue_application': {'en': 'Continue application', 'sw': 'Endelea na maombi'},
  'request_cash': {'en': 'Request cash', 'sw': 'Omba pesa'},
  'available_limit': {'en': 'Available limit', 'sw': 'Kikomo kinachopatikana'},
  'sign_contract': {'en': 'Read & sign contract', 'sw': 'Soma na saini mkataba'},
  'sign_out': {'en': 'Sign out', 'sw': 'Toka'},
  'submit': {'en': 'Submit application', 'sw': 'Wasilisha maombi'},
};

String t(String key) => _strings[key]?[Session.instance.language] ?? _strings[key]?['en'] ?? key;
