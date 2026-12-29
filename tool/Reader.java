package dev.tunyaa.inkcheck.brain_training;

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

    // Separate detached signs and baseline punctuation before digit recognition.
    // The target value and the exercise level are intentionally unavailable.
    static String decimal(List<Stroke> ink, Digits digits) {
        if (ink.isEmpty()) return "?";
        List<Stroke> lines = new ArrayList<>(ink);
        lines.sort(Comparator.comparingDouble(Stroke::x));
        float height = 0, bottom = 0;
        for (Stroke line : lines) {
            if (line.height() > height) {
                height = line.height();
                bottom = line.bottom;
            }
        }
        if (height <= 0) return "?";
        String sign = "";
        for (int i = 0; i < Math.min(2, lines.size()); i++) {
            Stroke bar = lines.get(i);
            if (bar.width() < height*.18f || bar.height() > bar.width()*.32f
                    || bottom-bar.y() < height*.18f || bottom-bar.y() > height*.85f) continue;
            Stroke vertical = null;
            boolean leading = true;
            for (Stroke line : lines) {
                if (line == bar || line.left > bar.right) continue;
                if (vertical == null && line.x() > bar.left && line.x() < bar.right
                        && line.top < bar.y() && line.bottom > bar.y()
                        && line.width() < bar.width()*.45f) vertical = line;
                else leading = false;
            }
            if (!leading) continue;
            sign = vertical == null ? "-" : "+";
            lines.remove(bar);
            if (vertical != null) lines.remove(vertical);
            break;
        }
        try {
            for (int i = 1; i < lines.size()-1; i++) {
                Stroke dot = lines.get(i);
                if (dot.width() > height*.24f || dot.height() > height*.34f
                        || dot.y() < bottom-height*.23f) continue;
                if (dot.x() <= lines.get(i-1).right || dot.x() >= lines.get(i+1).left) continue;
                return sign + digits.read(lines.subList(0,i)) + ","
                    + digits.read(lines.subList(i+1,lines.size()));
            }
            return lines.isEmpty() ? "?" : sign + digits.read(lines);
        } catch (Exception unreadable) {
            return "?";
        }
    }

    // Prefer a long detached bar with ink on both sides over a digit crossbar.
    static final class Layout {
        final List<Stroke> whole, upper, lower;
        final String mode;
        Layout(String mode,List<Stroke> whole,List<Stroke> upper,List<Stroke> lower) {
            this.mode=mode;
            this.whole=whole;
            this.upper=upper;
            this.lower=lower;
        }
        String recognize(Digits digits) throws Exception {
            String prefix=whole.isEmpty() ? "" : digits.read(whole)+" ";
            return prefix+digits.read(upper)+"/"+(lower.isEmpty() ? "" : digits.read(lower));
        }
    }

    static Layout original(List<Stroke> ink) {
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
        return upper==null ? null : new Layout("черта",whole,upper,lower);
    }

    // Only reconsider original integer readings. Require two aligned rows
    // and a nearly straight stroke between them, independent of stroke order.
    static Layout recover(List<Stroke> ink) {
        Layout best=null;
        float bestScore=0;
        for (Stroke line:ink) {
            float w=line.width();
            if (w<=0 || line.height()>.5*w) continue;
            float[] start=line.points.get(0), end=line.points.get(line.points.size()-1);
            if (Math.abs(end[0]-start[0])<.75*w) continue;
            float slope=(end[1]-start[1])/(end[0]-start[0]);
            float error=0;
            for (float[] p:line.points)
                error=Math.max(error,Math.abs(p[1]-start[1]-slope*(p[0]-start[0])));
            if (error>.18*w) continue;
            List<Stroke> left=new ArrayList<>(), above=new ArrayList<>(), below=new ArrayList<>();
            boolean valid=true;
            for (Stroke s:ink) {
                if (line==s) continue;
                float centerY=start[1]+slope*(Math.max(line.left,Math.min(s.x(),line.right))-start[0]);
                if (s.x()<line.left+.06*w && s.right<line.left+.32*w) {
                    left.add(s);
                    continue;
                }
                if (s.x()>line.right+.65*w || s.height()>3*w) {
                    valid=false;
                    break;
                }
                float tolerance=Math.max(.08f*w,.23f*s.height());
                if (s.bottom<=centerY+tolerance && s.y()<centerY) above.add(s);
                else if (s.top>=centerY-tolerance && s.y()>centerY) below.add(s);
                else { valid=false; break; }
            }
            if (!valid || above.isEmpty() || below.isEmpty()) continue;
            float a=rowCenter(above,w), b=rowCenter(below,w);
            float offset=Math.abs(a-line.x())+Math.abs(b-line.x());
            if (Float.isNaN(offset) || offset>.96*w || Math.abs(a-b)>.74*w) continue;
            float score=w-.45f*offset-error;
            if (score>bestScore) {
                bestScore=score;
                best=new Layout("доп. проверка",left,above,below);
            }
        }
        return best;
    }

    static float rowCenter(List<Stroke> row,float width) {
        float l=Float.MAX_VALUE,r=-Float.MAX_VALUE,h=0;
        for (Stroke s:row) {
            l=Math.min(l,s.left);
            r=Math.max(r,s.right);
            h=Math.max(h,s.height());
        }
        return h<.10*width ? Float.NaN : (l+r)/2;
    }

    static String read(List<Stroke> ink, Digits digits) {
        try {
            Layout layout = original(ink);
            if (layout == null) layout = recover(ink);
            return layout == null ? digits.read(ink) : layout.recognize(digits);
        } catch (Exception failure) {
            return "?";
        }
    }
}
