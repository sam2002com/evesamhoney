import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'honeycomb.dart';

/// How many mounted screens want to run under the phone's navigation area.
final _fullBleed = ValueNotifier<int>(0);

/// Wraps a screen whose background reaches the very bottom of the phone
/// (splash, sign-in), so no green strip is laid over it.
class FullBleed extends StatefulWidget {
  final Widget child;
  const FullBleed({Key? key, required this.child}) : super(key: key);

  @override
  State<FullBleed> createState() => _FullBleedState();
}

class _FullBleedState extends State<FullBleed> {
  @override
  void initState() {
    super.initState();
    // The bar is an ancestor, so it can only be told after this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => _fullBleed.value++);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _fullBleed.value--);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Paints the phone's navigation area green under every page except
/// [FullBleed] ones. Android draws edge to edge, so setting the system bar
/// colour alone is not enough.
class GreenSystemBar extends StatelessWidget {
  final Widget child;
  const GreenSystemBar({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: _fullBleed,
        child: child,
        builder: (context, bleeding, child) {
          final full = bleeding > 0;
          final bottom = full ? 0.0 : MediaQuery.of(context).padding.bottom;
          final color = full ? AppColors.headerGradient.last : AppColors.logoGreen;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              systemNavigationBarColor: color,
              systemNavigationBarDividerColor: color,
              systemNavigationBarIconBrightness: Brightness.light,
              systemNavigationBarContrastEnforced: false,
            ),
            child: ColoredBox(
              color: AppColors.logoGreen,
              child: Stack(children: [
                Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: bottom,
                    child: const CustomPaint(painter: HoneycombPainter(header: true, drop: 0))),
                Positioned.fill(
                  bottom: bottom,
                  child: MediaQuery.removePadding(context: context, removeBottom: !full, child: child!),
                ),
              ]),
            ),
          );
        },
      );
}
