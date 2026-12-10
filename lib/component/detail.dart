import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Summary card at the top of a record's page.
class DetailHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? status;
  const DetailHeader({Key? key, required this.icon, required this.title, required this.subtitle, this.status}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final active = status == 'active';
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 5),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.tint, borderRadius: BorderRadius.circular(AppRadius.lg)),
            child: Icon(icon, size: 28, color: AppColors.honeyDark),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary)),
              if (status != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                      color: active ? AppColors.successSoft : AppColors.infoSoft, borderRadius: BorderRadius.circular(20)),
                  child: Text(status!.isEmpty ? '' : status![0].toUpperCase() + status!.substring(1).replaceAll('_', ' '),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? AppColors.success : AppColors.info)),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Related rows in one card; tiles inside render without their own card.
class DetailGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const DetailGroup(this.title, {Key? key, required this.children}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      ),
      Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(), children[i]],
        ]),
      ),
    ]);
  }
}
