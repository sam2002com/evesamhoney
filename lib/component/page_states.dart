import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The loading, empty and error views every screen shares.
class AppLoading extends StatelessWidget {
  const AppLoading({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) =>
      const Center(child: SizedBox(width: 32, height: 32, child: CircularProgressIndicator(strokeWidth: 3)));
}

class AppEmpty extends StatelessWidget {
  final String message;
  final IconData icon;
  const AppEmpty(this.message, {Key? key, this.icon = Icons.inbox_outlined}) : super(key: key);

  @override
  Widget build(BuildContext context) => _StateView(icon: icon, message: message);
}

class AppError extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const AppError(this.message, {Key? key, this.onRetry}) : super(key: key);

  @override
  Widget build(BuildContext context) => _StateView(
        icon: Icons.cloud_off_outlined,
        message: message,
        tint: AppColors.dangerSoft,
        colour: AppColors.danger,
        action: onRetry == null
            ? null
            : OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
      );
}

class _StateView extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color tint;
  final Color colour;
  final Widget? action;
  const _StateView({required this.icon, required this.message, this.tint = AppColors.tint, this.colour = AppColors.honeyDark, this.action});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
              child: Icon(icon, size: 34, color: colour),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, height: 1.4, color: AppColors.textSecondary)),
            if (action != null) ...[const SizedBox(height: AppSpacing.lg), action!],
          ]),
        ),
      );
}
