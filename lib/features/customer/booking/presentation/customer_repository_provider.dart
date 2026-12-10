import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../data/api_customer_repository.dart';
import '../domain/customer_repository.dart';
import '../domain/customer_order.dart';
import '../domain/customer_service.dart';

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) => ApiCustomerRepository(ref.watch(apiClientProvider).dio),
);

final customerServicesProvider = FutureProvider<List<CustomerService>>(
  (ref) => ref.watch(customerRepositoryProvider).getServices(),
);

final customerOrdersProvider = FutureProvider<List<CustomerOrder>>(
  (ref) => ref.watch(customerRepositoryProvider).getOrders(),
);

final customerMembershipPlansProvider =
    FutureProvider<List<CustomerMembershipPlan>>(
      (ref) => ref.watch(customerRepositoryProvider).getMembershipPlans(),
    );

final customerMembershipProvider = FutureProvider<CustomerMembership?>(
  (ref) => ref.watch(customerRepositoryProvider).getMembership(),
);
