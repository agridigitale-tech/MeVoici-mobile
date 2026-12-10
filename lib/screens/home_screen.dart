import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../catalog.dart';
import '../location.dart';
import '../theme.dart';
import '../widgets/location_picker.dart';
import '../widgets/product_card.dart';
import '../widgets/product_search_bar.dart';
import '../widgets/promo_carousel.dart';
import '../widgets/scan_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scanKey = GlobalKey();
  final _searchKey = GlobalKey();
  Uint8List? _photo;
  ImageSearchResult? _result;
  int _searchId = 0; // ignore les réponses d'une photo remplacée entre-temps

  @override
  void initState() {
    super.initState();
    userLocation
        .detect(); // sans effet si l'utilisateur a choisi sa ville à la main
  }

  Rect _rectOf(GlobalKey key) {
    final box = key.currentContext!.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _scan() async {
    final bytes = await showScanCard(
      context,
      origin: _rectOf(_scanKey),
      target: _rectOf(_searchKey),
    );
    if (bytes == null || !mounted) return;
    final id = ++_searchId;
    setState(() {
      _photo = bytes;
      _result = null;
    });
    final result = await searchByImage(
      bytes,
      country: userLocation.countryCode,
      city: userLocation.city,
    );
    if (mounted && id == _searchId) setState(() => _result = result);
  }

  void _clearPhoto() => setState(() {
    _searchId++;
    _photo = null;
    _result = null;
  });

  @override
  Widget build(BuildContext context) {
    void openSearch() => Navigator.pushNamed(context, '/search');
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: userLocation,
          builder: (context, _) => Column(
            children: [
              _Header(scanKey: _scanKey, onScan: _scan),
              // Fixe en haut : la recherche reste visible pendant le défilement.
              Padding(
                key: _searchKey,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: ProductSearchBar(
                  onSelected: (_) {}, // TODO: ouvrir la page détail produit.
                  onSubmitted: (_) => openSearch(),
                  photo: _photo,
                  analyzing: _photo != null && _result == null,
                  onClearPhoto: _clearPhoto,
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _photo != null
                      ? _ImageResults(
                          key: const ValueKey('photo'),
                          result: _result,
                        )
                      : _Discover(
                          key: const ValueKey('discover'),
                          onSeeAll: openSearch,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const _BottomNav(),
    );
  }
}

/// Contenu habituel : bannières du pays, catégories, produits classés par proximité.
class _Discover extends StatelessWidget {
  final VoidCallback onSeeAll;
  const _Discover({super.key, required this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    final country = userLocation.country;
    final products = rankFor(
      catalog,
      country: userLocation.countryCode,
      city: userLocation.city,
    );
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 4)),
        SliverToBoxAdapter(
          child: PromoCarousel(items: promosFor(userLocation.countryCode)),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 22)),
        const SliverToBoxAdapter(child: _Categories()),
        const SliverToBoxAdapter(child: SizedBox(height: 22)),
        SliverToBoxAdapter(
          child: _SectionTitle(
            country == null
                ? 'Produits populaires'
                : 'Populaires ${country.inName}',
            action: TextButton.icon(
              onPressed: onSeeAll,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right_rounded, size: 20),
              label: const Text(
                'Voir tout',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
              ),
              style: TextButton.styleFrom(foregroundColor: AppColors.green),
            ),
          ),
        ),
        _ProductGrid(products),
      ],
    );
  }
}

/// Résultats de la recherche par photo, sur le même écran.
class _ImageResults extends StatelessWidget {
  final ImageSearchResult? result;
  const _ImageResults({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final r = result;
    final found = r != null && r.matches.isNotEmpty;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _SectionTitle(
            r == null
                ? 'Analyse en cours…'
                : (found ? 'Produits trouvés' : 'Aucun produit identique'),
            subtitle: r == null || found
                ? null
                : 'Voici des produits qui pourraient correspondre.',
          ),
        ),
        if (r == null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            sliver: SliverGrid.builder(
              gridDelegate: _gridDelegate,
              itemCount: 4,
              itemBuilder: (_, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.field,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(width: 110, height: 14, color: AppColors.field),
                  const SizedBox(height: 26),
                ],
              ),
            ),
          )
        else
          _ProductGrid(found ? r.matches : r.similar),
      ],
    );
  }
}

