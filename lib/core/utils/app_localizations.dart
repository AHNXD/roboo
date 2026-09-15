// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppLocalizations {
  final Locale? locale;
  AppLocalizations({this.locale});
  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  late Map<String, String> _localizedString;

  Future loadJsonLanguage() async {
    String jsonString = await rootBundle.loadString(
      "assets/lang/${locale!.languageCode}.json",
    );
    Map<String, dynamic> jsonMap = json.decode(jsonString);
    _localizedString = jsonMap.map((key, value) {
      return MapEntry(key, value.toString());
    });
  }

  /// English sentences the backend sends instead of translation keys, mapped
  /// to the key that says the same thing. It ignores `Accept-Language` for
  /// these — verified: `coupons/apply` answers "Invalid coupon code" whether
  /// the header says `ar` or `en` — so the app has to do the translating.
  ///
  /// Every entry was observed on the live API; add to it when a new one turns
  /// up rather than letting it fall through to the generic message below.
  static const Map<String, String> serverMessageKeys = {
    'Invalid coupon code': 'coupon_invalid',
    'Resource not found': 'notFound',
    'Validation failed': 'validationError',
    'Unauthenticated': 'unauthenticated',
    'Your cart is empty.': 'cart_is_empty',
    'You have already taken this course quiz. Only one attempt is allowed.':
        'quiz_already_solved',
    'Access denied. Please purchase the course to view this lesson.':
        'lesson_locked',
  };

  String translate(String key) {
    final direct = _localizedString[key];
    if (direct != null) return direct;

    final mapped = serverMessageKeys[key];
    if (mapped != null) return _localizedString[mapped] ?? mapped;

    // A sentence the app has no translation for. Translation keys never
    // contain a space, so a space means prose from the server. English users
    // can read it as it is; anyone else gets the generic message rather than
    // a language they did not choose.
    final isProse = key.contains(' ');
    if (isProse && locale?.languageCode != 'en') {
      return _localizedString['error_tryAgain'] ?? key;
    }

    return key;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return ["en", "ar"].contains(locale.languageCode);
  }

  @override
  Future<AppLocalizations> load(Locale locale) async {
    AppLocalizations localizations = AppLocalizations(locale: locale);
    await localizations.loadJsonLanguage();
    return localizations;
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

extension TranslateX on String {
  String tr(BuildContext context) {
    return AppLocalizations.of(context)!.translate(this);
  }
}
