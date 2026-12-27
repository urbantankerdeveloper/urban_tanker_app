import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_management.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminCouponsScreen extends ConsumerStatefulWidget {
  const AdminCouponsScreen({super.key});

  @override
  ConsumerState<AdminCouponsScreen> createState() => _AdminCouponsScreenState();
}

class _AdminCouponsScreenState extends ConsumerState<AdminCouponsScreen> {
  int _page = 1;
  String? _busyId;

  @override
  Widget build(BuildContext context) {
    final coupons = ref.watch(adminCouponsProvider(_page));
    return Column(
      children: [
        AdminPageHeader(
          title: 'Coupons',
          subtitle: 'Manage offers, discount caps and expiry dates',
          action: IconButton(
            tooltip: 'Create coupon',
            onPressed: _busyId == 'create' ? null : _createCoupon,
            icon: const Icon(Icons.add_circle_outline, color: Colors.white),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async => ref.invalidate(adminCouponsProvider(_page)),
            child: AdminAsyncBody(
              value: coupons,
              onRetry: () => ref.invalidate(adminCouponsProvider(_page)),
              builder: (data) => data.rows.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        AdminContentCard(
                          child: AdminEmptyState(
                            title: 'No coupons yet',
                            detail: 'Create a coupon to publish an offer.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      itemCount: data.rows.length + 1,
                      itemBuilder: (context, index) {
                        if (index == data.rows.length) {
                          return _pagination(data.total, data.pageSize);
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _couponCard(data.rows[index]),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _couponCard(AdminRecord coupon) {
    final id = _string(coupon['id']);
    final active = coupon['is_active'] == true;
    final percentage = coupon['discount_type'] == 'percentage';
    final discount = _number(coupon['discount_value']);
    final maxDiscountPaise = _numberOrNull(coupon['max_discount_paise']);
    final expires = _string(coupon['valid_until']);
    return AdminContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _string(coupon['code'], 'Coupon'),
                  style: const TextStyle(
                    color: adminInk,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                active ? 'ACTIVE' : 'INACTIVE',
                style: TextStyle(
                  color: active ? adminSuccess : adminMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _string(coupon['title']),
            style: const TextStyle(color: adminMuted),
          ),
          const SizedBox(height: 8),
          Text(
            '${percentage ? '${_money(discount)}%' : '₹${_money(discount)}'} off'
            '${maxDiscountPaise == null ? '' : ' · Max ₹${_money(maxDiscountPaise / 100)}'}',
            style: const TextStyle(
              color: adminInk,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            'Expires ${_dateLabel(expires)}',
            style: const TextStyle(color: adminMuted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: adminActionButton(
                  label: 'Edit',
                  outlined: true,
                  onPressed: _busyId == id ? null : () => _editCoupon(coupon),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: adminActionButton(
                  label: active ? 'Deactivate' : 'Activate',
                  onPressed: _busyId == id
                      ? null
                      : () => _setActive(coupon, !active),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pagination(int total, int pageSize) {
    final lastPage = (total / pageSize).ceil().clamp(1, 999999);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Page $_page of $lastPage',
            style: const TextStyle(color: adminMuted),
          ),
          Row(
            children: [
              IconButton(
                tooltip: 'Previous page',
                onPressed: _page > 1 ? () => setState(() => _page--) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Next page',
                onPressed: _page < lastPage
                    ? () => setState(() => _page++)
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _createCoupon() async {
    final values = await _showEditor();
    if (values == null) return;
    await _run('create', () async {
      await ref
          .read(adminManagementRepositoryProvider)
          .createCoupon(
            code: values.code,
            label: values.label,
            discount: values.discount,
            maxDiscountRupees: values.maxDiscountRupees,
            expires: values.expires,
          );
      if (mounted) setState(() => _page = 1);
      ref.invalidate(adminCouponsProvider);
    });
  }

  Future<void> _editCoupon(AdminRecord coupon) async {
    final expires = DateTime.tryParse(_string(coupon['valid_until']));
    final values = await _showEditor(
      code: _string(coupon['code']),
      label: _string(coupon['title']),
      discount: coupon['discount_type'] == 'percentage'
          ? '${_money(_number(coupon['discount_value']))}%'
          : _money(_number(coupon['discount_value'])),
      maxDiscountRupees: _numberOrNull(coupon['max_discount_paise']) == null
          ? ''
          : _money(_number(coupon['max_discount_paise']) / 100),
      expires: expires,
      editing: true,
    );
    if (values == null) return;
    final id = _string(coupon['id']);
    await _run(id, () async {
      await ref
          .read(adminManagementRepositoryProvider)
          .updateCoupon(
            id: id,
            label: values.label,
            discount: values.discount,
            maxDiscountRupees: values.maxDiscountRupees,
            updateMaxDiscount: true,
            expires: values.expires,
            active: null,
          );
      ref.invalidate(adminCouponsProvider(_page));
    });
  }

  Future<void> _setActive(AdminRecord coupon, bool active) async {
    final id = _string(coupon['id']);
    await _run(id, () async {
      await ref
          .read(adminManagementRepositoryProvider)
          .updateCoupon(
            id: id,
            label: null,
            discount: null,
            maxDiscountRupees: null,
            updateMaxDiscount: false,
            expires: null,
            active: active,
          );
      ref.invalidate(adminCouponsProvider(_page));
    });
  }

  Future<void> _run(String id, Future<void> Function() action) async {
    setState(() => _busyId = id);
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Coupon saved.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              adminErrorMessage(
                error,
                'Could not save the coupon. Please retry.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<_CouponValues?> _showEditor({
    String code = '',
    String label = '',
    String discount = '',
    String maxDiscountRupees = '',
    DateTime? expires,
    bool editing = false,
  }) async {
    final codeController = TextEditingController(text: code);
    final labelController = TextEditingController(text: label);
    final discountController = TextEditingController(text: discount);
    final maxController = TextEditingController(text: maxDiscountRupees);
    DateTime selectedExpiry =
        expires ?? DateTime.now().add(const Duration(days: 30));
    String? validationError;
    try {
      return await showDialog<_CouponValues>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(editing ? 'Edit coupon' : 'Create coupon'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!editing) ...[
                    TextField(
                      controller: codeController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Coupon code',
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: labelController,
                    decoration: const InputDecoration(labelText: 'Offer name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: discountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Discount (e.g. 10% or 100)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: maxController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Maximum discount (₹, optional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Valid through'),
                    subtitle: Text(
                      _dateLabel(selectedExpiry.toIso8601String()),
                    ),
                    trailing: const Icon(Icons.calendar_month_outlined),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: selectedExpiry,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now().add(
                          const Duration(days: 3650),
                        ),
                      );
                      if (date != null) {
                        setDialogState(() => selectedExpiry = date);
                      }
                    },
                  ),
                  if (validationError != null)
                    Text(
                      validationError!,
                      style: const TextStyle(color: adminDanger),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final discountValue = discountController.text.trim();
                  final numericDiscount = double.tryParse(
                    discountValue.endsWith('%')
                        ? discountValue.substring(0, discountValue.length - 1)
                        : discountValue,
                  );
                  final maxValue = maxController.text.trim().isEmpty
                      ? null
                      : double.tryParse(maxController.text.trim());
                  if (labelController.text.trim().length < 2 ||
                      numericDiscount == null ||
                      numericDiscount <= 0 ||
                      discountValue.contains('%') && numericDiscount > 100 ||
                      maxController.text.trim().isNotEmpty &&
                          (maxValue == null || maxValue <= 0) ||
                      !editing && codeController.text.trim().length < 2) {
                    setDialogState(
                      () => validationError = 'Enter valid coupon details.',
                    );
                    return;
                  }
                  Navigator.pop(
                    dialogContext,
                    _CouponValues(
                      code: codeController.text.trim(),
                      label: labelController.text.trim(),
                      discount: discountValue,
                      maxDiscountRupees: maxValue,
                      expires: selectedExpiry,
                    ),
                  );
                },
                child: Text(editing ? 'Save changes' : 'Create'),
              ),
            ],
          ),
        ),
      );
    } finally {
      codeController.dispose();
      labelController.dispose();
      discountController.dispose();
      maxController.dispose();
    }
  }
}

class _CouponValues {
  const _CouponValues({
    required this.code,
    required this.label,
    required this.discount,
    required this.maxDiscountRupees,
    required this.expires,
  });

  final String code;
  final String label;
  final String discount;
  final double? maxDiscountRupees;
  final DateTime expires;
}

String _string(Object? value, [String fallback = '']) =>
    value is String && value.isNotEmpty ? value : fallback;

double _number(Object? value) => value is num ? value.toDouble() : 0;

double? _numberOrNull(Object? value) => value is num ? value.toDouble() : null;

String _money(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);

String _dateLabel(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return 'Not set';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
