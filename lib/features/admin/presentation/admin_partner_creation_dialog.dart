import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/domain/auth_repository.dart';
import '../../auth/domain/entities/auth_result.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/six_digit_otp_dialog.dart';
import '../../../core/storage/session_token_store.dart';
import '../domain/admin_management.dart';
import 'admin_components.dart';

const _unassignedVendorId = '__unassigned__';
const _maximumUploadBytes = 10 * 1024 * 1024;

abstract interface class AdminPartnerUploadPicker {
  Future<AdminPartnerUploadFile?> pickProfilePhoto();
  Future<AdminPartnerUploadFile?> pickDocument();
}

final adminPartnerUploadPickerProvider = Provider<AdminPartnerUploadPicker>(
  (ref) => const DeviceAdminPartnerUploadPicker(),
);

class DeviceAdminPartnerUploadPicker implements AdminPartnerUploadPicker {
  const DeviceAdminPartnerUploadPicker();

  @override
  Future<AdminPartnerUploadFile?> pickProfilePhoto() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 768,
      maxHeight: 768,
    );
    if (image == null) return null;
    final bytes = await image.readAsBytes();
    if (bytes.isEmpty || bytes.length > _maximumUploadBytes) {
      throw const FormatException('Choose a photo up to 10 MB.');
    }
    return AdminPartnerUploadFile(
      fileName: 'driver-profile.jpg',
      bytes: bytes,
      contentType: 'image/jpeg',
    );
  }

  @override
  Future<AdminPartnerUploadFile?> pickDocument() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) return null;
    final file = files.single;
    final size = await file.length();
    if (size == null || size < 1 || size > _maximumUploadBytes) {
      throw const FormatException('Choose a document up to 10 MB.');
    }
    final bytes = await file.readAsBytes();
    final extension = file.extension?.toLowerCase();
    final contentType = switch (extension) {
      'pdf' => 'application/pdf',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => throw const FormatException(
        'Choose a PDF, JPEG, PNG, or WebP document.',
      ),
    };
    return AdminPartnerUploadFile(
      fileName: file.name,
      bytes: bytes,
      contentType: contentType,
    );
  }
}

sealed class AdminPartnerCreation {
  const AdminPartnerCreation();
}

final class AdminVendorCreation extends AdminPartnerCreation {
  const AdminVendorCreation({
    required this.name,
    required this.email,
    required this.password,
    required this.phone,
    required this.businessName,
    required this.serviceZone,
  });

  final String name;
  final String email;
  final String password;
  final String phone;
  final String businessName;
  final String serviceZone;
}

final class AdminDriverCreation extends AdminPartnerCreation {
  const AdminDriverCreation({
    required this.vendorId,
    required this.name,
    required this.mobileE164,
    required this.licenceNumber,
    required this.profilePhoto,
    required this.aadhaarCard,
    required this.drivingLicence,
  });

  final String? vendorId;
  final String name;
  final String mobileE164;
  final String licenceNumber;
  final AdminPartnerUploadFile profilePhoto;
  final AdminPartnerUploadFile aadhaarCard;
  final AdminPartnerUploadFile drivingLicence;
}

final class AdminVehicleCreation extends AdminPartnerCreation {
  const AdminVehicleCreation({
    required this.vendorId,
    required this.registrationNumber,
    required this.capacityLitres,
    required this.registrationCertificate,
    required this.insuranceCopy,
  });

  final String? vendorId;
  final String registrationNumber;
  final int capacityLitres;
  final AdminPartnerUploadFile registrationCertificate;
  final AdminPartnerUploadFile insuranceCopy;
}

class AdminPartnerVendorChoice {
  const AdminPartnerVendorChoice({required this.vendorId});

  final String? vendorId;
}

class AdminPartnerVendorDialog extends StatefulWidget {
  const AdminPartnerVendorDialog({
    required this.vendors,
    required this.currentVendorId,
    required this.allowUnassigned,
    super.key,
  });

  final List<AdminRecord> vendors;
  final String? currentVendorId;
  final bool allowUnassigned;

  @override
  State<AdminPartnerVendorDialog> createState() =>
      _AdminPartnerVendorDialogState();
}

class _AdminPartnerVendorDialogState extends State<AdminPartnerVendorDialog> {
  late String _vendorSelection;

