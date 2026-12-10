import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../catalog.dart';
import '../location.dart';
import '../theme.dart';

/// Grande barre de recherche avec complétion sur le catalogue.
/// Champ vide : produits proches et aimés. Saisie : correspondances, partie trouvée en gras.
/// Avec [photo] : la vignette de la photo scannée reste dans la barre (balayage pendant [analyzing]).
class ProductSearchBar extends StatefulWidget {
  final ValueChanged<Product> onSelected;
  final ValueChanged<String> onSubmitted;
  final Uint8List? photo;
  final bool analyzing;
  final VoidCallback? onClearPhoto;
  const ProductSearchBar({
    super.key,
    required this.onSelected,
    required this.onSubmitted,
    this.photo,
    this.analyzing = false,
    this.onClearPhoto,
  });

  @override
  State<ProductSearchBar> createState() => _ProductSearchBarState();
}

class _ProductSearchBarState extends State<ProductSearchBar> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Taper du texte remplace la recherche par photo.
    _ctrl.addListener(() {
      if (_ctrl.text.isNotEmpty && widget.photo != null) {
        widget.onClearPhoto?.call();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<Product>(
      textEditingController: _ctrl,
      focusNode: _focus,
      displayStringForOption: (p) => p.name,
      optionsBuilder: (v) => suggest(
        v.text,
        country: userLocation.countryCode,
        city: userLocation.city,
      ),
      onSelected: (p) {
        _focus.unfocus();
        widget.onSelected(p);
      },
      fieldViewBuilder: (context, ctrl, focus, _) => _Field(
        controller: ctrl,
        focusNode: focus,
        photo: widget.photo,
        analyzing: widget.analyzing,
        onClear: () {
          ctrl.clear();
          widget.onClearPhoto?.call();
        },
        onSubmitted: (text) {
          focus.unfocus();
          if (text.trim().isNotEmpty) widget.onSubmitted(text.trim());
        },
      ),
      optionsViewBuilder: (context, onSelected, options) => _Options(
        query: _ctrl.text,
        options: options.toList(),
        onSelected: onSelected,
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onSubmitted;
  final Uint8List? photo;
  final bool analyzing;
  final VoidCallback onClear;
  const _Field({
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    required this.photo,
    required this.analyzing,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, focusNode]),
      builder: (context, _) {
        final focused = focusNode.hasFocus;
        final photo = this.photo;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 60,
          padding: EdgeInsets.only(left: photo == null ? 20 : 8, right: 6),
          decoration: BoxDecoration(
            color: focused ? Colors.white : AppColors.field,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: focused ? AppColors.green : AppColors.field,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              if (photo == null)
                const Icon(
                  Icons.search_rounded,
                  size: 28,
                  color: AppColors.green,
                )
              else
                _PhotoThumb(photo: photo, analyzing: analyzing),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  textInputAction: TextInputAction.search,
                  onSubmitted: onSubmitted,
                  // Tap ailleurs : ferme la liste (sur mobile Flutter ne le fait pas par défaut).
                  onTapOutside: (_) => focusNode.unfocus(),
                  cursorColor: AppColors.green,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                  decoration: InputDecoration(
                    hintText: photo == null
                        ? 'Miel, karité, bissap…'
                        : analyzing
                        ? 'Analyse de la photo…'
                        : 'Recherche par photo',
                    hintStyle: TextStyle(
                      fontSize: 17.5,
                      fontWeight: photo == null
                          ? FontWeight.w500
                          : FontWeight.w700,
                      color: photo == null ? AppColors.grey : AppColors.text,
                    ),
                    border: InputBorder.none,
                    isCollapsed: true,
                  ),
                ),
              ),
              if (controller.text.isNotEmpty || photo != null)
                IconButton(
                  tooltip: 'Effacer',
                  onPressed: onClear,
                  icon: const Icon(
                    Icons.cancel_rounded,
                    size: 22,
                    color: AppColors.grey,
                  ),
                )
              else
                const SizedBox(width: 8),
              Material(
                color: AppColors.green,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => onSubmitted(controller.text),
                  child: const SizedBox(
                    width: 46,
                    height: 46,
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 24,
                      semanticLabel: 'Rechercher',
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Options extends StatelessWidget {
  final String query;
  final List<Product> options;
  final AutocompleteOnSelected<Product> onSelected;
  const _Options({
    required this.query,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final highlighted = AutocompleteHighlightedOption.of(context);
    // Région « intérieure » du champ : un tap sur une suggestion ne ferme pas la liste avant la sélection.
    return TextFieldTapRegion(
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          // Seul élément flottant de l'écran : seule ombre autorisée.
          child: Material(
            color: Colors.white,
            elevation: 8,
            shadowColor: const Color(0x33000000),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 380),
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                shrinkWrap: true,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
                    child: Text(
                      query.trim().isEmpty
                          ? 'Suggestions pour vous'
                          : 'Produits',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.grey,
                      ),
                    ),
                  ),
                  for (final (i, p) in options.indexed)
                    InkWell(
                      onTap: () => onSelected(p),
                      child: Container(
                        color: i == highlighted ? AppColors.lightGreen : null,
                        padding: const EdgeInsets.fromLTRB(12, 7, 16, 7),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                p.image,
                                width: 46,
                                height: 46,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _Highlight(text: p.name, query: query),
                            ),
                            const Icon(
                              Icons.favorite_rounded,
                              size: 15,
                              color: AppColors.grey,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              formatLikes(p.likes),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.grey,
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
        ),
      ),
    );
  }
}

/// Nom du produit, partie qui correspond à la saisie en gras.
class _Highlight extends StatelessWidget {
  final String text;
  final String query;
  const _Highlight({required this.text, required this.query});

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      color: AppColors.textSoft,
    );
    final q = fold(query.trim());
    final at = q.isEmpty ? -1 : fold(text).indexOf(q);
    if (at < 0) {
      return Text(
        text,
        style: base.copyWith(
          color: AppColors.text,
          fontWeight: FontWeight.w600,
        ),
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            text: text.substring(at, at + q.length),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.text,
            ),
          ),
          TextSpan(text: text.substring(at + q.length)),
        ],
      ),
      style: base,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Vignette de la photo scannée, avec une ligne verte qui la balaie pendant l'analyse.
class _PhotoThumb extends StatefulWidget {
  final Uint8List photo;
  final bool analyzing;
  const _PhotoThumb({required this.photo, required this.analyzing});

  @override
  State<_PhotoThumb> createState() => _PhotoThumbState();
}

class _PhotoThumbState extends State<_PhotoThumb>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_PhotoThumb old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.analyzing && !MediaQuery.disableAnimationsOf(context)) {
      if (!_sweep.isAnimating) _sweep.repeat(reverse: true);
    } else {
      _sweep.stop();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(
              widget.photo,
              fit: BoxFit.cover,
              semanticLabel: 'Photo scannée',
              gaplessPlayback: true,
            ),
            if (widget.analyzing)
              AnimatedBuilder(
                animation: _sweep,
                builder: (_, _) => Align(
                  alignment: Alignment(0, _sweep.value * 2 - 1),
                  child: Container(height: 3, color: AppColors.green),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
