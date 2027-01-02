import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_select.dart';
import '../../../../core/widgets/primary_button.dart';
import '../domain/customer_repository.dart';
import '../domain/customer_saved_address.dart';
import '../domain/customer_service.dart';
import 'customer_payment_options.dart';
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
  final _customerNameController = TextEditingController();
  final _idempotencyKey = _uuid.v4();

  CustomerService? _service;
  DateTime _deliveryDate = DateTime.now().add(const Duration(days: 1));
  String _preferredTime = _times[0];
  String _paymentMethod = 'gateway';
  BookingPhoneVerification? _phoneVerification;
  BookingQuote? _quote;
  String? _checkoutId;
  String? _phoneChallengeId;
  String? _error;
  int _step = 0;
  bool _loadingPhoneStatus = true;
  bool _sendingOtp = false;
  bool _verifyingOtp = false;
  bool _loadingQuote = false;
  bool _submitting = false;
  bool _loadingCurrentLocation = false;
  bool _loadingSavedAddresses = false;
  bool _bookingForSelf = true;
  bool _priorityBooking = false;
  int _tankerCount = 1;
  String _siteType = 'Home';

  @override
  void initState() {
    super.initState();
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
    _locationController.dispose();
    _capacityController.dispose();
    _detailsController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    _customerNameController.dispose();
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

  Future<void> _useCurrentLocation() async {
    if (_loadingCurrentLocation) return;
    setState(() {
      _loadingCurrentLocation = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _setLocationError('Turn on location services and try again.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        _setLocationError('Allow location access to use your location.');
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        _setLocationError(
          'Location access is blocked. Allow it in your device settings.',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      final placemarks = await Geocoding().placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (!mounted) return;
      if (placemarks.isEmpty) {
        _setLocationError(
          'Your location was found, but its address could not be resolved. Enter it manually.',
        );
        return;
      }
      final address = _formatPlacemark(placemarks.first);
      if (address.isEmpty) {
        _setLocationError(
          'Your location was found, but its address could not be resolved. Enter it manually.',
        );
        return;
      }
      setState(() {
        _locationController.text = address;
        _quote = null;
        _error = null;
      });
    } on LocationServiceDisabledException {
      _setLocationError('Turn on location services and try again.');
    } on PermissionDeniedException {
      _setLocationError('Allow location access to use your location.');
    } on TimeoutException {
      _setLocationError('Your current location could not be found in time.');
    } on PlatformException {
      _setLocationError('Your current location could not be loaded.');
    } finally {
      if (mounted) setState(() => _loadingCurrentLocation = false);
    }
  }

  void _setLocationError(String message) {
    if (mounted) setState(() => _error = message);
  }

  String _formatPlacemark(Placemark placemark) {
    final parts = <String?>[
      placemark.name,
      placemark.street,
      placemark.subLocality,
      placemark.locality,
      placemark.subAdministrativeArea,
      placemark.administrativeArea,
      placemark.postalCode,
    ];
    return parts
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toSet()
        .join(', ');
  }

  Future<void> _selectSavedAddress() async {
    if (_loadingSavedAddresses) return;
    setState(() {
      _loadingSavedAddresses = true;
      _error = null;
    });
    try {
      final addresses = await ref
          .read(customerRepositoryProvider)
          .getSavedAddresses();
      if (!mounted) return;
      if (addresses.isEmpty) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('No saved addresses'),
            content: const Text(
              'You can enter a delivery address manually or use your current location.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        );
        return;
      }
      final selected = await showDialog<CustomerSavedAddress>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Choose a saved address'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: addresses.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final address = addresses[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    address.isDefault
                        ? '${address.label} · Default'
                        : address.label,
                  ),
                  subtitle: Text(address.fullAddress),
                  onTap: () => Navigator.pop(context, address),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (selected == null || !mounted) return;
      setState(() {
        _locationController.text = selected.fullAddress;
        _quote = null;
        _error = null;
      });
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loadingSavedAddresses = false);
    }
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
      customerName: _bookingForSelf
          ? null
          : _customerNameController.text.trim(),
      siteType: _siteType,
      priority: _priorityBooking,
      tankerCount: _tankerCount,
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
    final paymentOptions = ref
        .read(customerPaymentOptionsProvider)
        .asData
        ?.value;
    if (paymentOptions == null) {
      setState(
        () => _error = 'Payment options could not be loaded. Try again.',
      );
      return;
    }
    if (!paymentOptions.allows(_paymentMethod)) {
      setState(
        () => _error =
            'That payment method is no longer available. Choose another.',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (_paymentMethod == 'gateway') {
        final checkout = await ref
            .read(customerRepositoryProvider)
            .createBookingCheckout(
              draft: draft,
              idempotencyKey: _idempotencyKey,
            );
        _checkoutId = checkout.checkoutId;
        if (!mounted) return;
        context.push<void>(
          Uri(
            path: '/customer/payment',
            queryParameters: {
              'checkoutId': checkout.checkoutId,
              'amount': checkout.amountPaise.toString(),
            },
          ).toString(),
        );
      } else {
        if (_checkoutId != null && _paymentMethod == 'wallet') {
          throw const CustomerRequestException(
            'Complete the online checkout or choose cash on delivery before switching payment methods.',
          );
        }
        final repository = ref.read(customerRepositoryProvider);
        final receipt = _checkoutId != null && _paymentMethod == 'cod'
            ? await repository.settleCheckoutCashOnDelivery(_checkoutId!)
            : await repository.placeBooking(
                draft: draft,
                paymentMethod: _paymentMethod,
                idempotencyKey: _idempotencyKey,
              );
        if (!mounted) return;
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
    final paymentOptions = ref.watch(customerPaymentOptionsProvider);
    ref.listen(customerPaymentOptionsProvider, (previous, next) {
      final options = next.asData?.value;
      if (options == null || options.allows(_paymentMethod)) return;
      final preferredMethod = options.preferredMethod;
      if (preferredMethod != null && mounted) {
        setState(() => _paymentMethod = preferredMethod);
      }
    });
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Row(
                children: List.generate(4, (index) {
                  final complete = index <= _step;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index == 3 ? 0 : 6),
                      decoration: BoxDecoration(
                        color: complete ? AppColors.primary : AppColors.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    _stepTitle,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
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
                    _verificationStep(paymentOptions)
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
                      isBusy: _loadingQuote || _submitting,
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
        Text(
          'Who is this booking for?',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: const Text('Booking for myself'),
                selected: _bookingForSelf,
                onSelected: (_) => setState(() => _bookingForSelf = true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                label: const Text('Someone else'),
                selected: !_bookingForSelf,
                onSelected: (_) => setState(() => _bookingForSelf = false),
              ),
            ),
          ],
        ),
        if (!_bookingForSelf) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _customerNameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Customer / company name',
            ),
          ),
        ],
        const SizedBox(height: 14),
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
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _loadingCurrentLocation ? null : _useCurrentLocation,
              icon: _loadingCurrentLocation
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_outlined, size: 17),
              label: Text(
                _loadingCurrentLocation
                    ? 'Finding location…'
                    : 'Use current location',
              ),
            ),
            OutlinedButton.icon(
              onPressed: _loadingSavedAddresses ? null : _selectSavedAddress,
              icon: _loadingSavedAddresses
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.location_on_outlined, size: 17),
              label: Text(
                _loadingSavedAddresses ? 'Loading addresses…' : 'Saved address',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Booking type',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: const Text('Normal booking'),
                selected: !_priorityBooking,
                onSelected: (_) => setState(() => _priorityBooking = false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ChoiceChip(
                label: const Text('Priority booking'),
                selected: _priorityBooking,
                onSelected: (_) => setState(() => _priorityBooking = true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Site type',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: ['Home', 'Apartment', 'Business', 'Project']
              .map(
                (type) => ChoiceChip(
                  label: Text(type),
                  selected: _siteType == type,
                  onSelected: (_) => setState(() => _siteType = type),
                ),
              )
              .toList(growable: false),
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
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['3 KL', '6 KL', '9 KL', '12 KL', '15 KL']
              .map(
                (capacity) => ChoiceChip(
                  label: Text(capacity),
                  selected: _capacityController.text == capacity,
                  onSelected: (_) => setState(() {
                    _capacityController.text = capacity;
                    _quote = null;
                  }),
                ),
              )
              .toList(growable: false),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              'Tankers',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: _tankerCount > 1
                  ? () => setState(() => _tankerCount--)
                  : null,
              icon: const Icon(Icons.remove),
            ),
            Text(
              '$_tankerCount',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _tankerCount++),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _selectDate,
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(DateFormat('EEE, d MMM yyyy').format(_deliveryDate)),
        ),
        const SizedBox(height: 10),
        AppSelect<String>(
          value: _preferredTime,
          label: 'Preferred time',
          items: {for (final time in _times) time: _displayTime(time)},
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

  Widget _verificationStep(AsyncValue<CustomerPaymentOptions> paymentOptions) {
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
        paymentOptions.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Payment options could not be loaded. Try again.',
                style: TextStyle(color: AppColors.coralStrong),
              ),
              TextButton(
                onPressed: () => ref.invalidate(customerPaymentOptionsProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
          data: (options) {
            if (options.preferredMethod == null) {
              return const Text(
                'No payment methods are currently available.',
                style: TextStyle(color: AppColors.coralStrong),
              );
            }
            return RadioGroup<String>(
              groupValue: _paymentMethod,
              onChanged: (value) {
                if (value != null) setState(() => _paymentMethod = value);
              },
              child: Column(
                children: [
                  if (options.onlineEnabled)
                    const RadioListTile<String>(
                      value: 'gateway',
                      title: Text('Pay online'),
                      subtitle: Text('Secure payment powered by Razorpay'),
                    ),
                  if (options.walletEnabled)
                    const RadioListTile<String>(
                      value: 'wallet',
                      title: Text('Urban Tanker wallet'),
                      subtitle: Text('Pay using your available balance'),
                    ),
                  if (options.codEnabled)
                    const RadioListTile<String>(
                      value: 'cod',
                      title: Text('Cash on delivery'),
                      subtitle: Text('Pay when the tanker arrives'),
                    ),
                ],
              ),
            );
          },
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
          color: selected
              ? Theme.of(context).colorScheme.secondaryContainer
              : Theme.of(context).colorScheme.surface,
          border: Border.all(
            color: selected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              child: Icon(
                Icons.water_drop_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service.name,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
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
                color: emphasized
                    ? Theme.of(context).colorScheme.onSurface
                    : Theme.of(context).colorScheme.onSurfaceVariant,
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
                color: Theme.of(context).colorScheme.onSurface,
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
