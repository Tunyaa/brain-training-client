package dev.tunyaa.inklab;

import java.util.*;

final class Trial {
    static final List<String> NUMBERS = Arrays.asList("0","1","7","17","25","68","100","-12","-75","1204");

    static List<String> sequence(int rounds, Random random) {
        List<String> out = new ArrayList<>();
        for (int i = 0; i < rounds; i++) {
            List<String> group = new ArrayList<>(NUMBERS);
            Collections.shuffle(group, random);
            out.addAll(group);
        }
        return out;
    }

    // The target is deliberately unavailable when selecting candidates.
    static String read(List<String> candidates) {
        for (String text : candidates) {
            String s = text.replaceAll("[\\s\\p{Z}]", "").replaceAll("[−–—‐‑]", "-");
            if (s.matches("-?[0-9]+")) return s;
        }
        return null;
    }

    static class Entry {
        final String target;
        String value;
        boolean done, failed, waived;
        long ms;
        Entry(String target) { this.target = target; }
        boolean matches() { return target.equals(value); }
        void finish(String value, boolean failed, long ms) {
            if (done) return;
            this.value = value;
            this.failed = failed;
            this.ms = ms;
            done = true;
        }
    }

    static String stats(List<? extends Entry> data) {
        int ok = 0, missing = 0, errors = 0, waived = 0;
        long sum = 0, max = 0;
        for (Entry e : data) {
            if (e.failed) errors++;
            else if (e.value == null) missing++;
            else if (e.matches()) ok++;
            if (!e.matches() && e.waived) waived++;
            sum += e.ms;
            max = Math.max(max, e.ms);
        }
        int n = data.size(), wrong = n - ok - missing - errors;
        return "Совпало " + ok + " из " + n + "  ·  " + Math.round(100.0 * ok / n) + "%"+
            "\nДругих чисел: " + wrong + "  ·  Без числа: " + missing +
            "\nСбоев: " + errors + "  ·  Снято отметок: " + waived +
            "\nОсталось проверить: " + (n-ok-waived) +
            "\nОтклик: в среднем " + (sum/n) + " мс, макс. " + max + " мс";
    }
}
