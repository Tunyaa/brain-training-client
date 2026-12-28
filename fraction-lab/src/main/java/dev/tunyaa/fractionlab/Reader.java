package dev.tunyaa.fractionlab;

import java.util.*;

final class Reader {
    static final class Stroke {
        final List<float[]> points = new ArrayList<>();
        float left = Float.MAX_VALUE, top = Float.MAX_VALUE, right = -Float.MAX_VALUE, bottom = -Float.MAX_VALUE;
        void add(float x, float y) {
            points.add(new float[]{x,y});
            left = Math.min(left,x);
            right = Math.max(right,x);
            top = Math.min(top,y);
            bottom = Math.max(bottom,y);
        }
        float x() { return (left + right)/2; }
        float y() { return (top + bottom)/2; }
        float width() { return right - left; }
        float height() { return bottom - top; }
    }

    interface Digits { String read(List<Stroke> strokes) throws Exception; }

    // Prefer a long detached bar with ink on both sides over a digit crossbar.
    static String read(List<Stroke> ink, Digits digits) throws Exception {
        float best = 0;
        List<Stroke> whole = null, upper = null, lower = null;
        for (Stroke line : ink) {
            float w = line.width();
            if (w <= 0 || line.height() > .25*w) continue;
            List<Stroke> a = new ArrayList<>(), b = new ArrayList<>(), c = new ArrayList<>();
            boolean valid = true;
            float tallest = 0;
            for (Stroke s : ink) {
                if (line == s) continue;
                if (s.x() < line.left && s.right < line.left + .12*w) {
                    a.add(s);
                    continue;
                }
                if (s.x() > line.right + .22*w ||
                        (s.top < line.y() - .09*w && s.bottom > line.y() + .09*w)) {
                    valid = false;
                    break;
                }
                tallest = Math.max(tallest,s.height());
                (s.y() < line.y() ? b : c).add(s);
            }
            if (!valid || b.isEmpty() || tallest == 0 || w < .42*tallest) continue;
            if (c.isEmpty()) {
                float gap = Float.MAX_VALUE;
                for (Stroke s : b) gap = Math.min(gap,line.y()-s.bottom);
                if (gap < .045*tallest) continue;
            }
            float score = w * (c.isEmpty() ? 1 : 3);
            if (score > best) {
                best = score;
                whole = a;
                upper = b;
                lower = c;
            }
        }
        if (upper == null) return digits.read(ink);
        String prefix = whole.isEmpty() ? "" : digits.read(whole)+" ";
        return prefix+digits.read(upper)+"/"+(lower.isEmpty() ? "" : digits.read(lower));
    }
}
