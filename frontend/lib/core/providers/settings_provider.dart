import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User-level display preferences persisted on-device.
@immutable
class AppSettings {
  final Locale locale;
  final double textScale;
  final bool reduceMotion;

  const AppSettings({
    this.locale = const Locale('en'),
    this.textScale = 1.0,
    this.reduceMotion = false,
  });

  bool get isHindi => locale.languageCode == 'hi';

  AppSettings copyWith({
    Locale? locale,
    double? textScale,
    bool? reduceMotion,
  }) =>
      AppSettings(
        locale: locale ?? this.locale,
        textScale: textScale ?? this.textScale,
        reduceMotion: reduceMotion ?? this.reduceMotion,
      );
}

class SettingsController extends StateNotifier<AppSettings> {
  SettingsController() : super(const AppSettings()) {
    _restore();
  }

  bool _loaded = false;

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString('servia_locale');
      final scale = prefs.getDouble('servia_text_scale');
      final motion = prefs.getBool('servia_reduce_motion');
      _loaded = true;
      if (!mounted) return;
      state = state.copyWith(
        locale: lang == 'hi' ? const Locale('hi') : const Locale('en'),
        textScale: (scale ?? 1.0).clamp(0.85, 1.4),
        reduceMotion: motion ?? false,
      );
    } catch (_) {
      _loaded = true;
    }
  }

  bool get loaded => _loaded;

  Future<void> setLocale(Locale locale) async {
    state = state.copyWith(locale: locale);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('servia_locale', locale.languageCode);
    } catch (_) {}
  }

  Future<void> setTextScale(double scale) async {
    final clamped = scale.clamp(0.85, 1.4).toDouble();
    state = state.copyWith(textScale: clamped);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('servia_text_scale', clamped);
    } catch (_) {}
  }

  Future<void> setReduceMotion(bool value) async {
    state = state.copyWith(reduceMotion: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('servia_reduce_motion', value);
    } catch (_) {}
  }
}

final settingsProvider = StateNotifierProvider<SettingsController, AppSettings>(
    (ref) => SettingsController());

/// True when widgets should skip decorative animations either because the user
/// turned on "Reduce motion" in Servia settings or the OS asked for it.
bool motionDisabled(BuildContext context, {AppSettings? settings}) {
  final mq = MediaQuery.maybeOf(context);
  if (mq?.disableAnimations ?? false) return true;
  if (settings?.reduceMotion ?? false) return true;
  return false;
}
