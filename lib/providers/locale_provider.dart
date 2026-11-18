import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';

/// The two UI languages (Settings → Language).
const supportedAppLocales = [Locale('en'), Locale('fr')];

/// What to show when the user hasn't chosen: the device language if it's
/// English or French, otherwise English.
Locale resolveAppLocale(Locale? chosen, Iterable<Locale> deviceLocales) {
  if (chosen != null) return chosen;
  for (final device in deviceLocales) {
    for (final supported in supportedAppLocales) {
      if (device.languageCode == supported.languageCode) return supported;
    }
  }
  return supportedAppLocales.first;
}

/// The language explicitly chosen in Settings, or null to follow the device.
/// Persisted per device in SharedPreferences, so it survives restarts and
/// applies on the Login screen before anyone signs in.
class LocaleController extends StateNotifier<Locale?> {
  LocaleController() : super(null) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(AppConstants.localePrefKey);
      if (code != null && mounted && supportedAppLocales.any((l) => l.languageCode == code)) {
        state = Locale(code);
      }
    } catch (_) {
      // Storage unavailable: keep following the device language.
    }
  }

  Future<void> setLocale(Locale locale) async {
    state = locale;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.localePrefKey, locale.languageCode);
    } catch (_) {
      // Best effort: the choice still applies for this session.
    }
  }
}

final localeProvider = StateNotifierProvider<LocaleController, Locale?>((ref) => LocaleController());
