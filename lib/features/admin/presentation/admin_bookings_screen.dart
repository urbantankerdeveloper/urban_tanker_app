import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_bookings.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminBookingsScreen extends ConsumerStatefulWidget {
  const AdminBookingsScreen({super.key});

  @override
  ConsumerState<AdminBookingsScreen> createState() =>
      _AdminBookingsScreenState();
}

class _AdminBookingsScreenState extends ConsumerState<AdminBookingsScreen> {
  static const _filters = [
    ('All', 'all'),
    ('Unassigned', 'unassigned'),
    ('Active', 'active'),
    ('Delivered', 'delivered'),
    ('Cancelled', 'cancelled'),
  ];

  final _searchController = TextEditingController();
  Timer? _searchTimer;
  String _search = '';
  String _filter = 'all';
  int _page = 1;

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = (page: _page, status: _filter, search: _search);
    final bookings = ref.watch(adminBookingsProvider(query));
    return Column(
      children: [
        const AdminPageHeader(
          title: 'Bookings',
          subtitle: 'Search, filter and act',
        ),
        Expanded(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Booking ID, name or mobile',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                            icon: const Icon(Icons.close),
                            tooltip: 'Clear search',
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 54,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  children: [
                    for (final filter in _filters)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: AdminFilterChip(
                          label: filter.$1,
                          selected: _filter == filter.$2,
                          onTap: () => setState(() {
                            _filter = filter.$2;
                            _page = 1;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: adminPrimary,
                  onRefresh: () async =>
                      ref.invalidate(adminBookingsProvider(query)),
                  child: AdminAsyncBody(
                    value: bookings,
                    onRetry: () => ref.invalidate(adminBookingsProvider(query)),
                    builder: (data) => data.rows.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            children: [
                              const AdminContentCard(
                                child: AdminEmptyState(
                                  title: 'No bookings found',
                                  detail:
                                      'Try another search or status filter.',
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                            itemCount: data.rows.length + 1,
                            itemBuilder: (context, index) {
                              if (index == data.rows.length) {
                                return _pagination(data);
                              }
                              final booking = data.rows[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _BookingCard(
                                  booking: booking,
                                  onTap: () => context.push(
                                    '/admin/bookings/${Uri.encodeComponent(booking.id)}',
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pagination(AdminBookingPage data) {
    final pageCount = (data.total / data.pageSize).ceil().clamp(1, 999999);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            data.total == 0 ? 'No results' : 'Page $_page of $pageCount',
            style: const TextStyle(color: adminMuted),
          ),
          Row(
            children: [
              IconButton(
                onPressed: _page > 1 ? () => setState(() => _page--) : null,
                tooltip: 'Previous page',
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                onPressed: _page < pageCount
                    ? () => setState(() => _page++)
                    : null,
                tooltip: 'Next page',
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onSearchChanged(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _search = value.trim();
        _page = 1;
      });
    });
    setState(() {});
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking, required this.onTap});

  final AdminBookingSummary booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = booking.scheduledFor == null
        ? 'Schedule pending'
        : DateFormat('d MMM · h:mm a').format(booking.scheduledFor!);
    final statusColor = _statusColor(booking.status);
    final serviceName = booking.serviceCode
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
    return AdminContentCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${booking.reference} · ${_rupees(booking.amountPaise)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: adminInk,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$serviceName ${booking.capacityLitres > 0 ? '· ${_capacity(booking.capacityLitres)}' : ''} · ${booking.customerName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: adminMuted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${booking.address} · $date',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: adminMuted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _statusLabel(booking.status),
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _statusLabel(String value) => value
    .split('_')
    .map(
      (word) =>
          word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}',
    )
    .join(' ');

Color _statusColor(String status) => switch (status) {
  'pending_vendor' => adminWarning,
  'delivered' => adminSuccess,
  'cancelled' => adminDanger,
  _ => adminPrimary,
};

String _rupees(int paise) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
).format(paise / 100);

String _capacity(int litres) {
  if (litres < 1000) return '$litres KL';
  final kilolitres = litres / 1000;
  final value = kilolitres == kilolitres.roundToDouble()
      ? kilolitres.toInt().toString()
      : kilolitres.toString();
  return '$value KL';
}
