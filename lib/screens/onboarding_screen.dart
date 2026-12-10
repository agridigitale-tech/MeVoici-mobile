import 'package:flutter/material.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';

const onboardingDoneKey = 'onboarding_done';

/// L'onboarding ne s'affiche qu'au premier lancement.
Future<void> completeOnboarding(BuildContext context) async {
  await (await SharedPreferences.getInstance()).setBool(
    onboardingDoneKey,
    true,
  );
  if (context.mounted) Navigator.pushReplacementNamed(context, '/home');
}

/// Écran 1. La photo découpée contient la scène sous la carte « Qualité
/// garantie » : tout est placé en pixels maquette (largeur 418) × [s] pour
/// rester aligné sur la photo.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.sizeOf(context).width / 418;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Positioned(
            top: 50 * s,
            left: 0,
            right: 0,
            height: 733 * s,
            child: Image.asset(
              'assets/images/onboarding_bg.jpg',
              fit: BoxFit.fill,
            ),
          ),
          // Logo
          Positioned(
            top: 73 * s,
            left: 22 * s,
            child: Row(
              children: [
                Image.asset(
                  'assets/images/logo.jpg',
                  width: 38 * s,
                  height: 38 * s,
                ),
                SizedBox(width: 8 * s),
                Text(
                  'Me Voici',
                  style: TextStyle(
                    fontSize: 16.5 * s,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
          ),
          // Skip
          Positioned(
            top: 68 * s,
            right: 25 * s,
            child: GestureDetector(
              onTap: () => completeOnboarding(context),
              child: Container(
                height: 40 * s,
                padding: EdgeInsets.symmetric(horizontal: 19 * s),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20 * s),
                  boxShadow: const [
                    BoxShadow(color: Color(0x0F000000), blurRadius: 8),
                  ],
                ),
                child: Text(
                  'Skip',
                  style: TextStyle(
                    fontSize: 15.5 * s,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
          // Titre
          Positioned(
            top: 156 * s,
            left: 24 * s,
            child: Text.rich(
              const TextSpan(
                text: 'Decouvrez\nle meilleur\n',
                children: [
                  TextSpan(
                    text: 'du local',
                    style: TextStyle(color: AppColors.green),
                  ),
                ],
              ),
              style: TextStyle(
                fontSize: 40 * s,
                height: 1.07,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2 * s,
                color: AppColors.text,
              ),
            ),
          ),
          Positioned(
            top: 296 * s,
            left: 24 * s,
            child: Text(
              'Produits agroalimentaires,\ncosmétiques, artisanat...\ndirectement des producteurs africains',
              style: TextStyle(
                fontSize: 16 * s,
                height: 1.5,
                color: AppColors.textSoft,
                letterSpacing: -0.2,
              ),
            ),
          ),
          // Carte Qualité garantie
          Positioned(
            top: 644 * s,
            left: 23 * s,
            width: 320 * s,
            height: 77 * s,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 18 * s),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(39 * s),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 18,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 45 * s,
                    height: 45 * s,
                    decoration: const BoxDecoration(
                      color: AppColors.lightGreen,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.verified_user,
                      color: AppColors.green,
                      size: 27 * s,
                    ),
                  ),
                  SizedBox(width: 14 * s),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Qualité garantie',
                        style: TextStyle(
                          fontSize: 15 * s,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 4 * s),
                      Text(
                        'Soutenez nos producteurs locaux',
                        style: TextStyle(
                          fontSize: 12.5 * s,
                          color: AppColors.textSoft,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Feuille blanche en arc + indicateurs + bouton
          Positioned(
            top: 728 * s,
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipPath(
              clipper: _TopArcClipper(50 * s),
              child: Container(
                color: Colors.white,
                padding: EdgeInsets.only(top: 30 * s),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _dot(AppColors.green, s),
                        _dot(const Color(0xFFDADADA), s),
                        _dot(const Color(0xFFDADADA), s),
                      ],
                    ),
                    const Spacer(),
                    _StartButton(s: s),
                    SizedBox(height: bottomPad + 10 * s),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dot(Color c, double s) => Container(
    margin: EdgeInsets.symmetric(horizontal: 9 * s),
    width: 10 * s,
    height: 10 * s,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );
}

class _StartButton extends StatelessWidget {
  final double s;
  const _StartButton({required this.s});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => completeOnboarding(context),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 38 * s),
        width: double.infinity,
        height: 72 * s,
        decoration: BoxDecoration(
          color: AppColors.green,
          borderRadius: BorderRadius.circular(36 * s),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              'Commencer',
              style: TextStyle(
                color: Colors.white,
                fontSize: 21 * s,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            Positioned(
              right: 16 * s,
              child: Container(
                width: 50 * s,
                height: 50 * s,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 32 * s,
                  color: AppColors.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bord supérieur en arc : plus haut au centre, comme la maquette.
class _TopArcClipper extends CustomClipper<Path> {
  final double depth;
  _TopArcClipper(this.depth);

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, depth)
    ..quadraticBezierTo(size.width / 2, -depth, size.width, depth)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_TopArcClipper old) => old.depth != depth;
}
