import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../core/config/app_config.dart';
import '../../../core/storage/session_token_store.dart';
import '../domain/admin_dashboard.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

enum _FleetFilter { all, onTrip, available, problem }

class AdminLiveMapScreen extends ConsumerStatefulWidget {
  const AdminLiveMapScreen({super.key});

  @override
  ConsumerState<AdminLiveMapScreen> createState() => _AdminLiveMapScreenState();
}

class _AdminLiveMapScreenState extends ConsumerState<AdminLiveMapScreen> {
  static const _initialTarget = LatLng(12.9716, 77.5946);
  _FleetFilter _filter = _FleetFilter.all;
  AdminFleetMarker? _selectedMarker;
  io.Socket? _socket;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_connectFleetEvents());
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => ref.invalidate(adminFleetProvider),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _socket
      ?..disconnect()
      ..dispose();
    super.dispose();
  }

  Future<void> _connectFleetEvents() async {
    final socketUrl = ref.read(appConfigProvider).socketBaseUrl;
    if (socketUrl.isEmpty) return;
    final token = await ref.read(sessionTokenStoreProvider).readAccessToken();
    if (!mounted || token == null || token.isEmpty) return;
    final socket = io.io(
      socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );
    _socket = socket;
    socket
      ..onConnect((_) => ref.invalidate(adminFleetProvider))
      ..on('driver.location.updated', (_) => ref.invalidate(adminFleetProvider))
      ..on('booking.updated', (_) => ref.invalidate(adminFleetProvider))
      ..on('driver.access_issue.created', (_) {
        ref.invalidate(adminFleetProvider);
      })
      ..onConnectError((_) {
        debugPrint('Admin fleet realtime connection failed.');
      })
      ..connect();
  }

  @override
  Widget build(BuildContext context) {
    final fleet = ref.watch(adminFleetProvider);
    return Column(
      children: [
        AdminPageHeader(
          title: 'Live fleet',
          subtitle: 'Vehicle locations and active trips',
        ),
        Expanded(
          child: AdminAsyncBody(
            value: fleet,
            onRetry: () => ref.invalidate(adminFleetProvider),
            builder: _buildFleet,
          ),
        ),
      ],
    );
  }

  Widget _buildFleet(AdminFleetData data) {
    final visibleMarkers = data.markers
        .where(
          (marker) => switch (_filter) {
            _FleetFilter.all => true,
            _FleetFilter.onTrip => marker.status == AdminFleetStatus.onTrip,
            _FleetFilter.available =>
              marker.status == AdminFleetStatus.available,
            _FleetFilter.problem => marker.status == AdminFleetStatus.problem,
          },
        )
        .toList(growable: false);
    final online = data.markers
        .where(
          (marker) =>
              marker.status == AdminFleetStatus.available ||
              marker.status == AdminFleetStatus.onTrip,
        )
        .length;
    final onTrip = data.markers
        .where((marker) => marker.status == AdminFleetStatus.onTrip)
        .length;
    final cameraTarget = data.markers.isEmpty
        ? _initialTarget
        : LatLng(data.markers.first.latitude, data.markers.first.longitude);
    final selected =
        _selectedMarker != null &&
            visibleMarkers.any((marker) => marker.id == _selectedMarker!.id)
        ? _selectedMarker
        : null;

    return Column(
      children: [
        SizedBox(
          height: 60,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            scrollDirection: Axis.horizontal,
            children: [
              _filterChip('All', _FleetFilter.all),
              _filterChip('On trip', _FleetFilter.onTrip),
              _filterChip('Available', _FleetFilter.available),
              _filterChip('Problem', _FleetFilter.problem),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: cameraTarget,
                      zoom: data.markers.isEmpty ? 11 : 12,
                    ),
                    markers: {
                      for (final marker in visibleMarkers)
                        Marker(
                          markerId: MarkerId(marker.id),
                          position: LatLng(marker.latitude, marker.longitude),
                          icon: BitmapDescriptor.defaultMarkerWithHue(
                            _markerHue(marker.status),
                          ),
                          infoWindow: InfoWindow(
                            title: marker.title,
                            snippet: marker.subtitle,
                          ),
                          onTap: () => setState(() {
                            _selectedMarker = marker;
                          }),
                        ),
                    },
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    mapToolbarEnabled: false,
                    onTap: (_) => setState(() => _selectedMarker = null),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Text(
                          '$online online · $onTrip on trip',
                          style: const TextStyle(
                            color: adminInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (selected != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: AdminContentCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                title: Text(
                  selected.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: adminInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  selected.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: selected.bookingId == null
                    ? null
                    : TextButton(
                        onPressed: () => context.push(
                          '/admin/bookings/${Uri.encodeComponent(selected.bookingId!)}',
                        ),
                        child: const Text('Track'),
                      ),
              ),
            ),
          )
        else if (visibleMarkers.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: AdminContentCard(
              child: AdminEmptyState(
                title: 'No vehicles to show',
                detail: 'Live locations appear when approved delivery partners share coordinates.',
              ),
            ),
          ),
      ],
    );
  }

  Widget _filterChip(String label, _FleetFilter filter) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AdminFilterChip(
        label: label,
        selected: _filter == filter,
        onTap: () => setState(() {
          _filter = filter;
          _selectedMarker = null;
        }),
      ),
    );
  }

  double _markerHue(AdminFleetStatus status) => switch (status) {
    AdminFleetStatus.available => BitmapDescriptor.hueGreen,
    AdminFleetStatus.onTrip => BitmapDescriptor.hueAzure,
    AdminFleetStatus.problem => BitmapDescriptor.hueRed,
    AdminFleetStatus.offline => BitmapDescriptor.hueOrange,
  };
}
