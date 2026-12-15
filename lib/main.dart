import 'dart:async';

import 'package:flutter/material.dart';
import 'package:azkaralyoum/screens/splash_screen.dart';
import 'package:azkaralyoum/utils/ads_helper.dart';
import 'package:azkaralyoum/utils/app_colors.dart';
import 'package:azkaralyoum/utils/theme_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(AdsHelper.ensureInitialized());

  final themeController = ThemeController();
  runApp(AzkarApp(themeController: themeController));

  unawaited(themeController.load());
}

class AzkarApp extends StatelessWidget {
  const AzkarApp({required this.themeController, super.key});

  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'القرآن الكريم',
        theme: ThemeData(
          primaryColor: AppColors.navy,
          scaffoldBackgroundColor: AppColors.warmPaper,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.navy,
            secondary: AppColors.gold,
            brightness: Brightness.light,
            surface: AppColors.paperSurface,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: AppColors.navy,
            foregroundColor: AppColors.gold,
          ),
          fontFamily: 'Cairo',
        ),
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          primaryColor: AppColors.gold,
          scaffoldBackgroundColor: AppColors.nightNavy,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.navy,
            secondary: AppColors.gold,
            brightness: Brightness.dark,
            surface: AppColors.nightSurface,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: AppColors.navy,
            foregroundColor: AppColors.gold,
          ),
          fontFamily: 'Cairo',
        ),
        themeMode: themeController.themeMode,
        home: SplashScreen(themeController: themeController),
      ),
    );
  }
}
