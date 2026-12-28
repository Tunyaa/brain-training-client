package dev.tunyaa.fractionlab;

import java.math.BigInteger;
import java.util.*;
import static dev.tunyaa.fractionlab.Reader.Stroke;

final class Series {
    static final String[] samples = {"5","12","1/2","3/7","12/25","7/4","17/7",
            "1 3/4","2 3/7","12 5/16","5/","5/0","1 3/0"};
    static final String[] groups = {"целые","правильные","неправильные","смешанные","контроль","исправления"};
    static final int CONTROL=4, RETRY=5;
    static final String[] conditions = {
        "Трёхзначные числа", "Обычная запись", "Короткая черта", "Длинная черта",
        "Наклонная черта", "Сначала черта", "Черта в конце", "Сначала знаменатель", "Плотная запись"
    };
    static final String[] instructions = {
        "Перепишите в привычном темпе", "Напишите так, как вам удобно",
        "Сделайте черту чуть уже дроби", "Продлите черту с обеих сторон",
        "Слегка наклоните черту вправо вверх", "Сначала проведите черту, затем пишите цифры",
        "Напишите все цифры, затем проведите черту", "Начните с нижнего числа",
        "Сблизьте цифры, оставив небольшие зазоры"
    };
    static final String[] large = {"250","147/250","250/103","125 137/249"};
    static final String[] repeated = {"7/4","17/7","123/245","12 5/16"};
    final boolean extended;
    final int count;
    Series() { this(false); }
    Series(boolean extended) {
        this.extended=extended;
        count=extended ? large.length+(conditions.length-1)*repeated.length : samples.length*2;
    }
    int block(int id) { return id<large.length ? 0 : 1+(id-large.length)/repeated.length; }
    String condition(int id) {
        if (id>=count) return "Исправление";
        if (extended) return conditions[block(id)];
        return id<samples.length ? "Обычный темп" : "Быстрый темп";
    }
    String hint() {
        if (correcting>=0) return "Перепишите исправленный образец";
        if (extended) return instructions[block(rows.size())];
        return issue(prompt()).isEmpty() ? "Перепишите образец" : "Контроль · повторите как есть";
    }
    static int category(String sample) {
        if (!issue(sample).isEmpty()) return CONTROL;
        if (sample.contains(" ")) return 3;
        if (!sample.contains("/")) return 0;
        BigInteger[] pair=ratio(sample);
        return pair[0].compareTo(pair[1])<0 ? 1 : 2;
    }
    static final class Entry {
        final int id, group, source;
        final String expected;
        final List<Stroke> ink;
        String result, previous, mode;
        long ms;
        boolean flagged;
        Entry(int id, int source, String expected, List<Stroke> ink) {
            this.id=id;
            this.source=source;
            this.expected=expected;
            this.ink=ink;
            group=source>=0 ? RETRY : category(expected);
        }
    }

    final List<Entry> rows = new ArrayList<>();
    int pending, correcting=-1;
    long elapsed, since=-1;
    void start(long now) { if (since<0) since=now; }
    long time(long now) { return elapsed+(since<0 ? 0 : now-since); }
    void stop(long now) { elapsed=time(now); since=-1; }
    String prompt() {
        if (correcting<0) {
            int id=rows.size();
            if (!extended) return samples[id%samples.length];
            return id<large.length ? large[id] : repeated[(id-large.length)%repeated.length];
        }
        String s=rows.get(correcting).expected;
        return s.equals("5/") || s.equals("5/0") ? "5/8" : s.equals("1 3/0") ? "1 3/4" : s;
    }
    int submit(List<Stroke> ink,long now) {
        if (since<0 || ink.isEmpty()) return -1;
        int id=rows.size();
        rows.add(new Entry(id,correcting,prompt(),ink));
        pending++;
        if (rows.size()>=count) stop(now);
        correcting=-1;
        return id;
    }
    void finish(int id,Reader.Reading reading) {
        Entry e=rows.get(id);
        if (e.result!=null) return;
        e.previous=reading.previous;
        e.mode=reading.mode;
        finish(id,reading.result,reading.ms);
    }
    void finish(int id,String result,long ms) {
        Entry e=rows.get(id);
        if (e.result!=null) return;
        if (e.previous==null) e.previous=result;
        e.result=result;
        e.ms=ms;
        pending--;
    }
    boolean ready() { return rows.size()>=count && pending==0 && correcting<0; }
    void clear() {
        for (Entry e:rows) e.ink.clear();
        rows.clear();
    }
    static String issue(String s) {
        if (s.equals("?")) return "Не распознано";
        if (s.endsWith("/")) return "Нет знаменателя";
        if (s.matches(".*/0+")) return "Нулевой знаменатель";
        return "";
    }
    static BigInteger[] ratio(String s) {
        String[] parts=s.split("[ /]");
        int n=parts.length;
        BigInteger d=n==1 ? BigInteger.ONE : new BigInteger(parts[n-1]);
        BigInteger num=new BigInteger(parts[Math.max(0,n-2)]);
        if (n==3) num=num.add(new BigInteger(parts[0]).multiply(d));
        return new BigInteger[]{num,d};
    }
    static boolean equal(String a,String b) {
        if (!issue(a).isEmpty() || !issue(b).isEmpty()) return false;
        BigInteger[] x=ratio(a),y=ratio(b);
        return x[0].multiply(y[1]).equals(y[0].multiply(x[1]));
    }
    String report() {
        StringBuilder out=new StringBuilder("MindKata · Fraction Lab 0.3 · "+(extended?"Расширенная":"Базовая")+" · "+elapsed+" мс ввода\n");
        for (int i=-1;i<groups.length+(extended?conditions.length:0);i++) {
            int n=0,exact=0,value=0,unknown=0,flags=0,old=0,gained=0,lost=0;
            long total=0;
            for (Entry e:rows) {
                if (i>=groups.length) {
                    if (e.source>=0 || block(e.id)!=i-groups.length) continue;
                } else if (i<0 ? e.group>=CONTROL : e.group!=i) continue;
                n++;
                boolean before=e.expected.equals(e.previous), after=e.expected.equals(e.result);
                if (before) old++;
                if (after) exact++;
                if (after && !before) gained++;
                if (before && !after) lost++;
                if (equal(e.expected,e.result)) value++;
                if (e.result.equals("?")) unknown++;
                if (e.flagged) flags++;
                total+=e.ms;
            }
            if (n>0) out.append(i<0?"Основные":i<groups.length?groups[i]:conditions[i-groups.length]).append(" · "+n+" · форма "+exact+"/"+n+
                " ("+Math.round(100.0*exact/n)+"%)"+(i==CONTROL?"":" · значение "+value+"/"+n)+
                " · v0.1 "+old+"/"+n+" (улучшено "+gained+", ухудшено "+lost+") · отказ "+unknown+" · отмечено "+flags+" · среднее "+total/n+" мс\n");
        }
        for (Entry e:rows) {
            out.append("#"+(e.id+1)+(e.source>=0?" повтор #"+(e.source+1):" "+condition(e.id))+
                " "+e.expected+" → "+e.result+" "+issue(e.result)+
                (!e.expected.equals(e.result) && equal(e.expected,e.result)?" равно, другая форма":"")+
                " "+e.ms+" мс · "+e.mode+(!e.result.equals(e.previous)?" · v0.1 → "+e.previous:"")+
                (e.flagged && e.expected.equals(e.result)?" [отметка при совпадении]":e.flagged?" [ошибка чтения]":"")+"\n");
        }
        return out.toString();
    }
}
