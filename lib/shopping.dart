import 'dart:math';

const easyWeights = [50, 100, 200, 250, 500, 2000];
const shoppingLengths = [5, 10, 20];

int packageWeight(int level, Random rng) {
  if (level == 1) return easyWeights[rng.nextInt(easyWeights.length)];
  final step = level == 2 ? 10 : 1;
  final grams = 50 + step * rng.nextInt(1950 ~/ step);
  return grams >= 1000 ? grams + step : grams;
}

class Offer implements Comparable<Offer> {
  const Offer(this.price, this.grams);
  final int price, grams;
  @override
  int compareTo(Offer other) =>
      (price * other.grams).compareTo(other.price * grams);
  List<int> toJson() => [price, grams];
}
