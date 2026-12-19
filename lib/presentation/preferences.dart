import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class Appearance extends Cubit<ThemeMode> {
  final Future<void> Function(ThemeMode) persist;
  Appearance(super.initialState, this.persist);

  Future<void> choose(ThemeMode mode) async {
    emit(mode);
    await persist(mode);
  }
}

ThemeData orbitTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xff5259d9),
    brightness: brightness,
    primary: dark ? const Color(0xffafb6ff) : const Color(0xff414bcc),
    surface: dark ? const Color(0xff1a2132) : Colors.white,
    onSurface: dark ? const Color(0xffedf0fa) : const Color(0xff162342),
  );
  final background = dark ? const Color(0xff101625) : const Color(0xfff5f6fc);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: scheme.onSurface,
    ),
    cardTheme: CardTheme(
      color: scheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.circular(16),
      ),
    ),
  );
}
