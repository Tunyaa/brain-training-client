import 'package:flutter/services.dart';
import 'hundred/attempt.dart';

class InkReader {
  static const channel = MethodChannel('mindkata/ink');

  static Future<bool> prepare({bool download = false}) async {
    try {
      return await channel.invokeMethod<bool>(download ? 'download' : 'ready')
              .timeout(Duration(seconds: download ? 120 : 8)) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> read(Drawing drawing) async {
    try {
      return await channel.invokeMethod<String>('read', drawing)
              .timeout(const Duration(seconds: 15)) ??
          'Не распознано';
    } catch (_) {
      return 'Сбой проверки';
    }
  }
}
