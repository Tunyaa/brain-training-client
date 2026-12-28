import 'dart:math';
import 'hundred/generator.dart';

class Cipher {
  // Private glyphs in KataKey.ttf follow this exact order.
  static const symbols = '△□◇☆♡♧♤☀☾♫☂⚑♖♘♛☁⚓✈✉✂✎☕⚙⚡☃☎⌛⌂☻✿';
  static const operations = '+−×÷';
  static const digits = ['', '02468', '0123456789'];
  final String values;
  final String glyphs;
  Cipher(Level level, this.glyphs) : values = operations + digits[level.index];

  factory Cipher.random(Level level, Random random) {
    final pool = List.generate(symbols.length, (i) => 0xe000 + i)
      ..shuffle(random);
    return Cipher(
      level,
      String.fromCharCodes(pool.take(4 + digits[level.index].length)),
    );
  }

  String encode(String text) => text.split('').map((ch) {
    final index = values.indexOf(ch);
    return index < 0 ? ch : glyphs[index];
  }).join();

  List<Task> generate(int count, Random random) {
    if (count != 10 && count != 30) throw ArgumentError.value(count);
    return List.generate(count, (i) {
      final op = operations[random.nextInt(4)];
      int draw(int limit) => 1 + random.nextInt(limit);
      final a = draw(op == '÷' ? 10 : 9);
      final b = draw(op == '÷' ? 10 : 9);
      final (left, right, answer) = switch (op) {
        '+' => (a, b, a + b),
        '−' => (max(a, b), min(a, b), (a - b).abs()),
        '×' => (a, b, a * b),
        _ => (a * b, b, a),
      };
      return (
        number: i + 1,
        expression: (text: encode('$left $op $right'), answer: answer),
      );
    });
  }
}
