import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A ListTile drawn as the app's card row. Inside a Card or a dialog it stays a
/// plain tile, and a lone bold title is drawn as a section heading.
class AppTile extends StatelessWidget {
  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool? dense;
  final bool isThreeLine;
  final EdgeInsetsGeometry? contentPadding;

  const AppTile({
    Key? key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.dense,
    this.isThreeLine = false,
    this.contentPadding,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final nested = context.findAncestorWidgetOfExactType<Card>() != null ||
        context.findAncestorWidgetOfExactType<Dialog>() != null;
    final t = title;
    final heading = t is Text && t.style?.fontWeight == FontWeight.w700 && leading == null && subtitle == null && trailing == null && onTap == null;
    if (heading && !nested) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
        child: Text(t.data ?? '', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      );
    }
    final icon = leading;
    final tile = ListTile(
      leading: icon is Icon && !nested
          ? Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(color: AppColors.tint, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Icon(icon.icon, size: 22, color: icon.color ?? AppColors.honeyDark),
            )
          : icon,
      title: title,
      subtitle: subtitle,
      trailing: trailing ?? (onTap != null && !nested ? const Icon(Icons.chevron_right, color: AppColors.textMuted) : null),
      onTap: onTap,
      onLongPress: onLongPress,
      dense: dense,
      isThreeLine: isThreeLine,
      contentPadding: contentPadding,
    );
    if (nested) return tile;
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: dense == true ? 3 : 5),
      clipBehavior: Clip.antiAlias,
      child: tile,
    );
  }
}
