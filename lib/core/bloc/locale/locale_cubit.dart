import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../services/audio_preferences_service.dart';

/// Manages the app-wide locale, persisting it between sessions.
class LocaleCubit extends Cubit<Locale> {
  final AudioPreferencesService _prefs;

  LocaleCubit(this._prefs) : super(Locale(_prefs.appLocale));

  void setLocale(String languageCode) {
    final safeCode =
        AudioPreferencesService.supportedLocales.contains(languageCode)
        ? languageCode
        : 'ar';
    _prefs.saveAppLocale(safeCode);
    emit(Locale(safeCode));
  }

  bool get isArabic => state.languageCode == 'ar';
  bool get isEnglish => state.languageCode == 'en';
  bool get isIndonesian => state.languageCode == 'id';
}
