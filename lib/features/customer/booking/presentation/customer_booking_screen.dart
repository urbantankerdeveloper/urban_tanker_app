import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/primary_button.dart';
import '../domain/customer_repository.dart';
import '../domain/customer_service.dart';
import 'customer_repository_provider.dart';

class CustomerBookingScreen extends ConsumerStatefulWidget {
  const CustomerBookingScreen({this.initialServiceCode, super.key});

  final String? initialServiceCode;

  @override
  ConsumerState<CustomerBookingScreen> createState() =>
      _CustomerBookingScreenState();
}

class _CustomerBookingScreenState extends ConsumerState<CustomerBookingScreen> {
  static const _times = ['07:00', '10:00', '14:00', '18:00'];
  static const _uuid = Uuid();

  final _locationController = TextEditingController();
  final _capacityController = TextEditingController();
  final _detailsController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _idempotencyKey = _uuid.v4();
  late final Razorpay _razorpay;

  CustomerService? _service;
  DateTime _deliveryDate = DateTime.now().add(const Duration(days: 1));
  String _preferredTime = _times[0];
  String _paymentMethod = 'gateway';
  BookingPhoneVerification? _phoneVerification;
  BookingQuote? _quote;
  String? _phoneChallengeId;
  String? _error;
  int _step = 0;
  bool _loadingPhoneStatus = true;
  bool _sendingOtp = false;
  bool _verifyingOtp = false;
  bool _loadingQuote = false;
  bool _submitting = false;
  bool _startingPayment = false;
  String? _pendingBookingId;
  String? _pendingPaymentOrderId;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    if (widget.initialServiceCode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final services = ref.read(customerServicesProvider).asData?.value;
        if (services == null) return;
        final matching = services.where(
          (service) => service.code == widget.initialServiceCode,
        );
        if (matching.isNotEmpty && mounted) {
          setState(() => _service = matching.first);
        }
      });
    }
    unawaited(_loadPhoneStatus());
  }

  @override
  void dispose() {
    _razorpay.clear();
    _locationController.dispose();
    _capacityController.dispose();
    _detailsController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _loadPhoneStatus() async {
    try {
      final status = await ref
          .read(customerRepositoryProvider)
          .getBookingPhoneVerification();
      if (!mounted) return;
      setState(() {
        _phoneVerification = status;
        _phoneChallengeId = status.challengeId;
        if (status.phone.isNotEmpty) _phoneController.text = status.phone;
        _loadingPhoneStatus = false;
      });
    } on CustomerRequestException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loadingPhoneStatus = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Phone verification status could not be loaded.';
        _loadingPhoneStatus = false;
      });
    }
  }

  Future<void> _requestOtp() async {
    final phone = _phoneController.text.trim();
    if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
      setState(() => _error = 'Enter a valid 10-digit mobile number.');
      return;
    }
    setState(() {
      _sendingOtp = true;
      _error = null;
    });
    try {
      final challengeId = await ref
          .read(customerRepositoryProvider)
          .requestBookingPhoneOtp(phone);
      if (mounted) setState(() => _phoneChallengeId = challengeId);
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  Future<void> _verifyOtp() async {
    final challengeId = _phoneChallengeId;
    if (challengeId == null) {
      setState(() => _error = 'Request a verification code first.');
      return;
    }
    final code = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Enter the 6-digit code.');
      return;
    }
    setState(() {
      _verifyingOtp = true;
      _error = null;
    });
    try {
      await ref
          .read(customerRepositoryProvider)
          .verifyBookingPhoneOtp(
            phone: _phoneController.text.trim(),
            challengeId: challengeId,
            code: code,
          );
      final status = await ref
          .read(customerRepositoryProvider)
          .getBookingPhoneVerification();
      if (mounted) {
        setState(() {
          _phoneVerification = status;
          _phoneChallengeId = status.challengeId;
        });
      }
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _verifyingOtp = false);
    }
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _deliveryDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (selected != null) setState(() => _deliveryDate = selected);
  }

  bool _canAdvance() {
    if (_step == 0 && _service == null) {
      setState(() => _error = 'Choose a service to continue.');
      return false;
    }
    if (_step == 1 && _locationController.text.trim().length < 3) {
      setState(() => _error = 'Enter a delivery address.');
      return false;
    }
    if (_step == 2) {
      final verification = _phoneVerification;
      if (_loadingPhoneStatus) {
        setState(() => _error = 'Checking your phone verification status.');
        return false;
      }
      if (verification == null) {
        setState(() => _error = 'Phone verification status is unavailable.');
        return false;
      }
      if (verification.required && !verification.verified) {
        setState(() => _error = 'Verify your mobile number to continue.');
        return false;
      }
    }
    setState(() {
      _error = null;
      _step++;
      _quote = null;
    });
    return true;
  }

  BookingDraft? _draft() {
    final service = _service;
    if (service == null || _locationController.text.trim().length < 3) {
      return null;
    }
    return BookingDraft(
      service: service,
      location: _locationController.text.trim(),
      deliveryDate: _deliveryDate,
      preferredTime: _preferredTime,
      capacity: _capacityController.text.trim(),
      details: _detailsController.text.trim(),
      phone: _phoneController.text.trim().isEmpty
          ? null
          : _phoneController.text.trim(),
      phoneVerificationChallengeId: _phoneChallengeId,
    );
  }

  Future<void> _loadQuote() async {
    final draft = _draft();
    if (draft == null) {
      setState(() => _error = 'Complete your delivery details first.');
      return;
    }
    setState(() {
      _loadingQuote = true;
      _error = null;
    });
    try {
      final quote = await ref
          .read(customerRepositoryProvider)
          .previewQuote(draft);
      if (mounted) setState(() => _quote = quote);
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'The price quote could not be loaded.');
      }
    } finally {
      if (mounted) setState(() => _loadingQuote = false);
    }
  }

  Future<void> _submitBooking() async {
    final draft = _draft();
    if (draft == null || _quote == null) {
      setState(() => _error = 'Review the current price before booking.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final receipt = await ref
          .read(customerRepositoryProvider)
          .placeBooking(
            draft: draft,
            paymentMethod: _paymentMethod,
            idempotencyKey: _idempotencyKey,
          );
      if (!mounted) return;
      if (_paymentMethod == 'gateway') {
        _pendingBookingId = receipt.id;
        await _startPayment(receipt.id);
      } else {
        _openTracking(receipt.id, receipt.reference);
      }
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Your booking could not be completed.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _startPayment(String bookingId) async {
    setState(() {
      _startingPayment = true;
      _error = null;
    });
    try {
      final order = await ref
          .read(customerRepositoryProvider)
          .createPaymentOrder(bookingId);
      _pendingPaymentOrderId = order.id;
      _razorpay.open({
        'key': order.keyId,
        'amount': order.amountPaise,
        'currency': order.currency,
        'order_id': order.id,
        'name': 'Urban Tanker',
        'description': _service?.name ?? 'Tanker service',
        'prefill': {'contact': _phoneController.text.trim()},
      });
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Online payment could not be started.');
      }
    } finally {
      if (mounted) setState(() => _startingPayment = false);
    }
  }

  void _onPaymentSuccess(PaymentSuccessResponse response) {
    unawaited(_verifyPayment(response));
  }

  Future<void> _verifyPayment(PaymentSuccessResponse response) async {
    final orderId = response.orderId ?? _pendingPaymentOrderId;
    final paymentId = response.paymentId;
    final signature = response.signature;
    if (orderId == null || paymentId == null || signature == null) {
      setState(() => _error = 'Payment confirmation is incomplete.');
      return;
    }
    setState(() {
      _startingPayment = true;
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
      final bookingId = _pendingBookingId;
      if (bookingId != null && mounted) {
        _openTracking(bookingId, '');
      }
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _startingPayment = false);
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    if (mounted) {
      setState(() {
        _error = 'Payment was not completed. You can retry without rebooking.';
      });
    }
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    if (mounted) {
      setState(() {
        _error = 'Complete payment with the selected wallet to continue.';
      });
    }
  }

  void _openTracking(String bookingId, String reference) {
    context.go(
      Uri(
        path: '/customer/tracking',
        queryParameters: {
          'id': bookingId,
          if (reference.isNotEmpty) 'reference': reference,
        },
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(customerServicesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Book a service'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Center(
              child: Text(
                'STEP ${_step + 1} OF 4',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: (_step + 1) / 4,
              minHeight: 3,
              color: AppColors.aqua,
              backgroundColor: AppColors.teal50,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    _stepTitle,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _stepDescription,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 20),
                  if (_step == 0)
                    _serviceStep(services)
                  else if (_step == 1)
                    _detailsStep()
                  else if (_step == 2)
                    _verificationStep()
                  else
                    _reviewStep(),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.coralStrong),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    OutlinedButton(
                      onPressed: _submitting || _loadingQuote
                          ? null
                          : () => setState(() {
                              _step--;
                              _error = null;
                            }),
                      child: const Text('Back'),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: PrimaryButton(
                      label: _step == 3
                          ? _paymentMethod == 'gateway'
                                ? 'Continue to payment'
                                : 'Place booking'
                          : 'Continue',
                      isBusy: _loadingQuote || _submitting || _startingPayment,
                      onPressed: _step == 3
                          ? _quote == null
                                ? _loadQuote
                                : _submitBooking
                          : _canAdvance,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _stepTitle => switch (_step) {
    0 => 'Choose a service',
    1 => 'Where and when?',
    2 => 'Verify and pay',
    _ => 'Review your booking',
  };

  String get _stepDescription => switch (_step) {
    0 => 'Select the tanker service you need.',
    1 => 'Add the delivery site and preferred time.',
    2 => 'Confirm your mobile number and payment option.',
    _ => 'Your final price is calculated securely by Urban Tanker.',
  };

  Widget _serviceStep(AsyncValue<List<CustomerService>> services) {
    return services.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => const Text(
        'The service catalog could not be loaded. Return home and retry.',
        style: TextStyle(color: AppColors.coralStrong),
      ),
      data: (items) => Column(
        children: items
            .map(
              (service) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SelectableService(
                  service: service,
                  selected: service.code == _service?.code,
                  onTap: () => setState(() {
                    _service = service;
                    _error = null;
                  }),
                ),
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  Widget _detailsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _locationController,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Delivery address',
            hintText: 'Street, area and landmark',
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
          onChanged: (_) => setState(() => _quote = null),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _capacityController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Capacity / quantity',
            hintText: 'Enter the required capacity',
            prefixIcon: Icon(Icons.water_drop_outlined),
          ),
          onChanged: (_) => setState(() => _quote = null),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _selectDate,
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(DateFormat('EEE, d MMM yyyy').format(_deliveryDate)),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _preferredTime,
          decoration: const InputDecoration(labelText: 'Preferred time'),
          items: _times
              .map(
                (time) => DropdownMenuItem(
                  value: time,
                  child: Text(_displayTime(time)),
                ),
              )
              .toList(growable: false),
          onChanged: (value) {
            if (value != null) setState(() => _preferredTime = value);
          },
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _detailsController,
          maxLines: 3,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Site instructions',
            hintText: 'Optional access notes for the delivery partner',
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }

  Widget _verificationStep() {
    if (_loadingPhoneStatus) {
      return const Center(child: CircularProgressIndicator());
    }
    final verification = _phoneVerification;
    if (verification == null) {
      return const Text(
        'Phone verification is unavailable. Try again later.',
        style: TextStyle(color: AppColors.coralStrong),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (verification.required && verification.verified) ...[
          const _VerifiedPhoneCard(),
        ] else ...[
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            decoration: const InputDecoration(
              labelText: 'Mobile number',
              prefixText: '+91  ',
              counterText: '',
            ),
          ),
          if (verification.required) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _sendingOtp ? null : _requestOtp,
              child: Text(
                _sendingOtp ? 'Sending code…' : 'Send verification code',
              ),
            ),
            if (_phoneChallengeId != null) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: '6-digit verification code',
                  counterText: '',
                ),
              ),
              TextButton(
                onPressed: _verifyingOtp ? null : _verifyOtp,
                child: Text(
                  _verifyingOtp ? 'Verifying…' : 'Verify mobile number',
                ),
              ),
            ],
          ],
        ],
        const SizedBox(height: 18),
        Text(
          'Payment method',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        RadioGroup<String>(
          groupValue: _paymentMethod,
          onChanged: (value) {
            if (value != null) setState(() => _paymentMethod = value);
          },
          child: const Column(
            children: [
              RadioListTile<String>(
                value: 'gateway',
                title: Text('Pay online'),
                subtitle: Text('Secure payment powered by Razorpay'),
              ),
              RadioListTile<String>(
                value: 'cod',
                title: Text('Cash on delivery'),
                subtitle: Text('Pay when the tanker arrives'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reviewStep() {
    final service = _service;
    if (service == null) {
      return const Text('Choose a service before continuing.');
    }
    final quote = _quote;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ReviewRow(label: 'Service', value: service.name),
        _ReviewRow(label: 'Delivery site', value: _locationController.text),
        _ReviewRow(
          label: 'Delivery time',
          value:
              '${DateFormat('d MMM yyyy').format(_deliveryDate)}, ${_displayTime(_preferredTime)}',
        ),
        if (_capacityController.text.trim().isNotEmpty)
          _ReviewRow(
            label: 'Capacity / quantity',
            value: _capacityController.text.trim(),
          ),
        const Divider(height: 28),
        if (quote == null)
          const Text(
            'Get the current quote to review the final total.',
            style: TextStyle(color: AppColors.muted),
          )
        else ...[
          _ReviewRow(label: 'Subtotal', value: _money(quote.subtotalPaise)),
          _ReviewRow(label: 'GST', value: _money(quote.gstPaise)),
          if (quote.discountPaise > 0)
            _ReviewRow(
              label: 'Discount',
              value: '-${_money(quote.discountPaise)}',
            ),
          const Divider(height: 28),
          _ReviewRow(
            label: 'Total',
            value: _money(quote.totalPaise),
            emphasized: true,
          ),
        ],
        if (_quote != null)
          TextButton(
            onPressed: _loadingQuote ? null : _loadQuote,
            child: const Text('Refresh quote'),
          ),
      ],
    );
  }

  String _displayTime(String value) {
    final hour = int.parse(value.substring(0, 2));
    final period = hour < 12 ? 'AM' : 'PM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '$displayHour:00 $period';
  }

  String _money(int paise) => NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  ).format(paise / 100);
}

class _SelectableService extends StatelessWidget {
  const _SelectableService({
    required this.service,
    required this.selected,
    required this.onTap,
  });

  final CustomerService service;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppColors.teal50 : AppColors.white,
          border: Border.all(
            color: selected ? AppColors.aqua : AppColors.line,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppColors.teal50,
              child: Icon(Icons.water_drop_outlined, color: AppColors.aqua),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service.name,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (service.description.isNotEmpty)
                    Text(
                      service.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
    );
  }
}

class _VerifiedPhoneCard extends StatelessWidget {
  const _VerifiedPhoneCard();

  @override
  Widget build(BuildContext context) {
    return const ListTile(
      tileColor: AppColors.teal50,
      leading: Icon(Icons.verified_outlined, color: AppColors.aqua),
      title: Text('Mobile number verified'),
      subtitle: Text('Your number is ready for booking updates.'),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: emphasized ? AppColors.ink : AppColors.muted,
                fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
                fontSize: emphasized ? 18 : 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
