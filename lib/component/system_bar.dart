import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'honeycomb.dart';

/// Paints the phone's navigation area green under every page. Android draws
/// edge to edge, so setting the system bar colour alone is not enough.
class GreenSystemBar extends StatelessWidget {
  final Widget child;
  const GreenSystemBar({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        systemNavigationBarColor: AppColors.logoGreen,
        systemNavigationBarDividerColor: AppColors.logoGreen,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ColoredBox(
        color: AppColors.logoGreen,
        child: Stack(children: [
          if (bottom > 0)
            Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: bottom,
                child: const CustomPaint(painter: HoneycombPainter(header: true, drop: 0))),
          Positioned.fill(
            bottom: bottom,
            child: MediaQuery.removePadding(context: context, removeBottom: true, child: child),
          ),
        ]),
      ),
    );
  }
}
