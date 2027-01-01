import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_async_view.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/admin_repository.dart';

const adminPrimary = Color(0xFF0E4F58);
const adminPage = Color(0xFFF1F5F9);
const adminBorder = Color(0xFFDCE5E8);
const adminDanger = Color(0xFFBE123C);
const adminInk = Color(0xFF103A3F);
const adminMuted = Color(0xFF58677B);
const adminSuccess = Color(0xFF00845F);
const adminWarning = Color(0xFFAA5600);

class AdminPageHeader extends ConsumerWidget {
  const AdminPageHeader({
    required this.title,
    required this.subtitle,
    this.action,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).asData?.value;
    final name = session?.name ?? '';
    return Container(
      width: double.infinity,
      color: adminPrimary,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ?action,
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Edit profile',
                onPressed: () => context.push<void>('/profile'),
                icon: ProfileAvatar(
                  name: name,
                  imageUrl: session?.avatarUrl,
                  radius: 18,
                  backgroundColor: Colors.white,
                  foregroundColor: adminPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: Color(0xFFD8E6E8), fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class AdminContentCard extends StatelessWidget {
  const AdminContentCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: adminBorder),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class AdminSectionTitle extends StatelessWidget {
  const AdminSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          color: adminInk,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class AdminAsyncBody<T> extends StatelessWidget {
  const AdminAsyncBody({
    required this.value,
    required this.onRetry,
    required this.builder,
    super.key,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T value) builder;

  @override
  Widget build(BuildContext context) {
    return AppAsyncView<T>(
      value: value,
      onRetry: onRetry,
      dataBuilder: builder,
      errorBuilder: (error, _) {
        final failure = error is AdminRequestFailure ? error : null;
        final message = failure?.permissionDenied == true
            ? 'Your admin role does not have permission to view this data.'
            : failure?.offline == true
            ? 'You appear to be offline.'
            : 'We could not load this information.';
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  failure?.permissionDenied == true
                      ? Icons.lock_outline
                      : failure?.offline == true
                      ? Icons.wifi_off_outlined
                      : Icons.cloud_off_outlined,
                  color: adminMuted,
                  size: 34,
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: adminMuted),
                ),
                if (failure?.permissionDenied != true) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class AdminEmptyState extends StatelessWidget {
  const AdminEmptyState({required this.title, required this.detail, super.key});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Column(
        children: [
          const Icon(Icons.inbox_outlined, color: adminMuted, size: 34),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: adminInk,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(detail, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class AdminFilterChip extends StatelessWidget {
  const AdminFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: adminPrimary,
      backgroundColor: Colors.white,
      side: const BorderSide(color: adminBorder),
      labelStyle: TextStyle(
        color: selected ? Colors.white : adminMuted,
        fontWeight: FontWeight.w500,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    );
  }
}

Widget adminActionButton({
  required String label,
  required VoidCallback? onPressed,
  bool destructive = false,
  bool outlined = false,
}) {
  final foreground = destructive ? adminDanger : adminPrimary;
  final background = destructive ? adminDanger : adminPrimary;
  return SizedBox(
    height: 50,
    child: outlined
        ? OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: foreground,
              side: BorderSide(color: foreground, width: 1.4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(label),
          )
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: background,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(label),
          ),
  );
}

String adminErrorMessage(Object error, String fallback) =>
    error is AdminRequestFailure ? error.message : fallback;
