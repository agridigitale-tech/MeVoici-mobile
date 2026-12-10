import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'theme.dart';

class Product {
  final String name;
  final int likes;
  final String image;
  final String country; // code ISO du pays du producteur (UEMOA)
  final String city;
  const Product(this.name, this.likes, this.image, this.country, this.city);
}

// Données factices : à remplacer par la base produits.
const catalog = [
  Product('Miel naturel', 1240, 'assets/images/miel.jpg', 'TG', 'Kpalimé'),
  Product(
    'Jus de mangue',
    864,
    'assets/images/jus_mangue.jpg',
    'ML',
    'Sikasso',
  ),
  Product('Poivre de Guinée', 312, 'assets/images/poivre.jpg', 'CI', 'Abidjan'),
  Product('Bissap séché', 978, 'assets/images/bissap.jpg', 'SN', 'Kaolack'),
  Product(
    'Miel en rayon',
    455,
    'assets/images/miel_rayon.jpg',
    'BJ',
    'Parakou',
  ),
  Product(
    'Farine de maïs',
    203,
    'assets/images/farine_mais.jpg',
    'BF',
    'Bobo-Dioulasso',
  ),
  Product(
    'Beurre de karité',
    1530,
    'assets/images/cat_cosmetique.jpg',
    'BF',
    'Koudougou',
  ),
  Product(
    'Canari en terre cuite',
    147,
    'assets/images/cat_artisanat.jpg',
    'TG',
    'Kara',
  ),
];

/// Classe pour un client : même ville d'abord, puis même pays, puis le reste
/// de l'UEMOA ; à égalité, les plus aimés. Sans lieu connu : popularité seule.
List<Product> rankFor(
  Iterable<Product> items, {
  String? country,
  String? city,
}) {
  int near(Product p) => p.country != country ? 2 : (p.city == city ? 0 : 1);
  return [...items]..sort((a, b) {
    final d = near(a).compareTo(near(b));
    return d != 0 ? d : b.likes.compareTo(a.likes);
  });
}

/// Ramène une lettre accentuée à sa base sans changer la longueur,
/// pour que les index de correspondance restent valides sur le texte d'origine.
String fold(String s) {
  const from = 'àâäáãèéêëìíîïòóôöõùúûüçñÿœ';
  const to = 'aaaaaeeeeiiiiooooouuuucnyo';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  return b.toString();
}

/// Suggestions de la barre de recherche : populaires si vide, sinon
/// correspondances (début de mot d'abord).
List<Product> suggest(
  String query, {
  int limit = 6,
  String? country,
  String? city,
}) {
  final q = fold(query.trim());
  if (q.isEmpty) {
    return rankFor(catalog, country: country, city: city).take(5).toList();
  }
  int rank(Product p) {
    final n = fold(p.name);
    if (n.startsWith(q)) return 0;
    if (n.contains(' $q')) return 1;
    return 2;
  }

  final hits = catalog.where((p) => fold(p.name).contains(q)).toList()
    ..sort((a, b) => rank(a).compareTo(rank(b)));
  return hits.take(limit).toList();
}

String formatLikes(int n) =>
    n < 1000 ? '$n' : '${(n / 1000).toStringAsFixed(1).replaceAll('.', ',')} k';

enum PromoKind { presentation, promotion, nouveau, campagne }

class Promo {
  final PromoKind kind;
  final String label;
  final String title;
  final String subtitle;
  final String cta;
  final String image;
  final Color background;
  final Color foreground;
  final List<String> countries; // vide = toute l'UEMOA
  const Promo({
    this.countries = const [],
    required this.kind,
    required this.label,
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.image,
    required this.background,
    required this.foreground,
  });
}

// Bannières choisies par le vendeur / l'admin : factices pour l'instant.
const promos = [
  Promo(
    kind: PromoKind.presentation,
    label: 'Producteurs locaux',
    title: 'Le goût d\'ici\nà prix doux',
    subtitle: 'Savoir-faire africain',
    cta: 'Découvrir',
    image: 'assets/images/banner.jpg',
    background: AppColors.lightGreen,
    foreground: AppColors.text,
  ),
  Promo(
    kind: PromoKind.promotion,
    countries: ['TG'],
    label: 'Promotion −20 %',
    title: 'Miel naturel\nde Kpalimé',
    subtitle: "Jusqu'au 31 décembre",
    cta: 'En profiter',
    image: 'assets/images/miel.jpg',
    background: AppColors.badge,
    foreground: Colors.white,
  ),
  Promo(
    kind: PromoKind.nouveau,
    label: 'Nouveau produit',
    title: 'Jus de mangue\npressé du jour',
    subtitle: 'Sans sucre ajouté',
    cta: 'Voir le produit',
    image: 'assets/images/jus_mangue.jpg',
    background: AppColors.green,
    foreground: Colors.white,
  ),
  Promo(
    kind: PromoKind.campagne,
    label: 'Campagne',
    title: 'La semaine\ndu bissap',
    subtitle: 'Producteurs de Kaolack',
    cta: 'Participer',
    image: 'assets/images/bissap.jpg',
    background: AppColors.text,
    foreground: Colors.white,
  ),
  Promo(
    kind: PromoKind.promotion,
    countries: ['BF', 'ML', 'NE'],
    label: 'Promotion −15 %',
    title: 'Beurre de karité\nde Koudougou',
    subtitle: 'Pressé à la main',
    cta: 'En profiter',
    image: 'assets/images/cat_cosmetique.jpg',
    background: AppColors.badge,
    foreground: Colors.white,
  ),
];

/// Bannières visibles dans le pays du client (toutes si pays inconnu).
List<Promo> promosFor(String? country) => promos
    .where(
      (p) =>
          country == null ||
          p.countries.isEmpty ||
          p.countries.contains(country),
    )
    .toList();

class ImageSearchResult {
  final List<Product> matches; // produits reconnus sur la photo
  final List<Product> similar; // repli : suggestions proches
  const ImageSearchResult(this.matches, this.similar);
}

/// Recherche par image.
// shortcut: aucune reconnaissance réelle, renvoie toujours 0 correspondance et des suggestions classées par lieu ; brancher l'API de recherche visuelle quand la base existera.
Future<ImageSearchResult> searchByImage(
  Uint8List image, {
  String? country,
  String? city,
}) async {
  await Future<void>.delayed(const Duration(milliseconds: 1600));
  return ImageSearchResult(
    const [],
    rankFor(catalog, country: country, city: city).take(6).toList(),
  );
}
