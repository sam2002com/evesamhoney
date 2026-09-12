import 'package:flutter/material.dart';

import '../config.dart';


class AccountImageHolder extends StatefulWidget {
  double size;
  String image;
  double ?elevation=null;

  AccountImageHolder({required this.image, required this.size, double ?elevation}){
    if(elevation!=null){
      this.elevation=elevation;
    }
  }
  @override
  _AnimateLoading createState() => _AnimateLoading();
}

class _AnimateLoading extends State<AccountImageHolder> with SingleTickerProviderStateMixin {

  late final AnimationController _controller = AnimationController(vsync: this, duration: Duration(seconds: 2))..repeat();
  @override
  Widget build(BuildContext context) {
    return Card(
      color:  Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular( widget.size/2 ),
      ),
      elevation: widget.elevation,
      child: Container(
        height: widget.size,
        width: widget.size,
        child: Container(
         margin: EdgeInsets.all(1),
         decoration: BoxDecoration(
           color: Colors.black,
           borderRadius:BorderRadius.all(Radius.circular(widget.size/2)) ,
         ),
         child: ClipRRect(
            borderRadius:BorderRadius.all(Radius.circular(widget.size/2)) ,
             child: Image(
               fit: BoxFit.cover,
               image: widget.image==""? Image.asset("assets/images/acc_avator.png",   ).image: Image.network(Globals.server+"../media/"+ widget.image,  ).image,
             )
         ),
       ),
      ),
    );
  }
  @override
  dispose() {
    _controller.dispose(); // you need this
    super.dispose();
  }
}