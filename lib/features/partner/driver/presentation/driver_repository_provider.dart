import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../data/api_driver_repository.dart';
import '../data/driver_location_tracker.dart';
import '../domain/driver_dashboard.dart';
import '../domain/driver_repository.dart';

final driverRepositoryProvider = Provider<DriverRepository>(
  (ref) => ApiDriverRepository(ref.watch(apiClientProvider).dio),
);

final driverLocationTrackerProvider = Provider<DriverLocationTracker>((ref) {
  final tracker = DriverLocationTracker(ref.watch(driverRepositoryProvider));
  ref.onDispose(tracker.dispose);
  return tracker;
});

final driverDashboardProvider = FutureProvider<DriverDashboard>(
  (ref) => ref.watch(driverRepositoryProvider).getDashboard(),
);
