import 'package:flutter/material.dart';

class TitledContainer extends StatefulWidget {
  TitledContainer({required this.title, required this.child,this.bordercolor,this.elevation=5, this.idden = 8, this.color,   Key? key}) : super(key: key);
  final Text title;
  final double idden;
  final Widget child;
  final double ?elevation;
  Color ?bordercolor=null;
  Color ?color=null;

  @override
  MyApp createState() => MyApp();
}

class MyApp extends State<TitledContainer>  {

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
  }
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          margin: EdgeInsets.only(top: 2),
          child: Card(
            elevation: widget.elevation,
            color: widget.color,
            child: Container(
              margin: const EdgeInsets.only(top: 0),
              padding: EdgeInsets.all(widget.idden),
              decoration: BoxDecoration(
                border: Border.all(
                  color: widget.bordercolor==null?Colors.blue:widget.bordercolor!,
                ),
                borderRadius: BorderRadius.circular(widget.idden * 0.6),

              ),
              child: widget.child,
            ),
          ),
        ),
        Positioned(
          left: 15,
          right: 15,
          top: 0,
          child: Align(
            alignment: Alignment.topLeft,
            child: Container(
              color: Colors.white,
              child: Text(widget.title.data!, overflow: TextOverflow.ellipsis, style: widget.title.style),
            ),
          ),
        ),
      ],
    );
  }

}