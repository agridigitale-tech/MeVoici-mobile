import 'dart:async';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Country {
  final String code; // ISO 3166-1 alpha-2
  final String name;
  final String inName; // « au Togo », « en Côte d'Ivoire »
  final List<String> cities;
  const Country(this.code, this.name, this.inName, this.cities);
}

/// Les 8 pays de l'UEMOA : zone des producteurs et des clients.
const uemoa = [
  Country('BJ', 'Bénin', 'au Bénin', [
    'Cotonou',
    'Porto-Novo',
    'Parakou',
    'Abomey-Calavi',
    'Bohicon',
  ]),
  Country('BF', 'Burkina Faso', 'au Burkina Faso', [
    'Ouagadougou',
    'Bobo-Dioulasso',
    'Koudougou',
    'Banfora',
  ]),
  Country('CI', "Côte d'Ivoire", "en Côte d'Ivoire", [
    'Abidjan',
    'Bouaké',
    'Yamoussoukro',
    'San-Pédro',
    'Korhogo',
  ]),
  Country('GW', 'Guinée-Bissau', 'en Guinée-Bissau', [
    'Bissau',
    'Bafatá',
    'Gabú',
  ]),
  Country('ML', 'Mali', 'au Mali', [
    'Bamako',
    'Sikasso',
    'Ségou',
    'Mopti',
    'Kayes',
  ]),
  Country('NE', 'Niger', 'au Niger', ['Niamey', 'Zinder', 'Maradi', 'Agadez']),
  Country('SN', 'Sénégal', 'au Sénégal', [
    'Dakar',
    'Thiès',
    'Saint-Louis',
    'Ziguinchor',
    'Kaolack',
  ]),
  Country('TG', 'Togo', 'au Togo', [
    'Lomé',
    'Kara',
    'Sokodé',
    'Kpalimé',
    'Atakpamé',
  ]),
];

Country? countryByCode(String? code) {
  for (final c in uemoa) {
    if (c.code == code) return c;
  }
  return null;
}

enum LocationStatus { unknown, detecting, ready, unavailable }

/// Ville et pays de l'utilisateur : détection automatique (GPS puis langue du
/// téléphone), ou choix manuel qui reste prioritaire. Gardé sur l'appareil uniquement.
class UserLocation extends ChangeNotifier {
  static const _kCountry = 'loc_country',
      _kCity = 'loc_city',
      _kManual = 'loc_manual';

  SharedPreferences? _prefs;
  String? countryCode;
  String? city;
  bool manual = false;
  LocationStatus status = LocationStatus.unknown;

  Country? get country => countryByCode(countryCode);

  /// Libellé de l'en-tête : « Lomé », « Togo », ou null si inconnu.
  String? get label => city ?? country?.name;

  void load(SharedPreferences prefs) {
    _prefs = prefs;
    countryCode = prefs.getString(_kCountry);
    city = prefs.getString(_kCity);
    manual = prefs.getBool(_kManual) ?? false;
    status = country != null ? LocationStatus.ready : LocationStatus.unknown;
  }

  /// Choix manuel dans la liste : n'est plus écrasé par la détection automatique.
  Future<void> choose(String countryCode, String? city) async {
    this.countryCode = countryCode;
    this.city = city;
    manual = true;
    status = LocationStatus.ready;
    notifyListeners();
    await _save();
  }

  /// Détection automatique. Sans effet après un choix manuel, sauf `force`
  /// (bouton « Utiliser ma position »).
  Future<void> detect({bool force = false}) async {
    if ((manual && !force) || status == LocationStatus.detecting) return;
    status = LocationStatus.detecting;
    notifyListeners();

    String? code, town;
    const quick = Duration(seconds: 5);
    try {
      if (await Geolocator.isLocationServiceEnabled().timeout(quick)) {
        var perm = await Geolocator.checkPermission().timeout(quick);
        if (perm == LocationPermission.denied) {
          perm =
              await Geolocator.requestPermission(); // l'utilisateur répond : pas de délai
        }
        if (perm == LocationPermission.whileInUse ||
            perm == LocationPermission.always) {
          // Délai global : une position ou un géocodage bloqué ne doit pas laisser l'en-tête en « Localisation… ».
          (code, town) = await _placeFromGps().timeout(
            const Duration(seconds: 15),
          );
        }
      }
    } catch (e) {
      // Pas de GPS, plateforme non prise en charge (web, bureau), délai dépassé : repli ci-dessous.
      debugPrint('Localisation indisponible : $e');
    }
    // Repli : pays de la langue du téléphone (fr_TG, fr_SN…), sans ville.
    code ??= PlatformDispatcher.instance.locale.countryCode?.toUpperCase();

    if (countryByCode(code) != null) {
      countryCode = code;
      city = town;
      manual = false;
      await _save();
    }
    // Hors UEMOA ou introuvable : on garde le dernier lieu connu s'il existe.
    status = country != null
        ? LocationStatus.ready
        : LocationStatus.unavailable;
    notifyListeners();
  }

  Future<(String?, String?)> _placeFromGps() async {
    final pos =
        await Geolocator.getLastKnownPosition() ??
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
          ),
        );
    final marks = await Geocoding(
      locale: const Locale('fr'),
    ).placemarkFromCoordinates(pos.latitude, pos.longitude);
    if (marks.isEmpty) return (null, null);
    final m = marks.first;
    final town = (m.locality == null || m.locality!.isEmpty)
        ? m.subAdministrativeArea
        : m.locality;
    return (m.isoCountryCode?.toUpperCase(), town);
  }

  Future<void> _save() async {
    final p = _prefs ??= await SharedPreferences.getInstance();
    await p.setString(_kCountry, countryCode!);
    city == null ? await p.remove(_kCity) : await p.setString(_kCity, city!);
    await p.setBool(_kManual, manual);
  }
}

final userLocation = UserLocation();
