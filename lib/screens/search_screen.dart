import 'package:flutter/material.dart';

import '../catalog.dart';
import '../location.dart';
import '../theme.dart';
import '../widgets/product_card.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _chips = ['Tous', 'Miel', 'Épices', 'Jus', 'Autres'];
  int _selected = 0;
  final _ctrl = TextEditingController(text: 'Miel');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final items = rankFor(
      catalog,
      country: userLocation.countryCode,
      city: userLocation.city,
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              children: [
                // Barre de recherche
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 14, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.maybePop(context),
                        icon: const Icon(Icons.arrow_back_rounded, size: 27),
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.only(left: 15, right: 12),
                          decoration: BoxDecoration(
                            color: AppColors.field,
                            borderRadius: BorderRadius.circular(23),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded, size: 25),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: _ctrl,
                                  style: const TextStyle(fontSize: 15.5),
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    isCollapsed: true,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: _ctrl.clear,
                                child: const Icon(
                                  Icons.cancel,
                                  size: 20,
                                  color: Color(0xFFB4B4B8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      const Icon(Icons.tune_rounded, size: 29),
                    ],
                  ),
                ),
                // Filtres
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                    itemCount: _chips.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 7),
                    itemBuilder: (_, i) {
                      final on = i == _selected;
                      return GestureDetector(
                        onTap: () => setState(() => _selected = i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: on ? AppColors.green : AppColors.field,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _chips[i],
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: on
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: on ? Colors.white : AppColors.text,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // Grille produits
                Expanded(
                  child: GridView.builder(
                    padding: EdgeInsets.fromLTRB(8, 4, 8, 110 + bottomPad),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.74,
                        ),
                    itemCount: catalog.length,
                    itemBuilder: (_, i) => ProductCard(product: items[i]),
                  ),
                ),
              ],
            ),
            // Bouton flottant panier
            Positioned(
              left: 20,
              right: 20,
              bottom: bottomPad + 12,
              child: Container(
                height: 58,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.circular(29),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x334C9601),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.shopping_cart_outlined,
                      color: Colors.white,
                      size: 27,
                    ),
                    SizedBox(width: 12),
                    Text(
                      'Voir mon panier (2)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
