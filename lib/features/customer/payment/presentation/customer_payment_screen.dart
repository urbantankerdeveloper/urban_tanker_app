import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../booking/domain/customer_repository.dart';
import '../../booking/presentation/customer_repository_provider.dart';

class CustomerPaymentScreen extends ConsumerStatefulWidget {
  const CustomerPaymentScreen({
    required this.bookingId,
    required this.reference,
    required this.amountPaise,
    super.key,
  });

  final String bookingId;
  final String? reference;
  final int? amountPaise;

  @override
  ConsumerState<CustomerPaymentScreen> createState() =>
      _CustomerPaymentScreenState();
}

class _CustomerPaymentScreenState extends ConsumerState<CustomerPaymentScreen> {
  late final Razorpay _razorpay;
  final _couponController = TextEditingController();

  String _method = 'upi';
  String? _error;
  bool _starting = false;
  String? _pendingOrderId;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
  }

  @override
  void dispose() {
    _razorpay.clear();
    _couponController.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    if (widget.amountPaise == null) {
      setState(() => _error = 'The payment amount could not be confirmed.');
      return;
    }
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final order = await ref
          .read(customerRepositoryProvider)
          .createPaymentOrder(widget.bookingId);
      _pendingOrderId = order.id;
      _razorpay.open({
        'key': order.keyId,
        'amount': order.amountPaise,
        'currency': order.currency,
        'order_id': order.id,
        'name': 'Urban Tanker',
        'description': 'Tanker service',
        'method': _method,
      });
    } on CustomerRequestException catch (error) {
      setState(() => _error = error.message);
    } catch (_) {
      setState(() => _error = 'Online payment could not be started.');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _onPaymentSuccess(PaymentSuccessResponse response) {
    unawaited(_verify(response));
  }

  Future<void> _verify(PaymentSuccessResponse response) async {
    final orderId = response.orderId ?? _pendingOrderId;
    final paymentId = response.paymentId;
    final signature = response.signature;
    if (orderId == null || paymentId == null || signature == null) {
      setState(() => _error = 'Payment confirmation is incomplete.');
      return;
    }
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      await ref
          .read(customerRepositoryProvider)
          .verifyPayment(
            orderId: orderId,
            paymentId: paymentId,
            signature: signature,
          );
      if (!mounted) return;
      context.go(
        Uri(
          path: '/customer/tracking',
          queryParameters: {
            'id': widget.bookingId,
            if (widget.reference != null && widget.reference!.isNotEmpty)
              'reference': widget.reference!,
          },
        ).toString(),
      );
    } on CustomerRequestException catch (error) {
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    setState(() => _error = 'Payment was not completed. You can retry.');
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    setState(
      () => _error = 'Complete payment with the selected wallet to continue.',
    );
  }

  void _applyCoupon() {
    setState(
      () => _error =
          'Coupon validation is unavailable until a coupon API is connected.',
    );
  }

  String get _amountText {
    final amount = widget.amountPaise;
    if (amount == null) return 'Amount unavailable';
    return NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    ).format(amount / 100);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
        ),
        title: const Text(
          'Payment',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: () => context.push<void>('/support'),
            icon: const Icon(Icons.support_agent_outlined),
            tooltip: 'Help',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.teal50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.local_shipping_rounded,
                        color: AppColors.aqua,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.reference ?? 'Tanker booking',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'Booking summary',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total payable',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _amountText,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Coupons & offers',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _couponController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    hintText: 'Enter coupon code',
                    prefixIcon: Icon(Icons.local_offer_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _applyCoupon,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(74, 48),
                ),
                child: const Text('Apply'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Payment method',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          _PaymentMethodTile(
            value: 'upi',
            groupValue: _method,
            icon: Icons.account_balance_wallet_outlined,
            title: 'UPI',
            subtitle: 'Pay using any UPI app',
            onChanged: (value) => setState(() => _method = value),
          ),
          _PaymentMethodTile(
            value: 'card',
            groupValue: _method,
            icon: Icons.credit_card_outlined,
            title: 'Debit / credit card',
            subtitle: 'Visa, Mastercard and RuPay',
            onChanged: (value) => setState(() => _method = value),
          ),
          _PaymentMethodTile(
            value: 'netbanking',
            groupValue: _method,
            icon: Icons.account_balance_outlined,
            title: 'Net banking',
            subtitle: 'All major banks supported',
            onChanged: (value) => setState(() => _method = value),
          ),
          _PaymentMethodTile(
            value: 'wallet',
            groupValue: _method,
            icon: Icons.wallet_outlined,
            title: 'Wallet',
            subtitle: 'Paytm and supported wallets',
            onChanged: (value) => setState(() => _method = value),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.lock_outline, size: 18, color: AppColors.aqua),
                    SizedBox(width: 8),
                    Text(
                      'Safe & secure payments',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8),
                Text(
                  'Payment details are encrypted and verified on the server.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: AppColors.coralStrong)),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    'Payment issue?\nCall Urban Tanker support.',
                    style: TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(Icons.support_agent_rounded, color: AppColors.white),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: PrimaryButton(
            label: 'Pay $_amountText',
            isBusy: _starting,
            onPressed: _pay,
          ),
        ),
      ),
    );
  }
}

class _PaymentMethodTile extends StatelessWidget {
  const _PaymentMethodTile({
    required this.value,
    required this.groupValue,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onChanged,
  });

  final String value;
  final String groupValue;
  final IconData icon;
  final String title;
  final String subtitle;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => onChanged(value),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? Theme.of(context).colorScheme.secondaryContainer
                : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outlineVariant,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.aqua),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? AppColors.aqua : AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
