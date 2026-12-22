import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/novel.dart';

class OfflineStorageService {
  static const String _novelsKey = 'offline_novels_v1';
  static const String _bookmarksKey = 'offline_bookmarks_v1';
  static const String _statusesKey = 'offline_reading_statuses_v1';
  static const String _themeKey = 'app_theme_mode_v1';
  static const String _notifKey = 'app_push_notif_v1';
  static const String _transitionKey = 'app_reading_transition_v1';

  // Save list of novels to SharedPreferences
  static Future<void> saveNovels(List<Novel> novels) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String encoded = jsonEncode(novels.map((n) => n.toMap()).toList());
      await prefs.setString(_novelsKey, encoded);
    } catch (e) {
      debugPrint('Error saving novels to offline storage: $e');
    }
  }

  // Load cached novels from SharedPreferences
  static Future<List<Novel>> loadNovels() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonString = prefs.getString(_novelsKey);
      if (jsonString == null || jsonString.isEmpty) return [];

      final List<dynamic> decoded = jsonDecode(jsonString);
      return decoded.map((map) => Novel.fromMap(Map<String, dynamic>.from(map as Map))).toList();
    } catch (e) {
      debugPrint('Error loading novels from offline storage: $e');
      return [];
    }
  }

  // Save Bookmarks map
  static Future<void> saveBookmarks(Map<String, bool> bookmarks) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_bookmarksKey, jsonEncode(bookmarks));
    } catch (e) {
      debugPrint('Error saving bookmarks: $e');
    }
  }

  // Load Bookmarks map
  static Future<Map<String, bool>> loadBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonString = prefs.getString(_bookmarksKey);
      if (jsonString == null || jsonString.isEmpty) return {};
      final Map<String, dynamic> decoded = jsonDecode(jsonString);
      return decoded.map((key, val) => MapEntry(key, val as bool));
    } catch (e) {
      return {};
    }
  }

  // Save Reading Statuses
  static Future<void> saveStatuses(Map<String, String> statuses) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_statusesKey, jsonEncode(statuses));
    } catch (e) {
      debugPrint('Error saving statuses: $e');
    }
  }

  // Load Reading Statuses
  static Future<Map<String, String>> loadStatuses() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonString = prefs.getString(_statusesKey);
      if (jsonString == null || jsonString.isEmpty) return {};
      final Map<String, dynamic> decoded = jsonDecode(jsonString);
      return decoded.map((key, val) => MapEntry(key, val.toString()));
    } catch (e) {
      return {};
    }
  }

  // Save Settings
  static Future<void> saveSettings({
    required bool isDark,
    required bool pushNotif,
    required String transitionMode,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themeKey, isDark);
      await prefs.setBool(_notifKey, pushNotif);
      await prefs.setString(_transitionKey, transitionMode);
    } catch (e) {
      debugPrint('Error saving app settings: $e');
    }
  }

  // Load Settings
  static Future<Map<String, dynamic>> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return {
        'isDark': prefs.getBool(_themeKey) ?? true,
        'pushNotif': prefs.getBool(_notifKey) ?? true,
        'transitionMode': prefs.getString(_transitionKey) ?? 'Horizontal Swipe',
      };
    } catch (e) {
      return {
        'isDark': true,
        'pushNotif': true,
        'transitionMode': 'Horizontal Swipe',
      };
    }
  }
}
