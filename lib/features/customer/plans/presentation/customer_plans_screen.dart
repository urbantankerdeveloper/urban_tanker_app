import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../booking/domain/customer_order.dart';
import '../../booking/domain/customer_repository.dart';
import '../../booking/presentation/customer_repository_provider.dart';

class CustomerPlansScreen extends ConsumerStatefulWidget {
  const CustomerPlansScreen({super.key});

  @override
  ConsumerState<CustomerPlansScreen> createState() =>
      _CustomerPlansScreenState();
}

class _CustomerPlansScreenState extends ConsumerState<CustomerPlansScreen> {
  String? _error;
  bool _saving = false;

  Future<void> _requestPlan(CustomerMembershipPlan plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Request ${plan.name}?'),
        content: const Text(
          'This sends a membership request to Urban Tanker. It does not charge a payment method.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(customerRepositoryProvider).requestMembership(plan.id);
      ref
        ..invalidate(customerMembershipProvider)
        ..invalidate(customerMembershipPlansProvider);
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _updateMembership(String status) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(customerRepositoryProvider).updateMembership(status);
      ref.invalidate(customerMembershipProvider);
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(customerMembershipPlansProvider);
    final membership = ref.watch(customerMembershipProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Plans')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(customerMembershipPlansProvider)
            ..invalidate(customerMembershipProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (_error != null) ...[
              _InlineError(message: _error!),
              const SizedBox(height: 12),
            ],
            if (_saving) const LinearProgressIndicator(),
            membership.when(
              loading: () => const _MembershipLoading(),
              error: (error, stackTrace) =>
                  _InlineError(message: 'Your membership could not be loaded.'),
              data: (current) => current == null
                  ? const SizedBox.shrink()
                  : _CurrentMembership(
                      membership: current,
                      onPause: _saving
                          ? null
                          : () => _updateMembership('paused'),
                      onCancel: _saving
                          ? null
                          : () => _updateMembership('cancelled'),
                    ),
            ),
            const SizedBox(height: 18),
            Text(
              'Membership options',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            plans.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stackTrace) => _LoadError(
                onRetry: () => ref.invalidate(customerMembershipPlansProvider),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const _EmptyPlans();
                }
                return Column(
                  children: items
                      .map(
                        (plan) => _PlanCard(
                          plan: plan,
                          isCurrent:
                              membership.asData?.value?.plan.id == plan.id,
                          isBusy: _saving,
                          onRequest: () => _requestPlan(plan),
                        ),
                      )
                      .toList(growable: false),
                );
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Plan requests are reviewed by Urban Tanker. Payment is handled only after the request is confirmed.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.isCurrent,
    required this.isBusy,
    required this.onRequest,
  });

  final CustomerMembershipPlan plan;
  final bool isCurrent;
  final bool isBusy;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppColors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    plan.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (isCurrent)
                  const Chip(
                    label: Text('Your plan'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(plan.description),
            const SizedBox(height: 12),
            Text(
              '₹${plan.amountRupees.toStringAsFixed(0)} / ${plan.billingPeriod}',
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (plan.benefits.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...plan.benefits.map(
                (benefit) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: AppColors.aqua,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(benefit)),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isCurrent || isBusy ? null : onRequest,
                child: Text(isCurrent ? 'Current plan' : 'Request plan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrentMembership extends StatelessWidget {
  const _CurrentMembership({
    required this.membership,
    required this.onPause,
    required this.onCancel,
  });

  final CustomerMembership membership;
  final VoidCallback? onPause;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final isFinal = membership.status == 'cancelled';
    return Card(
      color: AppColors.teal50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your membership',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text('${membership.plan.name} · ${membership.status}'),
            if (!isFinal) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (membership.status != 'paused')
                    OutlinedButton(
                      onPressed: onPause,
                      child: const Text('Pause'),
                    ),
                  TextButton(
                    onPressed: onCancel,
                    child: const Text('Cancel request'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MembershipLoading extends StatelessWidget {
  const _MembershipLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class _EmptyPlans extends StatelessWidget {
  const _EmptyPlans();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 30),
      child: Text(
        'There are no membership plans available right now.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'Plans could not be loaded. Check your connection and try again.',
          style: TextStyle(color: AppColors.coralStrong),
        ),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.coralStrong),
      ),
    );
  }
}
