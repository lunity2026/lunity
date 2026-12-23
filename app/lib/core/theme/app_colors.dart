import 'package:flutter/material.dart';

/// LUnity Green & White palette.
///   Deep Teal Green #176F63 · Mint Green #E3F2ED · White #FFFFFF · Light Gray #F5F7F7
class AppColors {
  static const primary = Color(0xFF176F63); // Deep Teal Green: buttons, active icons, links
  static const primaryDark = Color(0xFF0F4F46); // Deeper teal for gradients
  static const primaryLight = Color(0xFF2A8C7D); // Lighter teal for gradients
  static const onPrimary = Colors.white;
  static const primaryContainer = Color(0xFFE3F2ED); // Mint Green: chips, highlights, nav indicator
  static const surface = Colors.white; // White: cards, sheets, nav bar
  static const canvas = Color(0xFFF4F7F6); // Light Gray: page background
  static const surfaceMuted = Color(0xFFE3F2ED); // Mint Green info boxes and loading placeholders
  static const text = Color(0xFF12302B);
  static const textMuted = Color(0xFF5E716D);
  static const outline = Color(0xFFE6EEEB);
  static const success = Color(0xFF1E9E6E); // online dots, "Resolved"
  static const error = Color(0xFFB3261E);
  static const warning = Color(0xFFFFF3D9);
  static const splash = Color(0xFF176F63);
  static const accent = Color(0xFFE0A93B);

  /// Brand gradient for hero headers, the splash and the sign-in screens.
  static const brandGradient = LinearGradient(
    colors: [primaryDark, primary, primaryLight],
    stops: [0, 0.55, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Soft card shadow (matches the chat design).
  static const cardShadow = [
    BoxShadow(color: Color(0x120F3D36), blurRadius: 20, offset: Offset(0, 6)),
  ];
}
