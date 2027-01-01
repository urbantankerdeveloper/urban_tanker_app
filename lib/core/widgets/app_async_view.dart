import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class AppAsyncView<T> extends StatelessWidget {
  const AppAsyncView({
    required this.value,
    required this.dataBuilder,
    required this.onRetry,
    this.loadingBuilder,
    this.errorBuilder,
    this.isEmpty,
    this.emptyBuilder,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T value) dataBuilder;
  final VoidCallback onRetry;
  final Widget Function()? loadingBuilder;
  final Widget Function(Object error, StackTrace stackTrace)? errorBuilder;
  final bool Function(T value)? isEmpty;
  final Widget Function()? emptyBuilder;

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => loadingBuilder?.call() ?? const _AppSkeleton(),
      error: (error, stackTrace) =>
          errorBuilder?.call(error, stackTrace) ??
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('We could not load this information.'),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
      data: (data) {
        if (isEmpty?.call(data) ?? false) {
          return emptyBuilder?.call() ?? const Center(child: Text('Nothing here yet'));
        }
        return dataBuilder(data);
      },
    );
  }
}

class _AppSkeleton extends StatelessWidget {
  const _AppSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SkeletonBar(width: 180, height: 18),
          SizedBox(height: 12),
          _SkeletonBar(width: double.infinity, height: 96),
          SizedBox(height: 12),
          _SkeletonBar(width: double.infinity, height: 96),
          SizedBox(height: 12),
          _SkeletonBar(width: 220, height: 18),
        ],
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.line,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}
