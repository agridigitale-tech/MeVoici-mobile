import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mevoici/catalog.dart';
import 'package:mevoici/location.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mevoici/main.dart';

/// Charge les vraies polices (Plus Jakarta Sans + Material Icons) au lieu
/// de la police de test Ahem, pour des captures fidèles.
Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in manifest) {
    final loader = FontLoader(f['family'] as String);
    for (final a in f['fonts'] as List) {
      loader.addFont(rootBundle.load(a['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _settleImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  test('suggest : accents ignorés, début de nom en premier', () {
    expect(suggest('').length, 5);
    expect(suggest('  ').first.name, 'Beurre de karité');
    expect(suggest('MIEL').map((p) => p.name), [
      'Miel naturel',
      'Miel en rayon',
    ]);
    expect(suggest('sechE').single.name, 'Bissap séché');
    expect(
      suggest('de').first.name,
      'Jus de mangue',
    ); // début de mot, ordre du catalogue
    expect(suggest('zzz'), isEmpty);
    expect(formatLikes(1240), '1,2 k');
    expect(formatLikes(312), '312');
  });

  test('rankFor / promosFor : proximité puis popularité', () {
    final tg = rankFor(catalog, country: 'TG', city: 'Kara').map((p) => p.name);
    expect(tg.take(2), [
      'Canari en terre cuite',
      'Miel naturel',
    ]); // ville, puis pays
    expect(tg.elementAt(2), 'Beurre de karité'); // puis le plus aimé ailleurs
    expect(rankFor(catalog).first.name, 'Beurre de karité');
    expect(
      promosFor('TG').map((p) => p.title),
      contains('Miel naturel\nde Kpalimé'),
    );
    expect(
      promosFor('SN').map((p) => p.title),
      isNot(contains('Miel naturel\nde Kpalimé')),
    );
    expect(promosFor(null).length, promos.length);
  });

  testWidgets(
    'Onboarding déjà vu : accueil direct, ville gardée, choix d\'une autre ville',
    (tester) async {
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'loc_country': 'TG',
        'loc_city': 'Lomé',
        'loc_manual': true,
      });
      userLocation.load(await SharedPreferences.getInstance());

      await tester.pumpWidget(const MeVoiciApp(showOnboarding: false));
      await tester.pumpAndSettle();
      expect(find.text('Commencer'), findsNothing);
      expect(
        tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
        isFalse,
      );
      expect(find.text('Lomé'), findsOneWidget);
      expect(find.text('Populaires au Togo'), findsOneWidget);

      await tester.tap(find.text('Lomé'));
      await tester.pumpAndSettle();
      expect(find.text('Où êtes-vous ?'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Sénégal'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Sénégal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dakar'));
      await tester.pumpAndSettle();
      await _settleImages(tester);
      expect(find.text('Dakar'), findsOneWidget);
      expect(find.text('Populaires au Sénégal'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getString('loc_city'),
        'Dakar',
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/2d_senegal.png'),
      );
    },
  );

  testWidgets('Onboarding -> Accueil -> Recherche (captures)', (tester) async {
    // iPhone 14 : 390x844 pt, encoche 47, barre home 34.
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    userLocation.load(
      await SharedPreferences.getInstance(),
    ); // état global remis à zéro entre tests
    await tester.pumpWidget(const MeVoiciApp());
    await _settleImages(tester);
    expect(find.text('Commencer'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/1_onboarding.png'),
    );

    await tester.tap(find.text('Commencer'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_done'), isTrue);
    await _settleImages(tester);
    expect(find.text('Produits populaires'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/2_accueil.png'),
    );

    // Complétion : champ vide = plus aimés, saisie = correspondances.
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Suggestions pour vous'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'mie');
    await tester.pumpAndSettle();
    await _settleImages(tester);
    expect(find.text('Miel en rayon', findRichText: true), findsWidgets);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/2b_completion.png'),
    );
    await tester.tap(find.text('Miel en rayon', findRichText: true).last);
    await tester.pumpAndSettle();
    expect(find.text('Suggestions pour vous'), findsNothing);
    expect(
      find.text('Miel en rayon'),
      findsWidgets,
    ); // sélection écrite dans le champ

    // Tap hors de la barre : la liste se ferme.
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(
      find.text('Suggestions pour vous'),
      findsNothing,
    ); // texte présent => correspondances
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Suggestions pour vous'), findsOneWidget);
    await tester.tapAt(const Offset(40, 580)); // zone neutre
    await tester.pumpAndSettle();
    expect(find.text('Suggestions pour vous'), findsNothing);

    // Bouton scan : carte superposée (pas de caméra en test => message + galerie).
    await tester.tap(find.byTooltip('Rechercher par image'));
    await tester.pumpAndSettle();
    expect(find.text('Scanner un produit'), findsOneWidget);
    expect(find.text('Galerie'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/2c_scan.png'),
    );
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.text('Scanner un produit'), findsNothing);

    // Like : compteur +1.
    await tester.scrollUntilVisible(
      find.text('978'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('978'));
    await tester.pumpAndSettle();
    expect(find.text('979'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Voir tout'),
      -200,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voir tout'));
    await tester.pumpAndSettle();
    await _settleImages(tester);
    expect(find.text('Voir mon panier (2)'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/3_recherche.png'),
    );
  });
}
