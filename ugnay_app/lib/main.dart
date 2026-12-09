import 'dart:async';

import 'package:flutter/material.dart';

import 'api_client.dart';
import 'push_notifications.dart';
import 'screens/landing_screen.dart';
import 'screens/splash_screen.dart';
import 'ui/tokens.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // If the token can't be refreshed (expired session, suspended account),
  // send the user back to the landing screen.
  onSessionExpired = () {
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LandingScreen()),
      (route) => false,
    );
  };
  runApp(const UgnayApp());
  unawaited(PushNotificationService.init(navigatorKey));
}

class UgnayApp extends StatelessWidget {
  const UgnayApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: FinColors.blue,
      primary: FinColors.blue,
      surface: Colors.white,
    );

    return MaterialApp(
      title: 'Ugnay',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colorScheme,
        useMaterial3: true,
        scaffoldBackgroundColor: FinColors.page,
        appBarTheme: const AppBarTheme(
          backgroundColor: FinColors.page,
          foregroundColor: FinColors.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: Colors.white,
          selectedColor: FinColors.blueSoft,
          checkmarkColor: FinColors.blue,
          side: const BorderSide(color: FinColors.border),
          shape: const StadiumBorder(),
          labelStyle: const TextStyle(color: FinColors.ink, fontSize: 13),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: FinColors.blue,
        ),
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return FinColors.blue;
            return null;
          }),
          side: const BorderSide(color: FinColors.faint, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return Colors.white;
            return FinColors.muted;
          }),
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return FinColors.blue;
            return FinColors.neutralSoft;
          }),
          trackOutlineColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return FinColors.blue;
            return FinColors.border;
          }),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: FinColors.navy,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}