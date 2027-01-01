import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../data/api_vendor_repository.dart';
import '../domain/vendor_dashboard.dart';
import '../domain/vendor_repository.dart';

final vendorRepositoryProvider = Provider<VendorRepository>(
  (ref) => ApiVendorRepository(ref.watch(apiClientProvider).dio),
);

final vendorDashboardProvider = FutureProvider.autoDispose<VendorDashboard>(
  (ref) {
    ref.watch(authControllerProvider.select((state) => state.value?.userId));
    return ref.watch(vendorRepositoryProvider).getDashboard();
  },
);
