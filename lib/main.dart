import 'package:flutter/widgets.dart';

void main() => runApp(
  const Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: Color(0xfff5f7fa),
      child: Center(
        child: DefaultTextStyle(
          style: TextStyle(color: Color(0xff19314b), fontSize: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Тренировка мозга'),
              Text('100 примеров', style: TextStyle(fontSize: 32)),
              Text('Уровни в разработке'),
            ],
          ),
        ),
      ),
    ),
  ),
);
