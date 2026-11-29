import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chopel_app/theme/app_theme.dart';
import 'package:flutter/material.dart';

class ThemeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    _loadTheme();
    return AppTheme.isLight ? ThemeMode.light : ThemeMode.dark;
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final isLight = prefs.getBool('isLightMode') ?? false;
    if (isLight) {
      AppTheme.setLightMode();
      state = ThemeMode.light;
    } else {
      AppTheme.setDarkMode();
      state = ThemeMode.dark;
    }
  }

  Future<void> toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();
    if (state == ThemeMode.dark) {
      AppTheme.setLightMode();
      state = ThemeMode.light;
      await prefs.setBool('isLightMode', true);
    } else {
      AppTheme.setDarkMode();
      state = ThemeMode.dark;
      await prefs.setBool('isLightMode', false);
    }
  }
}

final themeProvider = NotifierProvider<ThemeNotifier, ThemeMode>(() {
  return ThemeNotifier();
});