const _gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 2,
  crossAxisSpacing: 8,
  mainAxisSpacing: 12,
  childAspectRatio: 0.74,
);

class _ProductGrid extends StatelessWidget {
  final List<Product> products;
  const _ProductGrid(this.products);

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      sliver: SliverGrid.builder(
        gridDelegate: _gridDelegate,
        itemCount: products.length,
        itemBuilder: (_, i) => ProductCard(product: products[i]),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;
  const _SectionTitle(this.title, {this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12, action == null ? 8 : 0, 4, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.textSoft,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final GlobalKey scanKey;
  final VoidCallback onScan;
  const _Header({required this.scanKey, required this.onScan});

  @override
  Widget build(BuildContext context) {
    final detecting = userLocation.status == LocationStatus.detecting;
    final label =
        userLocation.label ??
        (detecting ? 'Localisation…' : 'Choisir ma ville');
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 14, 6),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () => showLocationPicker(context),
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on,
                        color: AppColors.green,
                        size: 26,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (detecting)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.green,
                          ),
                        )
                      else
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.green,
                          size: 22,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.notifications_none_rounded, size: 29),
          const SizedBox(width: 14),
          // Icône « scanner » : coins + barre centrale. Ouvre la carte de scan.
          IconButton(
            key: scanKey,
            tooltip: 'Rechercher par image',
            onPressed: onScan,
            icon: SizedBox(
              width: 28,
              height: 28,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(Icons.crop_free_rounded, size: 30),
                  Container(width: 13, height: 2.2, color: AppColors.text),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories();

  static const _items = [
    ('cat_agro', 'Agro\nalimentaire'),
    ('cat_cosmetique', 'Cosmétique\nnaturel'),
    ('cat_artisanat', 'Artisanat'),
    ('cat_elevage', 'Élevage'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (img, label) in _items)
            Expanded(
              child: Column(
                children: [
                  ClipOval(
                    child: Image.asset(
                      'assets/images/$img.jpg',
                      width: 68,
                      height: 68,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              const _NavItem(
                icon: Icons.home_rounded,
                label: 'Accueil',
                active: true,
              ),
              const _NavItem(
                icon: Icons.grid_view_outlined,
                label: 'Catégories',
                custom: _FourDots(),
              ),
              _NavItem(
                icon: Icons.shopping_cart_outlined,
                label: 'Panier',
                badge: '2',
                onTap: () => Navigator.pushNamed(context, '/search'),
              ),
              const _NavItem(
                icon: Icons.person_outline_rounded,
                label: 'Compte',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final String? badge;
  final Widget? custom;
  final VoidCallback? onTap;
  const _NavItem({
    required this.icon,
    required this.label,
    this.active = false,
    this.badge,
    this.custom,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.green : const Color(0xFF5E5E5E);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                custom ?? Icon(icon, size: 29, color: color),
                if (badge != null)
                  Positioned(
                    right: -7,
                    top: -5,
                    child: Container(
                      width: 17,
                      height: 17,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.badge,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        badge!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: color,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icône « Catégories » de la maquette : 4 cercles vides.
class _FourDots extends StatelessWidget {
  const _FourDots();

  @override
  Widget build(BuildContext context) {
    Widget c() => Container(
      width: 11,
      height: 11,
      margin: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF5E5E5E), width: 1.8),
      ),
    );
    return SizedBox(
      width: 29,
      height: 29,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [c(), c()],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [c(), c()],
          ),
        ],
      ),
    );
  }
}
