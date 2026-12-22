import 'package:flutter/material.dart';
import '../services/offline_storage_service.dart';

class AppSettings extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.dark;
  bool _pushNotificationsEnabled = true;
  String _readingTransitionMode = 'Horizontal Swipe'; // 'Horizontal Swipe', 'Vertical Scroll', 'Buttons'

  AppSettings() {
    loadSavedSettings();
  }

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get pushNotificationsEnabled => _pushNotificationsEnabled;
  String get readingTransitionMode => _readingTransitionMode;

  Future<void> loadSavedSettings() async {
    final saved = await OfflineStorageService.loadSettings();
    _themeMode = (saved['isDark'] as bool? ?? true) ? ThemeMode.dark : ThemeMode.light;
    _pushNotificationsEnabled = saved['pushNotif'] as bool? ?? true;
    _readingTransitionMode = saved['transitionMode'] as String? ?? 'Horizontal Swipe';
    notifyListeners();
  }

  void toggleTheme(bool isDark) {
    _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    _persist();
  }

  void togglePushNotifications(bool enabled) {
    _pushNotificationsEnabled = enabled;
    notifyListeners();
    _persist();
  }

  void setReadingTransitionMode(String mode) {
    _readingTransitionMode = mode;
    notifyListeners();
    _persist();
  }

  void _persist() {
    OfflineStorageService.saveSettings(
      isDark: isDarkMode,
      pushNotif: _pushNotificationsEnabled,
      transitionMode: _readingTransitionMode,
    );
  }
}
