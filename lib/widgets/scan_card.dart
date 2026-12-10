import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:image_picker/image_picker.dart';

import '../theme.dart';

/// Carte de scan qui sort du bouton scan ([origin]) et, une fois la photo
/// prise, se replie vers la barre de recherche ([target]).
/// Caméra intégrée : un appui sur le déclencheur valide directement la photo.
Future<Uint8List?> showScanCard(
  BuildContext context, {
  required Rect origin,
  required Rect target,
}) {
  final captured = ValueNotifier(false);
  final size = MediaQuery.sizeOf(context);
  Alignment alignOf(Rect r) => Alignment(
    r.center.dx / size.width * 2 - 1,
    r.center.dy / size.height * 2 - 1,
  );

  return showGeneralDialog<Uint8List>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fermer',
    barrierColor: const Color(0x8C000000),
    transitionDuration: const Duration(milliseconds: 380),
    pageBuilder: (_, _, _) =>
        _ScanCard(onCaptured: () => captured.value = true),
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: const Interval(0, 0.6)),
        child: ScaleTransition(
          scale: Tween(begin: 0.06, end: 1.0).animate(curved),
          alignment: alignOf(captured.value ? target : origin),
          child: child,
        ),
      );
    },
  );
}

class _ScanCard extends StatefulWidget {
  final VoidCallback onCaptured;
  const _ScanCard({required this.onCaptured});

  @override
  State<_ScanCard> createState() => _ScanCardState();
}

enum _CamState { starting, ready, denied, unavailable }

class _ScanCardState extends State<_ScanCard> with WidgetsBindingObserver {
  CameraController? _cam;
  List<CameraDescription> _cameras = const [];
  int _camIndex = 0;
  _CamState _state = _CamState.starting;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cam?.dispose();
    super.dispose();
  }

  // La caméra est libérée quand l'app passe en arrière-plan, reprise au retour.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.inactive && _cam != null) {
      _cam!.dispose();
      setState(() {
        _cam = null;
        _state = _CamState.starting;
      });
    } else if (s == AppLifecycleState.resumed && _cam == null) {
      _start();
    }
  }

  Future<void> _start() async {
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras().timeout(const Duration(seconds: 5));
        final back = _cameras.indexWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
        );
        _camIndex = back < 0 ? 0 : back;
      }
      if (_cameras.isEmpty) throw CameraException('NoCamera', null);
      final cam = CameraController(
        _cameras[_camIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );
      try {
        await cam.initialize().timeout(const Duration(seconds: 10));
      } catch (_) {
        await cam.dispose();
        rethrow;
      }
      if (!mounted) return cam.dispose();
      setState(() {
        _cam = cam;
        _state = _CamState.ready;
      });
    } on CameraException catch (e) {
      if (mounted) {
        setState(
          () => _state = e.code.contains('Denied')
              ? _CamState.denied
              : _CamState.unavailable,
        );
      }
    } catch (_) {
      // Plateforme sans plugin caméra (bureau, tests).
      if (mounted) setState(() => _state = _CamState.unavailable);
    }
  }

  Future<void> _switchCamera() async {
    final old = _cam;
    setState(() {
      _cam = null;
      _state = _CamState.starting;
      _camIndex = (_camIndex + 1) % _cameras.length;
    });
    await old?.dispose();
    await _start();
  }

  void _done(Uint8List bytes) {
    widget.onCaptured();
    Navigator.pop(context, bytes);
  }

  Future<void> _shoot() async {
    final cam = _cam;
    if (cam == null || _busy) return;
    setState(() => _busy = true);
    try {
      final file = await cam.takePicture();
      final bytes = await file.readAsBytes();
      if (mounted) _done(bytes);
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _gallery() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 85,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (mounted) _done(bytes);
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Material(
            color: AppColors.text,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: (h * 0.74).clamp(420.0, 680.0),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 6, 4),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Scanner un produit',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Fermer',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: ColoredBox(
                          color: Colors.black,
                          child: _viewfinder(),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _RoundAction(
                          icon: Icons.photo_library_rounded,
                          label: 'Galerie',
                          onTap: _gallery,
                        ),
                        _Shutter(
                          enabled: _state == _CamState.ready && !_busy,
                          onTap: _shoot,
                        ),
                        _cameras.length > 1
                            ? _RoundAction(
                                icon: Icons.cameraswitch_rounded,
                                label: 'Retourner',
                                onTap: _switchCamera,
                              )
                            : const SizedBox(width: 64),
                      ],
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

  Widget _viewfinder() {
    final cam = _cam;
    if (_state == _CamState.ready && cam != null && cam.value.isInitialized) {
      final ps = cam
          .value
          .previewSize!; // paysage : largeur et hauteur inversées en portrait
      return Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: ps.height,
              height: ps.width,
              child: CameraPreview(cam),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(36),
            child: CustomPaint(painter: _Corners()),
          ),
          const Align(
            alignment: Alignment(0, 0.9),
            child: Text(
              'Cadrez le produit, puis appuyez',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }
    if (_state == _CamState.starting) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    final denied = _state == _CamState.denied;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.no_photography_rounded,
            color: Colors.white,
            size: 40,
          ),
          const SizedBox(height: 14),
          Text(
            denied
                ? "L'accès à la caméra est refusé."
                : 'Caméra indisponible sur cet appareil.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Vous pouvez choisir une photo dans la galerie.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFD0D0D0), fontSize: 15),
          ),
          if (denied) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: Geolocator.openAppSettings,
              style: FilledButton.styleFrom(backgroundColor: AppColors.green),
              child: const Text('Ouvrir les réglages'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Shutter extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  const _Shutter({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Prendre la photo',
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : 0.4,
          child: Container(
            width: 76,
            height: 76,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
            ),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: const Color(0xFF3A3A3A),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 52,
                height: 52,
                child: Icon(icon, color: Colors.white, size: 25),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Quatre coins du cadre de visée.
class _Corners extends CustomPainter {
  const _Corners();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const l = 34.0;
    final w = size.width, h = size.height;
    for (final (x, y, dx, dy) in [
      (0.0, 0.0, 1, 1),
      (w, 0.0, -1, 1),
      (0.0, h, 1, -1),
      (w, h, -1, -1),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + dy * l)
          ..lineTo(x, y)
          ..lineTo(x + dx * l, y),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_Corners old) => false;
}
