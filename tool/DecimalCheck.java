package dev.tunyaa.inkcheck.brain_training;

import java.util.List;

// Deterministic stroke segmentation tests. Digit recognition itself runs on Android.
final class DecimalCheck {
    static Reader.Stroke line(int x, int y, int endX, int endY) {
        Reader.Stroke s = new Reader.Stroke();
        s.add(x, y);
        s.add(endX, endY);
        return s;
    }

    static void expect(String expected, Reader.Stroke... lines) {
        String actual = Reader.decimal(List.of(lines), group -> "1".repeat(group.size()));
        if (!expected.equals(actual)) throw new AssertionError(expected + " vs " + actual);
    }

    public static void main(String[] args) {
        var sign = line(0, 50, 35, 51);
        var cross = line(17, 26, 18, 75);
        var one = line(60, 0, 60, 100);
        var dot = line(78, 99, 78, 99);
        var comma = line(78, 92, 75, 110);
        var tenth = line(105, 0, 105, 100);
        var last = line(145, 0, 145, 100);
        expect("-1,11", sign, one, comma, tenth, last);
        expect("-1,1", one, tenth, dot, sign);
        expect("+1,1", cross, sign, one, dot, tenth);
        expect("11", one, tenth);
        expect("-1", sign, one);
        expect("?");
    }
}
