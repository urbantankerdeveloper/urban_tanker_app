import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as google;
import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';

double _markerHue(Color color) {
  final hsv = HSVColor.fromColor(color);
  return hsv.hue;
}

class AppMapPoint {
  const AppMapPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

class AppMapMarker {
  const AppMapMarker({
    required this.id,
    required this.point,
    this.onTap,
    this.color,
    this.title,
    this.subtitle,
  });

  final String id;
  final AppMapPoint point;
  final VoidCallback? onTap;
  final Color? color;
  final String? title;
  final String? subtitle;
}

class AppMapPolyline {
  const AppMapPolyline({
    required this.id,
    required this.points,
    required this.color,
    this.width = 4,
  });

  final String id;
  final List<AppMapPoint> points;
  final Color color;
  final double width;
}

class AppMapCamera {
  const AppMapCamera({required this.center, this.zoom = 5.2});

  final AppMapPoint center;
  final double zoom;
}

class AppMapController {
  google.GoogleMapController? _googleController;
  AppMapCamera? _pendingCamera;

  void _attachGoogle(google.GoogleMapController controller) {
    _googleController = controller;
    final pendingCamera = _pendingCamera;
    if (pendingCamera != null) {
      _pendingCamera = null;
      unawaited(moveTo(pendingCamera.center, zoom: pendingCamera.zoom));
    }
  }

  Future<void> moveTo(AppMapPoint point, {double? zoom}) async {
    final controller = _googleController;
    if (controller == null) {
      _pendingCamera = AppMapCamera(center: point, zoom: zoom ?? 15);
      return;
    }
    await controller.animateCamera(
      google.CameraUpdate.newLatLngZoom(
        google.LatLng(point.latitude, point.longitude),
        zoom ?? 15,
      ),
    );
  }
}

class AppMap extends ConsumerStatefulWidget {
  const AppMap({
    super.key,
    required this.initialCamera,
    this.controller,
    this.markers = const [],
    this.polylines = const [],
    this.style,
    this.myLocationEnabled = false,
    this.centerOnCurrentPosition = false,
  });

  final AppMapCamera initialCamera;
  final AppMapController? controller;
  final List<AppMapMarker> markers;
  final List<AppMapPolyline> polylines;
  final String? style;
  final bool myLocationEnabled;
  final bool centerOnCurrentPosition;

  @override
  ConsumerState<AppMap> createState() => _AppMapState();
}

class _AppMapState extends ConsumerState<AppMap> {
  bool _hasUserMovedMap = false;
  AppMapPoint? _currentPosition;
  google.GoogleMapController? _googleController;

  @override
  void initState() {
    super.initState();
    if (widget.centerOnCurrentPosition && !_hasMapContext) {
      unawaited(_loadCurrentPosition());
    }
  }

  bool get _hasMapContext =>
      widget.markers.isNotEmpty || widget.polylines.isNotEmpty;

  Future<void> _loadCurrentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          permission == LocationPermission.unableToDetermine) {
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted ||
          !widget.centerOnCurrentPosition ||
          _hasMapContext ||
          _hasUserMovedMap) {
        return;
      }
      final point = AppMapPoint(position.latitude, position.longitude);
      setState(() => _currentPosition = point);
      await _googleController?.animateCamera(
        google.CameraUpdate.newLatLngZoom(
          google.LatLng(point.latitude, point.longitude),
          15,
        ),
      );
    } on PermissionDeniedException {
      return;
    } on LocationServiceDisabledException {
      return;
    } on TimeoutException {
      return;
    } on PlatformException catch (error) {
      debugPrint('Unable to center map on current position: $error');
    }
  }

  @override
  void didUpdateWidget(covariant AppMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCamera != widget.initialCamera) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.controller?.moveTo(
          widget.initialCamera.center,
          zoom: widget.initialCamera.zoom,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    if (config.googleMapsApiKey.isEmpty) {
      return const ColoredBox(
        color: Color(0xFFF1F5F9),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('Configure GOOGLE_MAPS_API_KEY to load maps.'),
          ),
        ),
      );
    }

    final initialPosition = _currentPosition ?? widget.initialCamera.center;
    return google.GoogleMap(
      initialCameraPosition: google.CameraPosition(
        target: google.LatLng(
          initialPosition.latitude,
          initialPosition.longitude,
        ),
        zoom: _currentPosition == null ? widget.initialCamera.zoom : 15,
      ),
      style: widget.style,
      myLocationEnabled: widget.myLocationEnabled,
      myLocationButtonEnabled: false,
      compassEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      markers: widget.markers
          .map(
            (marker) => google.Marker(
              markerId: google.MarkerId(marker.id),
              position: google.LatLng(
                marker.point.latitude,
                marker.point.longitude,
              ),
              icon: marker.color == null
                  ? google.BitmapDescriptor.defaultMarker
                  : google.BitmapDescriptor.defaultMarkerWithHue(
                      _markerHue(marker.color!),
                    ),
              infoWindow: google.InfoWindow(
                title: marker.title,
                snippet: marker.subtitle,
              ),
              onTap: marker.onTap,
            ),
          )
          .toSet(),
      polylines: widget.polylines
          .map(
            (polyline) => google.Polyline(
              polylineId: google.PolylineId(polyline.id),
              points: polyline.points
                  .map(
                    (point) => google.LatLng(point.latitude, point.longitude),
                  )
                  .toList(growable: false),
              color: polyline.color,
              width: polyline.width.round(),
            ),
          )
          .toSet(),
      onCameraMoveStarted: () => _hasUserMovedMap = true,
      onMapCreated: (controller) {
        _googleController = controller;
        widget.controller?._attachGoogle(controller);
        final currentPosition = _currentPosition;
        if (currentPosition != null && widget.centerOnCurrentPosition) {
          unawaited(
            controller.animateCamera(
              google.CameraUpdate.newLatLngZoom(
                google.LatLng(
                  currentPosition.latitude,
                  currentPosition.longitude,
                ),
                15,
              ),
            ),
          );
        }
      },
    );
  }
}
