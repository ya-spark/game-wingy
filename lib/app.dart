import 'package:flutter/material.dart';
import 'package:game_wingy/wingy.dart';

import 'core/services.dart';
import 'core/wingy_host.dart';
import 'ui/routes.dart';

class GameApp extends StatelessWidget {
  const GameApp({super.key, required this.services});
  final Services services;

  @override
  Widget build(BuildContext context) {
    final cfg = services.config;
    final seed = Color(cfg.themeSeedColor);
    return ServicesScope(
      services: services,
      // The game (game_wingy) asks this app for profile, ads, share and so on through this.
      child: WingyServicesScope(
        services: WingyServicesAdapter(services),
        child: MaterialApp(
          title: cfg.displayName,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: seed,
              brightness: cfg.themeDark ? Brightness.dark : Brightness.light,
            ).copyWith(surface: cfg.themeDark ? const Color(0xFF0F2430) : null),
          ),
          initialRoute: AppRoutes.home,
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    );
  }
}
