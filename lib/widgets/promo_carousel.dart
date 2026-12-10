import 'dart:async';

import 'package:flutter/material.dart';

import '../catalog.dart';
import '../theme.dart';

/// Bannière carrousel : présentation, promotions, nouveautés, campagnes.
/// Défile seule toutes les 5 s, sauf si l'utilisateur a réduit les animations.
class PromoCarousel extends StatefulWidget {
  final List<Promo> items;
  final ValueChanged<Promo>? onTap;
  const PromoCarousel({super.key, required this.items, this.onTap});

  @override
  State<PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<PromoCarousel> {
  final _page = PageController(viewportFraction: 0.94);
  Timer? _timer;
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    if (MediaQuery.disableAnimationsOf(context) || widget.items.length < 2) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_page.hasClients) return;
      final next = (_index + 1) % widget.items.length;
      _page.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  // Le pays a changé : autres bannières, on repart de la première.
  @override
  void didUpdateWidget(PromoCarousel old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length) {
      _index = 0;
      if (_page.hasClients) _page.jumpToPage(0);
      _restart();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 200,
          child: NotificationListener<ScrollStartNotification>(
            // Un geste de l'utilisateur relance le minuteur pour ne pas lui couper la parole.
            onNotification: (n) {
              if (n.dragDetails != null) _restart();
              return false;
            },
            child: PageView.builder(
              controller: _page,
              itemCount: widget.items.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _Slide(promo: widget.items[i], onTap: widget.onTap),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < widget.items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _index ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: i == _index
                      ? AppColors.green
                      : const Color(0xFFD5D5D8),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Slide extends StatelessWidget {
  final Promo promo;
  final ValueChanged<Promo>? onTap;
  const _Slide({required this.promo, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = promo;
    final fullBleed = p.kind == PromoKind.presentation;
    return Semantics(
      button: true,
      label: '${p.label}. ${p.title.replaceAll('\n', ' ')}. ${p.subtitle}',
      excludeSemantics: true,
      child: Material(
        color: p.background,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null ? null : () => onTap!(p),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: fullBleed ? 1 : 0.44,
                  heightFactor: 1,
                  child: Image.asset(
                    p.image,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                  ),
                ),
              ),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: 0.6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 8, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: p.foreground,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          p.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.background,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        p.title,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 21,
                          height: 1.12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                          color: p.foreground,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: p.foreground),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 34,
                        padding: const EdgeInsets.only(left: 14, right: 8),
                        decoration: BoxDecoration(
                          color: fullBleed ? Colors.white : p.foreground,
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              p.cta,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: fullBleed
                                    ? AppColors.text
                                    : p.background,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: fullBleed ? AppColors.text : p.background,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
