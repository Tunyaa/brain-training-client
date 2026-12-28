import 'dart:math';
import 'shopping.dart';

const tolerances = [5, 3, 1];

Offer randomOffer(int level, Random rng) {
  final grams = packageWeight(level, rng);
  final minPrice = (grams + 19) ~/ 20;
  return Offer(minPrice + rng.nextInt(5 * grams - minPrice + 1), grams);
}

class UnitPrice {
  UnitPrice(this.offer, this.level);
  final Offer offer;
  final int level;
  int get numerator => offer.price * 1000;
  int get denominator => offer.grams * 100;
  int get tolerance => tolerances[level - 1];
  int ceilPercent(int p) => (numerator * p + denominator - 1) ~/ denominator;
  int floorPercent(int p) => numerator * p ~/ denominator;
  int get low => ceilPercent(100 - tolerance);
  int get high => floorPercent(100 + tolerance);
  bool accepts(int? x) => x != null && low <= x && x <= high;
  int rounded(int scale) =>
      (2 * numerator * scale + offer.grams) ~/ (2 * offer.grams);
  String get prompt => '${offer.price} ₽ за ${offer.grams} г';
  String get solution {
    final cents = rounded(100);
    return '${cents ~/ 100},${(cents % 100).toString().padLeft(2, "0")} ₽ · $low–$high ₽';
  }

  List<int> choices(Random rng) {
    final (min, max) = const [(15, 30), (8, 20), (3, 10)][level - 1];
    final pool = [
      for (var n = ceilPercent(100 - max); n <= floorPercent(100 - min); n++) n,
      for (var n = ceilPercent(100 + min); n <= floorPercent(100 + max); n++) n,
    ];
    final first = pool.removeAt(rng.nextInt(pool.length));
    return [first, pool[rng.nextInt(pool.length)], rounded(1)]..shuffle(rng);
  }
}
