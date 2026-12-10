import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../data/api_driver_repository.dart';
import '../domain/driver_dashboard.dart';
import '../domain/driver_repository.dart';

final driverRepositoryProvider = Provider<DriverRepository>(
  (ref) => ApiDriverRepository(ref.watch(apiClientProvider).dio),
);

final driverDashboardProvider = FutureProvider<DriverDashboard>(
  (ref) => ref.watch(driverRepositoryProvider).getDashboard(),
);