  @override
  void initState() {
    super.initState();
    _vendorSelection = widget.currentVendorId ?? _unassignedVendorId;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Assign to vendor'),
    content: SizedBox(
      width: 420,
      child: DropdownButtonFormField<String>(
        key: const ValueKey('admin-partner-vendor-assignment'),
        initialValue: _vendorSelection,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Vendor',
          border: OutlineInputBorder(),
        ),
        items: [
          if (widget.allowUnassigned)
            const DropdownMenuItem(
              value: _unassignedVendorId,
              child: Text('No vendor assigned'),
            ),
          if (!widget.allowUnassigned && widget.currentVendorId == null)
            const DropdownMenuItem(
              value: _unassignedVendorId,
              enabled: false,
              child: Text('Select a vendor'),
            ),
          if (widget.currentVendorId != null &&
              !widget.vendors.any(
                (vendor) => _value(vendor, 'id') == widget.currentVendorId,
              ))
            DropdownMenuItem(
              value: widget.currentVendorId!,
              child: const Text('Current vendor'),
            ),
          for (final vendor in widget.vendors)
            DropdownMenuItem(
              value: _value(vendor, 'id'),
              child: Text(
                '${_value(vendor, 'business_name', 'Vendor')} · '
                '${_value(vendor, 'verification', 'unknown')}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (value) {
          if (value != null) setState(() => _vendorSelection = value);
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed:
            !widget.allowUnassigned && _vendorSelection == _unassignedVendorId
            ? null
            : () => Navigator.pop(
                context,
                AdminPartnerVendorChoice(
                  vendorId: _vendorSelection == _unassignedVendorId
                      ? null
                      : _vendorSelection,
                ),
              ),
        child: const Text('Save'),
      ),
    ],
  );
}

class AdminPartnerCreationDialog extends ConsumerStatefulWidget {
  const AdminPartnerCreationDialog({
    required this.type,
    required this.vendors,
    this.vendorLoadError,
    super.key,
  });

  final String type;
  final List<AdminRecord> vendors;
  final String? vendorLoadError;

  @override
  ConsumerState<AdminPartnerCreationDialog> createState() =>
      _AdminPartnerCreationDialogState();
}

class _AdminPartnerCreationDialogState
    extends ConsumerState<AdminPartnerCreationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _businessNameController = TextEditingController();
  final _serviceZoneController = TextEditingController();
  final _licenceController = TextEditingController();
  final _registrationController = TextEditingController();
  final _capacityController = TextEditingController();

  String _vendorSelection = _unassignedVendorId;
  AdminPartnerUploadFile? _driverPhoto;
  AdminPartnerUploadFile? _aadhaarCard;
  AdminPartnerUploadFile? _drivingLicence;
  AdminPartnerUploadFile? _vehicleRegistrationCertificate;
  AdminPartnerUploadFile? _vehicleInsuranceCopy;
  String? _uploadError;
  bool _phoneVerified = false;
  bool _verifyingPhone = false;
  String _verifiedPhone = '';

  String? get _vendorId =>
      _vendorSelection == _unassignedVendorId ? null : _vendorSelection;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _businessNameController.dispose();
    _serviceZoneController.dispose();
    _licenceController.dispose();
    _registrationController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Add ${_label(widget.type)}'),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.type == 'vendors') ..._vendorFields(),
            if (widget.type == 'drivers') ..._driverFields(),
            if (widget.type == 'vehicles') ..._vehicleFields(),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Create')),
    ],
  );

  List<Widget> _vendorFields() => [
    _field(
      'account-name',
      'Account name',
      _nameController,
      maxLength: 60,
      textCapitalization: TextCapitalization.words,
    ),
    _field(
      'account-email',
      'Account email',
      _emailController,
      keyboardType: TextInputType.emailAddress,
      validator: _emailValidator,
    ),
    _field(
      'account-password',
      'Initial password',
      _passwordController,
      obscureText: true,
      validator: _passwordValidator,
    ),
    _verifiedPhoneField(keyName: 'contact-phone', label: 'Contact phone'),
    _field(
      'business-name',
      'Business name',
      _businessNameController,
      textCapitalization: TextCapitalization.words,
    ),
    _field(
      'service-zone',
      'Service zone',
      _serviceZoneController,
      textCapitalization: TextCapitalization.words,
    ),
    const Padding(
      padding: EdgeInsets.only(top: 8),
      child: Text(
        'The vendor account will use this password and be marked pending '
        'approval. Share the password securely.',
        style: TextStyle(color: adminMuted),
      ),
    ),
  ];

  List<Widget> _driverFields() => [
    if (widget.vendorLoadError != null) _vendorLoadNotice(),
    _vendorDropdown(),
    _field(
      'driver-name',
      'Driver name',
      _nameController,
      textCapitalization: TextCapitalization.words,
    ),
    _verifiedPhoneField(keyName: 'driver-phone', label: 'Mobile number'),
    _field(
      'driver-licence',
      'Licence number',
      _licenceController,
      minimumLength: 3,
      textCapitalization: TextCapitalization.characters,
    ),
    _uploadField(
      keyName: 'driver-profile-photo',
      label: 'Driver profile photo (required)',
      file: _driverPhoto,
      onPick: () => _pickUpload(
        ref.read(adminPartnerUploadPickerProvider).pickProfilePhoto,
        (file) => _driverPhoto = file,
      ),
    ),
    _uploadField(
      keyName: 'driver-aadhaar',
      label: 'Aadhaar card (required)',
      file: _aadhaarCard,
      onPick: () => _pickUpload(
        ref.read(adminPartnerUploadPickerProvider).pickDocument,
        (file) => _aadhaarCard = file,
      ),
    ),
    _uploadField(
      keyName: 'driver-driving-licence',
      label: 'Driving licence copy (required)',
      file: _drivingLicence,
      onPick: () => _pickUpload(
        ref.read(adminPartnerUploadPickerProvider).pickDocument,
        (file) => _drivingLicence = file,
      ),
    ),
    if (_uploadError != null)
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _uploadError!,
            style: const TextStyle(color: adminDanger),
          ),
        ),
      ),
    const Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Text(
        'Documents: PDF or image (JPG, PNG, WebP) · up to 10 MB each. '
        'Profile photo must be an image.',
        style: TextStyle(color: adminMuted),
      ),
    ),
    const Padding(
      padding: EdgeInsets.only(top: 8),
      child: Text(
        'The driver will be marked pending approval.',
        style: TextStyle(color: adminMuted),
      ),
    ),
  ];

  List<Widget> _vehicleFields() => [
    if (widget.vendorLoadError != null) _vendorLoadNotice(),
    _vendorDropdown(),
    _field(
      'vehicle-registration',
      'Registration number',
      _registrationController,
      minimumLength: 3,
      textCapitalization: TextCapitalization.characters,
    ),
    _field(
      'vehicle-capacity',
      'Capacity (litres)',
      _capacityController,
      keyboardType: TextInputType.number,
      validator: _capacityValidator,
    ),
    _uploadField(
      keyName: 'vehicle-rc',
      label: 'Vehicle RC (required)',
      file: _vehicleRegistrationCertificate,
      onPick: () => _pickUpload(
        ref.read(adminPartnerUploadPickerProvider).pickDocument,
        (file) => _vehicleRegistrationCertificate = file,
      ),
    ),
    _uploadField(
      keyName: 'vehicle-insurance',
      label: 'Vehicle insurance copy (required)',
      file: _vehicleInsuranceCopy,
      onPick: () => _pickUpload(
        ref.read(adminPartnerUploadPickerProvider).pickDocument,
        (file) => _vehicleInsuranceCopy = file,
      ),
    ),
    if (_uploadError != null)
      Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _uploadError!,
            style: const TextStyle(color: adminDanger),
          ),
        ),
      ),
    const Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Text(
        'Documents: PDF or image (JPG, PNG, WebP) · up to 10 MB each.',
        style: TextStyle(color: adminMuted),
      ),
    ),
    const Padding(
      padding: EdgeInsets.only(top: 8),
      child: Text(
        'The vehicle will be marked pending approval.',
        style: TextStyle(color: adminMuted),
      ),
    ),
  ];

  Widget _vendorLoadNotice() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      'Vendor options could not be loaded (${widget.vendorLoadError}). '
      'You can still create this asset without a vendor.',
      style: const TextStyle(color: adminWarning),
    ),
  );

  Widget _vendorDropdown() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      key: const ValueKey('admin-partner-vendor-create'),
      initialValue: _vendorSelection,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Vendor (optional)',
        border: OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem(
          value: _unassignedVendorId,
          child: Text('No vendor assigned · link later'),
        ),
        for (final vendor in widget.vendors)
          DropdownMenuItem(
            value: _value(vendor, 'id'),
            child: Text(
              '${_value(vendor, 'business_name', 'Vendor')} · '
              '${_value(vendor, 'verification', 'unknown')}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _vendorSelection = value);
      },
    ),
  );

  Widget _uploadField({
    required String keyName,
    required String label,
    required AdminPartnerUploadFile? file,
    required VoidCallback onPick,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        key: ValueKey('admin-partner-$keyName'),
        onPressed: onPick,
        icon: Icon(
          file == null ? Icons.upload_file : Icons.check_circle_outline,
        ),
        label: Text(
          file == null ? label : '$label · ${file.fileName}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          maximumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
    ),
  );

  Future<void> _pickUpload(
    Future<AdminPartnerUploadFile?> Function() pick,
    void Function(AdminPartnerUploadFile) save,
  ) async {
    setState(() => _uploadError = null);
    try {
      final file = await pick();
      if (file != null && mounted) setState(() => save(file));
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _uploadError =
              error.message ?? 'The file picker could not be opened.',
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _uploadError = error.message);
    }
  }

  Widget _verifiedPhoneField({
    required String keyName,
    required String label,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: ValueKey('admin-partner-$keyName'),
      controller: _phoneController,
      keyboardType: TextInputType.phone,
      validator: _phoneValidator,
      onChanged: (_) {
        if (_phoneVerified) setState(() => _phoneVerified = false);
      },
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixIcon: TextButton(
          onPressed: _verifyingPhone ? null : _verifyPhone,
          child: Text(
            _phoneVerified
                ? 'Verified'
                : _verifyingPhone
                ? 'Checking'
                : 'Verify',
          ),
        ),
      ),
    ),
  );

  Widget _field(
    String keyName,
    String label,
    TextEditingController controller, {
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool obscureText = false,
    int minimumLength = 2,
    int? maxLength,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: ValueKey('admin-partner-$keyName'),
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      obscureText: obscureText,
      maxLength: maxLength,
      validator:
          validator ?? (value) => _requiredValidator(value, minimumLength),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Future<void> _verifyPhone() async {
    if (!_formKey.currentState!.validate()) return;
    final phone = _phoneController.text.trim();
    final tokenStore = ref.read(sessionTokenStoreProvider);
    final accessToken = await tokenStore.readAccessToken();
    final refreshToken = await tokenStore.readRefreshToken();
    setState(() => _verifyingPhone = true);
    try {
      final repository = ref.read(authRepositoryProvider);
      final challenge = await repository.requestOtp(phoneNumber: phone);
      if (!mounted) return;
      final code = await showDialog<String>(
        context: context,
        builder: (_) => const SixDigitOtpDialog(
          title: 'Verify mobile number',
          message: 'Enter the 6-digit code sent to this mobile number.',
        ),
      );
      if (code == null || !mounted) return;
      final result = await repository.verifyOtp(
        challengeId: challenge.challengeId,
        phoneNumber: challenge.phoneNumber,
        code: code,
      );
      if (result is! Authenticated) {
        throw const AuthException('The mobile number could not be verified.');
      }
      if (accessToken != null && refreshToken != null) {
        await tokenStore.writeTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        );
      }
      if (!mounted) return;
      setState(() {
        _phoneVerified = true;
        _verifiedPhone = phone;
      });
    } on AuthException catch (error) {
      if (mounted) setState(() => _uploadError = error.message);
    } finally {
      if (mounted) setState(() => _verifyingPhone = false);
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (widget.type != 'vehicles' &&
        (!_phoneVerified || _verifiedPhone != _phoneController.text.trim())) {
      setState(
        () => _uploadError =
            'Verify the mobile number before creating the account.',
      );
      return;
    }
    if (widget.type == 'drivers' &&
        (_driverPhoto == null ||
            _aadhaarCard == null ||
            _drivingLicence == null)) {
      setState(
        () => _uploadError =
            'Upload the profile photo and both driver documents.',
      );
      return;
    }
    if (widget.type == 'vehicles' &&
        (_vehicleRegistrationCertificate == null ||
            _vehicleInsuranceCopy == null)) {
      setState(
        () => _uploadError = 'Upload the vehicle RC and insurance copy.',
      );
      return;
    }

    final creation = switch (widget.type) {
      'vendors' => AdminVendorCreation(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        phone: _phoneController.text.trim(),
        businessName: _businessNameController.text.trim(),
        serviceZone: _serviceZoneController.text.trim(),
      ),
      'drivers' => AdminDriverCreation(
        vendorId: _vendorId,
        name: _nameController.text.trim(),
        mobileE164: _phoneController.text.trim(),
        licenceNumber: _licenceController.text.trim(),
        profilePhoto: _driverPhoto!,
        aadhaarCard: _aadhaarCard!,
        drivingLicence: _drivingLicence!,
      ),
      'vehicles' => AdminVehicleCreation(
        vendorId: _vendorId,
        registrationNumber: _registrationController.text.trim(),
        capacityLitres: int.parse(_capacityController.text.trim()),
        registrationCertificate: _vehicleRegistrationCertificate!,
        insuranceCopy: _vehicleInsuranceCopy!,
      ),
      _ => throw ArgumentError.value(widget.type, 'type'),
    };
    Navigator.pop(context, creation);
  }
}

class AdminPartnerDocumentsUpdateDialog extends ConsumerStatefulWidget {
  const AdminPartnerDocumentsUpdateDialog({required this.type, super.key});

  final String type;

  @override
  ConsumerState<AdminPartnerDocumentsUpdateDialog> createState() =>
      _AdminPartnerDocumentsUpdateDialogState();
}

class _AdminPartnerDocumentsUpdateDialogState
    extends ConsumerState<AdminPartnerDocumentsUpdateDialog> {
  final Map<String, AdminPartnerUploadFile> _files = {};
  String? _error;

  List<(String, String)> get _requiredDocuments => switch (widget.type) {
    'driver' => const [
      ('profile_photo', 'Driver profile photo'),
      ('aadhaar_card', 'Aadhaar card'),
      ('driving_licence', 'Driving licence copy'),
    ],
    'vehicle' => const [
      ('vehicle_rc', 'Vehicle RC'),
      ('vehicle_insurance', 'Vehicle insurance copy'),
    ],
    _ => throw ArgumentError.value(widget.type, 'type'),
  };

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('Update ${widget.type} documents'),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (type, label) in _requiredDocuments)
            _uploadField(type, label),
          if (_error != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _error!,
                  style: const TextStyle(color: adminDanger),
                ),
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Documents: PDF or image (JPG, PNG, WebP) · up to 10 MB each.',
              style: TextStyle(color: adminMuted),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'New documents will be marked pending review.',
              style: TextStyle(color: adminMuted),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Upload documents')),
    ],
  );

  Widget _uploadField(String type, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: OutlinedButton.icon(
      key: ValueKey('admin-partner-update-$type'),
      onPressed: () => _pick(type),
      icon: Icon(
        _files.containsKey(type)
            ? Icons.check_circle_outline
            : Icons.upload_file,
      ),
      label: Text(
        _files[type]?.fileName ?? '$label (required)',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );

  Future<void> _pick(String type) async {
    setState(() => _error = null);
    try {
      final picker = ref.read(adminPartnerUploadPickerProvider);
      final file = type == 'profile_photo'
          ? await picker.pickProfilePhoto()
          : await picker.pickDocument();
      if (file != null && mounted) setState(() => _files[type] = file);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = error.message ?? 'The file picker could not be opened.',
        );
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  void _submit() {
    if (_requiredDocuments.any(
      (document) => !_files.containsKey(document.$1),
    )) {
      setState(() => _error = 'Choose each required document before saving.');
      return;
    }
    Navigator.pop(context, Map<String, AdminPartnerUploadFile>.of(_files));
  }
}

String? _requiredValidator(String? value, [int minimumLength = 2]) =>
    value == null || value.trim().length < minimumLength
    ? 'Enter at least $minimumLength characters.'
    : null;

String? _emailValidator(String? value) {
  final email = value?.trim() ?? '';
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
      ? null
      : 'Enter a valid email address.';
}

String? _passwordValidator(String? value) =>
    (value?.length ?? 0) >= 8 ? null : 'Use at least 8 characters.';

String? _phoneValidator(String? value) =>
    RegExp(r'^\d{10}$').hasMatch(value?.trim() ?? '')
    ? null
    : 'Enter a 10-digit phone number.';

String? _capacityValidator(String? value) {
  final capacity = int.tryParse(value?.trim() ?? '');
  return capacity != null && capacity > 0
      ? null
      : 'Enter a positive capacity in litres.';
}

String _value(AdminRecord record, String key, [String fallback = '']) {
  final value = record[key];
  return value == null || value.toString().isEmpty
      ? fallback
      : value.toString();
}

String _label(String value) {
  final singular = value.endsWith('s')
      ? value.substring(0, value.length - 1)
      : value;
  return '${singular[0].toUpperCase()}${singular.substring(1)}';
}
