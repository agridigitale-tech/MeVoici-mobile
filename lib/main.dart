import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'location.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/search_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  final prefs = await SharedPreferences.getInstance();
  userLocation.load(prefs);
  runApp(
    MeVoiciApp(showOnboarding: !(prefs.getBool(onboardingDoneKey) ?? false)),
  );
}

class MeVoiciApp extends StatelessWidget {
  final bool showOnboarding;
  const MeVoiciApp({super.key, this.showOnboarding = true});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Me Voici',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Une seule route au départ : avec initialRoute '/home', Flutter empilerait aussi '/' (l'onboarding) dessous.
      onGenerateInitialRoutes: (_) => [
        MaterialPageRoute(
          settings: RouteSettings(name: showOnboarding ? '/' : '/home'),
          builder: (_) =>
              showOnboarding ? const OnboardingScreen() : const HomeScreen(),
        ),
      ],
      routes: {
        '/': (_) => const OnboardingScreen(),
        '/home': (_) => const HomeScreen(),
        '/search': (_) => const SearchScreen(),
      },
    );
  }
}
