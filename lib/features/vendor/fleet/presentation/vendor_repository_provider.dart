import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../data/api_vendor_repository.dart';
import '../domain/vendor_dashboard.dart';
import '../domain/vendor_repository.dart';

final vendorRepositoryProvider = Provider<VendorRepository>(
  (ref) => ApiVendorRepository(ref.watch(apiClientProvider).dio),
);

final vendorDashboardProvider = FutureProvider<VendorDashboard>(
  (ref) => ref.watch(vendorRepositoryProvider).getDashboard(),
);
