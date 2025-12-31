// providers/theme_provider.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeMode {
  standard,
  glassmorphism,
  calm,
  nature,
  ocean,
  sunset,
}

class ThemeProvider extends ChangeNotifier {
  static const String _themeKey = 'app_theme_mode';
  static const String _themeModeKey = 'app_theme_mode_type';
  
  bool _isDarkMode = false;
  AppThemeMode _themeMode = AppThemeMode.standard;
  bool _isInitialized = false;

  bool get isDarkMode => _isDarkMode;
  AppThemeMode get themeMode => _themeMode;
  bool get isInitialized => _isInitialized;

  ThemeProvider() {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isDarkMode = prefs.getBool(_themeKey) ?? false;
      final themeModeIndex = prefs.getInt(_themeModeKey) ?? 0;
      _themeMode = AppThemeMode.values[themeModeIndex];
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      print('Error loading theme: $e');
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
    await _saveTheme();
  }

  Future<void> setTheme(bool isDark) async {
    if (_isDarkMode != isDark) {
      _isDarkMode = isDark;
      notifyListeners();
      await _saveTheme();
    }
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    if (_themeMode != mode) {
      _themeMode = mode;
      notifyListeners();
      await _saveTheme();
    }
  }

  Future<void> _saveTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themeKey, _isDarkMode);
      await prefs.setInt(_themeModeKey, _themeMode.index);
    } catch (e) {
      print('Error saving theme: $e');
    }
  }

  ThemeData get currentTheme {
    switch (_themeMode) {
      case AppThemeMode.standard:
        return _isDarkMode ? _darkTheme : _lightTheme;
      case AppThemeMode.glassmorphism:
        return _isDarkMode ? _glassDarkTheme : _glassLightTheme;
      case AppThemeMode.calm:
        return _isDarkMode ? _calmDarkTheme : _calmLightTheme;
      case AppThemeMode.nature:
        return _isDarkMode ? _natureDarkTheme : _natureLightTheme;
      case AppThemeMode.ocean:
        return _isDarkMode ? _oceanDarkTheme : _oceanLightTheme;
      case AppThemeMode.sunset:
        return _isDarkMode ? _sunsetDarkTheme : _sunsetLightTheme;
    }
  }

  // ============ STANDARD THEMES (Original - Unchanged) ============
  static final ThemeData _lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: Colors.black,
      secondary: Color(0xFFE0E0E0),
      surface: Colors.white,
      onSurface: Colors.black,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      elevation: 0,
      iconTheme: IconThemeData(color: Colors.black),
      titleTextStyle: TextStyle(
        color: Colors.black,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFFF5F5F5),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: Colors.white,
  );

  static final ThemeData _darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF3C4142),
      secondary: Color(0xFF8B5CF6),
      surface: Color(0xFF000000),
      onSurface: Colors.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF000000),
      elevation: 0,
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFF3C4142),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFF000000),
  );

  // ============ GLASSMORPHISM THEMES ============
  static final ThemeData _glassLightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: Color(0xFF6366F1),
      secondary: Color(0xFF8B5CF6),
      surface: Color(0xFFFAFAFA),
      onSurface: Color(0xFF1F2937),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: const Color.fromARGB(255, 255, 245, 252),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFF1F2937)),
      titleTextStyle: TextStyle(
        color: Color(0xFF1F2937),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: const Color.fromARGB(134, 255, 255, 255).withOpacity(0.7),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withOpacity(0.3), width: 1),
      ),
    ),
    scaffoldBackgroundColor: const Color.fromARGB(255, 255, 245, 252),
  );

  static final ThemeData _glassDarkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF818CF8),
      secondary: Color(0xFFA78BFA),
      surface: Color(0xFF1E1E2E),
      onSurface: Color(0xFFE5E7EB),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0F0F1E),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFFE5E7EB)),
      titleTextStyle: TextStyle(
        color: Color(0xFFE5E7EB),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: const Color(0xFF1E1E2E).withOpacity(0.6),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFF0F0F1E),
  );

  // ============ CALM THEMES ============
  static final ThemeData _calmLightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: Color(0xFF7C9885),
      secondary: Color(0xFFB4C7C9),
      surface: Color(0xFFFFFBF5),
      onSurface: Color(0xFF4A5759),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFFFFBF5),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFF4A5759)),
      titleTextStyle: TextStyle(
        color: Color(0xFF4A5759),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFFF5F1E8),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFFFFFBF5),
  );

  static final ThemeData _calmDarkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF9DB4A0),
      secondary: Color(0xFFC9D8DA),
      surface: Color(0xFF2C3639),
      onSurface: Color(0xFFDDE6E8),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF1F2326),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFFDDE6E8)),
      titleTextStyle: TextStyle(
        color: Color(0xFFDDE6E8),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFF3F4E53),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFF1F2326),
  );

  // ============ NATURE THEMES ============
  static final ThemeData _natureLightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: Color(0xFF4A7C59),
      secondary: Color(0xFF8B9D77),
      surface: Color(0xFFF8FBF6),
      onSurface: Color(0xFF2D3E2F),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFF8FBF6),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFF2D3E2F)),
      titleTextStyle: TextStyle(
        color: Color(0xFF2D3E2F),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFFEDF4E8),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFFF8FBF6),
  );

  static final ThemeData _natureDarkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF6B9D7A),
      secondary: Color(0xFFA5B899),
      surface: Color(0xFF1A2B1F),
      onSurface: Color(0xFFD8E8D5),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0F1912),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFFD8E8D5)),
      titleTextStyle: TextStyle(
        color: Color(0xFFD8E8D5),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFF2A3D2F),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFF0F1912),
  );

  // ============ OCEAN THEMES (Professional) ============
  static final ThemeData _oceanLightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: Color(0xFF2C6E8E),
      secondary: Color(0xFF5B9DBD),
      surface: Color(0xFFF7FBFC),
      onSurface: Color(0xFF1A3D4D),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFF7FBFC),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFF1A3D4D)),
      titleTextStyle: TextStyle(
        color: Color(0xFF1A3D4D),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFFEBF4F6),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFFF7FBFC),
  );

  static final ThemeData _oceanDarkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF4B9AC7),
      secondary: Color(0xFF7BBFD9),
      surface: Color(0xFF0D2938),
      onSurface: Color(0xFFD4E8F0),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF051923),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFFD4E8F0)),
      titleTextStyle: TextStyle(
        color: Color(0xFFD4E8F0),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFF1A3D4D),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFF051923),
  );

  // ============ SUNSET THEMES (Professional) ============
  static final ThemeData _sunsetLightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: Color(0xFFD97643),
      secondary: Color(0xFFE8A75D),
      surface: Color(0xFFFFF9F5),
      onSurface: Color(0xFF4A3426),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFFFF9F5),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFF4A3426)),
      titleTextStyle: TextStyle(
        color: Color(0xFF4A3426),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFFFFF3EB),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFFFFF9F5),
  );

  static final ThemeData _sunsetDarkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFFF0976B),
      secondary: Color(0xFFF5C089),
      surface: Color(0xFF2B1F1A),
      onSurface: Color(0xFFF5E6D8),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF1A110E),
      elevation: 0,
      iconTheme: IconThemeData(color: Color(0xFFF5E6D8)),
      titleTextStyle: TextStyle(
        color: Color(0xFFF5E6D8),
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: const CardThemeData(
      color: Color(0xFF3D2C23),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    scaffoldBackgroundColor: const Color(0xFF1A110E),
  );
}