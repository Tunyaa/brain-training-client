import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(
  debugShowCheckedModeBanner: false,
  title: 'Тренировка мозга',
  home: Scaffold(
    body: Center(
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
));
