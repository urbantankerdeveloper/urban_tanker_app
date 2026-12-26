import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/driver_repository.dart';

class DriverLocationTracker {
  DriverLocationTracker(this._repository);

  final DriverRepository _repository;
  final Map<Object, Set<String>> _sources = {};
  final Map<Object, ValueChanged<String>> _errorHandlers = {};
  StreamSubscription<Position>? _subscription;
  Set<String> _bookingIds = {};
  bool _starting = false;
  bool _sending = false;

  void updateBookings(
    Object source,
    Iterable<String> bookingIds, {
    required ValueChanged<String> onError,
  }) {
    final ids = bookingIds.toSet();
    _sources[source] = ids;
    _errorHandlers[source] = onError;
    _refresh();
  }

  void removeSource(Object source) {
    _sources.remove(source);
    _errorHandlers.remove(source);
    _refresh();
  }

  void retry() {
    if (_bookingIds.isEmpty || _starting || _subscription != null) return;
    unawaited(_start());
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    _sources.clear();
    _errorHandlers.clear();
    _bookingIds.clear();
  }

  void _refresh() {
    final nextIds = _sources.values.expand((ids) => ids).toSet();
    if (setEquals(_bookingIds, nextIds)) return;
    _bookingIds = nextIds;
    if (_bookingIds.isEmpty) {
      unawaited(_subscription?.cancel());
      _subscription = null;
      return;
    }
    if (_subscription == null && !_starting) unawaited(_start());
  }

  Future<void> _start() async {
    _starting = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const DriverRequestException(
          'Turn on location services to share live trip updates.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          permission == LocationPermission.unableToDetermine) {
        throw const DriverRequestException(
          'Allow location access to share live trip updates.',
        );
      }
      if (defaultTargetPlatform == TargetPlatform.iOS &&
          permission != LocationPermission.always) {
        throw const DriverRequestException(
          'Set location access to Always in Settings to share trip updates in the background.',
        );
      }
      if (_bookingIds.isEmpty) return;
      final stream = Geolocator.getPositionStream(
        locationSettings: _locationSettings(),
      );
      _subscription = stream.listen(
        _sendPosition,
        onError: (Object error) {
          _subscription = null;
          _report('Live trip location updates stopped. Check location settings.');
        },
      );
    } on DriverRequestException catch (error) {
      _report(error.message);
    } on PlatformException {
      _report('Live trip location updates could not be started.');
    } on LocationServiceDisabledException {
      _report('Turn on location services to share live trip updates.');
    } on PermissionDeniedException {
      _report('Allow location access to share live trip updates.');
    } finally {
      _starting = false;
    }
  }

  LocationSettings _locationSettings() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
        intervalDuration: const Duration(seconds: 10),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Urban Tanker delivery in progress',
          notificationText: 'Sharing your location with the customer',
          enableWakeLock: true,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 25,
    );
  }

  Future<void> _sendPosition(Position position) async {
    if (_sending) return;
    _sending = true;
    try {
      for (final bookingId in _bookingIds) {
        await _repository.updateLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
          bookingId: bookingId,
        );
      }
    } on DriverRequestException catch (error) {
      _report(error.message);
    } finally {
      _sending = false;
    }
  }

  void _report(String message) {
    for (final handler in _errorHandlers.values.toList(growable: false)) {
      handler(message);
    }
  }
}
