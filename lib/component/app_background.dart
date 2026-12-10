import 'package:flutter/material.dart';

/// The app's page background: a soft sage ground under a tiled texture.
///
/// Kept in one place so the traveller and staff surfaces cannot drift apart.
/// The driver home had the sage colour but not the texture, which is most of
/// why it read as a different app from the traveller side.
class AppBackground extends StatelessWidget {
  final Widget child;

  /// Set when the child may be shorter than the screen and the texture should
  /// still reach the bottom — a short list, or a centred empty state.
  final double? minHeight;

  const AppBackground({
    Key? key,
    required this.child,
    this.minHeight,
  }) : super(key: key);

  /// The ground colour on its own, for a Scaffold that sits under this.
  static const Color ground = Color(0xFFF6F4EF);

  static const BoxDecoration decoration = BoxDecoration(
    color: ground,
    image: DecorationImage(
      image: AssetImage("assets/images/bg.png"),
      // Tiled at its own size rather than stretched: the texture is fine grain
      // and scaling it to the screen turns it into visible blotches.
      fit: BoxFit.none,
      repeat: ImageRepeat.repeat,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints:
          minHeight == null ? null : BoxConstraints(minHeight: minHeight!),
      decoration: decoration,
      child: child,
    );
  }
}
