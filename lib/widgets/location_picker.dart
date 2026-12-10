import 'package:flutter/material.dart';

import '../location.dart';
import '../theme.dart';

/// Choix de la ville : position actuelle, ou un pays et une ville de l'UEMOA.
Future<void> showLocationPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(
              'Où êtes-vous ?',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Les produits des producteurs proches de vous passent en premier.',
              style: TextStyle(
                fontSize: 15,
                color: AppColors.textSoft,
                height: 1.4,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(
              Icons.my_location_rounded,
              color: AppColors.green,
            ),
            title: const Text(
              'Utiliser ma position',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.green,
              ),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onTap: () {
              Navigator.pop(context);
              userLocation.detect(force: true);
            },
          ),
          for (final c in uemoa)
            ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              initiallyExpanded: c.code == userLocation.countryCode,
              title: Text(
                c.name,
                style: TextStyle(
                  fontWeight: c.code == userLocation.countryCode
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
              children: [
                for (final city in [null, ...c.cities])
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 32, right: 16),
                    title: Text(city ?? 'Tout le pays'),
                    trailing:
                        c.code == userLocation.countryCode &&
                            city == userLocation.city
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppColors.green,
                          )
                        : null,
                    onTap: () {
                      Navigator.pop(context);
                      userLocation.choose(c.code, city);
                    },
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}
