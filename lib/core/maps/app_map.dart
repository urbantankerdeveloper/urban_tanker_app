import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart' as osm;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as google;
import 'package:latlong2/latlong.dart' as latlong;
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

enum AppMapProvider { openStreetMap, google }

class AppMapController {
  google.GoogleMapController? _googleController;
  osm.MapController? _osmController;

  void _attachGoogle(google.GoogleMapController controller) {
    _googleController = controller;
    _osmController = null;
  }

  void _attachOsm(osm.MapController controller) {
    _osmController = controller;
    _googleController = null;
  }

  Future<void> moveTo(AppMapPoint point, {double? zoom}) async {
    final googleController = _googleController;
    if (googleController != null) {
      await googleController.animateCamera(
        google.CameraUpdate.newLatLngZoom(
          google.LatLng(point.latitude, point.longitude),
          zoom ?? 15,
        ),
      );
      return;
    }
    _osmController?.move(
      latlong.LatLng(point.latitude, point.longitude),
      zoom ?? 15,
    );
  }
}

class AppMap extends ConsumerStatefulWidget {
  const AppMap({
    super.key,
    required this.initialCamera,
    this.provider = AppMapProvider.openStreetMap,
    this.controller,
    this.markers = const [],
    this.polylines = const [],
    this.style,
    this.myLocationEnabled = false,
    this.showMapSwitch = false,
    this.centerOnCurrentPosition = false,
  });

  final AppMapCamera initialCamera;
  final AppMapProvider provider;
  final AppMapController? controller;
  final List<AppMapMarker> markers;
  final List<AppMapPolyline> polylines;
  final String? style;
  final bool myLocationEnabled;
  final bool showMapSwitch;
  final bool centerOnCurrentPosition;

  @override
  ConsumerState<AppMap> createState() => _AppMapState();
}

class _AppMapState extends ConsumerState<AppMap> {
  bool _useOsm = false;
  bool _googleCreated = false;
  bool _osmReady = false;
  bool _hasUserMovedMap = false;
  AppMapPoint? _currentPosition;
  Timer? _fallbackTimer;
  final osm.MapController _osmController = osm.MapController();

  @override
  void initState() {
    super.initState();
    final config = ref.read(appConfigProvider);
    _useOsm =
        widget.provider == AppMapProvider.openStreetMap ||
        config.googleMapsApiKey.isEmpty;
    if (!_useOsm) {
      _fallbackTimer = Timer(const Duration(seconds: 8), () {
        if (!mounted || _googleCreated) return;
        setState(() => _useOsm = true);
      });
    }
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
      if (_osmReady && _useOsm) {
        _osmController.move(
          latlong.LatLng(point.latitude, point.longitude),
          15,
        );
      }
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

  void _onOsmReady() {
    _osmReady = true;
    widget.controller?._attachOsm(_osmController);
    final currentPosition = _currentPosition;
    if (currentPosition != null && widget.centerOnCurrentPosition) {
      _osmController.move(
        latlong.LatLng(currentPosition.latitude, currentPosition.longitude),
        15,
      );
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
  void dispose() {
    _fallbackTimer?.cancel();
    _osmController.dispose();
    super.dispose();
  }

  void _switchToOsm() => setState(() {
    _fallbackTimer?.cancel();
    _useOsm = true;
  });

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final tileUrl = config.osmTileUrl;
    final map = _useOsm
        ? osm.FlutterMap(
            mapController: _osmController,
            options: osm.MapOptions(
              initialCenter: latlong.LatLng(
                (_currentPosition ?? widget.initialCamera.center).latitude,
                (_currentPosition ?? widget.initialCamera.center).longitude,
              ),
              initialZoom: _currentPosition == null
                  ? widget.initialCamera.zoom
                  : 15,
              onPositionChanged: (_, hasGesture) {
                if (hasGesture) _hasUserMovedMap = true;
              },
              onMapReady: _onOsmReady,
            ),
            children: [
              if (tileUrl.isNotEmpty)
                osm.TileLayer(
                  urlTemplate: tileUrl,
                  userAgentPackageName: 'in.urbantanker.urban_tanker_app',
                ),
              if (tileUrl.isEmpty)
                const Center(
                  child: ColoredBox(
                    color: Color(0xFFF1F5F9),
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Configure OSM_TILE_URL to load map tiles.'),
                    ),
                  ),
                ),
              osm.PolylineLayer(
                polylines: widget.polylines
                    .map(
                      (polyline) => osm.Polyline(
                        points: polyline.points
                            .map(
                              (point) => latlong.LatLng(
                                point.latitude,
                                point.longitude,
                              ),
                            )
                            .toList(growable: false),
                        color: polyline.color,
                        strokeWidth: polyline.width,
                      ),
                    )
                    .toList(growable: false),
              ),
              osm.MarkerLayer(
                markers: widget.markers
                    .map(
                      (marker) => osm.Marker(
                        point: latlong.LatLng(
                          marker.point.latitude,
                          marker.point.longitude,
                        ),
                        width: 40,
                        height: 40,
                        child: GestureDetector(
                          onTap: marker.onTap,
                          child: Icon(
                            Icons.location_pin,
                            size: 40,
                            color: marker.color,
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
              osm.SimpleAttributionLayer.singleLink(
                text: '© OpenStreetMap contributors',
                showFlutterMapPrefix: false,
              ),
            ],
          )
        : google.GoogleMap(
            initialCameraPosition: google.CameraPosition(
              target: google.LatLng(
                widget.initialCamera.center.latitude,
                widget.initialCamera.center.longitude,
              ),
              zoom: widget.initialCamera.zoom,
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
            onMapCreated: (controller) {
              _googleCreated = true;
              _fallbackTimer?.cancel();
              widget.controller?._attachGoogle(controller);
            },
          );

    return Stack(
      children: [
        map,
        if (widget.provider == AppMapProvider.google &&
            !_useOsm &&
            widget.showMapSwitch)
          Positioned(
            left: 12,
            bottom: 12,
            child: TextButton(
              onPressed: _switchToOsm,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Map not loading?'),
            ),
          ),
      ],
    );
  }
}
