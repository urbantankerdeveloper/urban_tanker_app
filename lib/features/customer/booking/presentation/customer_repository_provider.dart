import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../data/api_customer_repository.dart';
import '../domain/customer_repository.dart';
import '../domain/customer_order.dart';
import '../domain/customer_service.dart';

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => ApiCustomerRepository(ref.watch(apiClientProvider).dio),
);

String? _customerUserId(Ref ref) => ref.watch(
      authControllerProvider.select((state) => state.value?.userId),
    );

final customerServicesProvider = FutureProvider.autoDispose<List<CustomerService>>(
  (ref) {
    _customerUserId(ref);
    return ref.watch(customerRepositoryProvider).getServices();
  },
);

final customerOrdersProvider = FutureProvider.autoDispose<List<CustomerOrder>>(
  (ref) {
    _customerUserId(ref);
    return ref.watch(customerRepositoryProvider).getOrders();
  },
);

final customerMembershipPlansProvider =
    FutureProvider.autoDispose<List<CustomerMembershipPlan>>(
      (ref) {
        _customerUserId(ref);
        return ref.watch(customerRepositoryProvider).getMembershipPlans();
      },
    );

final customerMembershipProvider = FutureProvider.autoDispose<CustomerMembership?>(
  (ref) {
    _customerUserId(ref);
    return ref.watch(customerRepositoryProvider).getMembership();
  },
);
