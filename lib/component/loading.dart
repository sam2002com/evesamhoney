
import 'dart:math' as math;

import 'package:flutter/material.dart';



class LoadingAnimation extends StatefulWidget {
   double size;
   LoadingAnimation(this.size){
   }
   @override
   _AnimateLoading createState() => _AnimateLoading();
}

class _AnimateLoading extends State<LoadingAnimation> with SingleTickerProviderStateMixin {

   late final AnimationController _controller = AnimationController(vsync: this, duration: Duration(seconds: 2))..repeat();
   @override
   Widget build(BuildContext context) {
      return Container(
         height: widget.size,
         width: widget.size,
        child: Stack(
          children: [
            Center(
               child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, child) {
                     return Transform.rotate(
                        angle: _controller.value * 2 * math.pi,
                        child: child,
                     );
                  },
                  child:  Image.asset("assets/images/loading_flag_b.png"),
               ),
            ),
             Center(
                child: AnimatedBuilder(
                   animation: _controller,
                   builder: (_, child) {
                      return Transform.rotate(
                         angle: _controller.value * 4 * math.pi,
                         child: child,
                      );
                   },
                   child:  Image.asset("assets/images/loading_flag_r.png"),
                ),
             ),
             Center(
                child: AnimatedBuilder(
                   animation: _controller,
                   builder: (_, child) {
                      return Transform.rotate(
                         angle: _controller.value * 6 * math.pi,
                         child: child,
                      );
                   },
                   child:  Image.asset("assets/images/loading_flag_g.png"),
                ),
             ),
          ],
        ),
      );
   }
   @override
   dispose() {
      _controller.dispose(); // you need this
      super.dispose();
   }
}