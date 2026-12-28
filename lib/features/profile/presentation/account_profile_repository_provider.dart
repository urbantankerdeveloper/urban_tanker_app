import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../data/api_account_profile_repository.dart';
import '../domain/account_profile.dart';

final accountProfileRepositoryProvider = Provider<AccountProfileRepository>(
  (ref) => ApiAccountProfileRepository(ref.watch(apiClientProvider).dio),
);
