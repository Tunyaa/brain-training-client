package dev.tunyaa.fractionlab;

import org.junit.Test;
import java.util.*;
import static org.junit.Assert.*;
import static dev.tunyaa.fractionlab.Reader.Stroke;

public class SeriesTest {
    Stroke stroke(int x,int y,int x2,int y2) {
        Stroke s=new Stroke();
        s.add(x,y);
        s.add(x2,y2);
        return s;
    }
    @Test public void spatialOrder() throws Exception {
        Stroke bar=stroke(100,50,40,47), a=stroke(10,10,26,80),
            b=stroke(50,5,80,40), c=stroke(50,60,90,95);
        Reader.Digits digits=part->part.contains(a)?"12":part.contains(b)?"5":"16";
        assertEquals("12 5/16",Reader.read(Arrays.asList(c,a,bar,b),digits));
        assertEquals("5/16",Reader.read(Arrays.asList(bar,c,b),digits));
        assertEquals("5/",Reader.read(Arrays.asList(b,bar),digits));
        assertEquals("5",Reader.read(Collections.singletonList(b),digits));
        Stroke cross=stroke(40,22,90,22);
        assertEquals("5",Reader.read(Arrays.asList(b,cross),digits));
    }
    @Test public void values() {
        assertTrue(Series.equal("7/4","1 3/4"));
        assertTrue(Series.equal("2 3/7","17/7"));
        assertTrue(Series.equal("5","10/2"));
        assertFalse(Series.equal("5/","5"));
        assertFalse(Series.equal("1 3/0","1 3/0"));
        assertFalse(Series.equal("?","12"));
        assertFalse(Series.equal("1/2","2/3"));
    }
    @Test public void delayedJobs() {
        Series s=new Series();
        s.start(0);
        List<Stroke> first=new ArrayList<>();
        first.add(stroke(1,1,2,2));
        s.submit(first,2);
        assertEquals(-1,s.submit(new ArrayList<>(),2));
        s.stop(10);
        s.finish(0,"5",4);
        s.start(100);
        for (int i=1;i<Series.count;i++) s.submit(new ArrayList<>(first),110);
        assertEquals(20,s.time(900));
        for (int i=25;i>1;i--) s.finish(i,i==5?"1 3/4":s.rows.get(i).expected,10);
        assertFalse(s.ready());
        s.finish(1,"?",5);
        assertTrue(s.ready());
        assertTrue(s.report().contains("форма 18/20"));
        assertTrue(s.report().contains("значение 19/20"));
        s.correcting=10;
        assertEquals("5/8",s.prompt());
        s.start(1000);
        s.submit(new ArrayList<>(first),1010);
        s.finish(26,"5/8",1);
        assertEquals(30,s.time(1100));
        s.clear();
        assertTrue(first.isEmpty());
        assertTrue(s.rows.isEmpty());
    }
    @Test public void recoverStackedRowsWithoutPrompt() {
        Stroke bar=stroke(100,60,40,40), top=stroke(50,5,80,40),
            bottom=stroke(50,60,90,95), left=stroke(15,10,49,80);
        for (String[] row:new String[][]{{"","7","4"},{"","17","7"},{"1","3","4"},
                {"2","3","7"},{"1","3","0"}}) {
            List<Stroke> ink=new ArrayList<>(Arrays.asList(bottom,top,bar));
            if (!row[0].isEmpty()) ink.add(left);
            Reader.Reading r=Reader.compare(ink,part->part.size()>1 ? String.join("",row) :
                part.contains(top)?row[1]:part.contains(bottom)?row[2]:row[0]);
            assertEquals(String.join("",row),r.previous);
            assertEquals((row[0]+" "+row[1]+"/"+row[2]).trim(),r.result);
            assertTrue(r.mode.contains("доп."));
        }
    }

    @Test public void shortBarAndTouchingDigit() {
        Stroke bar=stroke(30,100,65,100);
        assertEquals("7/4",Reader.read(Arrays.asList(stroke(38,10,58,105),bar,stroke(36,111,59,201)),
            part->part.get(0).top<100?"7":"4"));
        assertNull(Reader.recover(Arrays.asList(stroke(40,0,42,90),bar,stroke(45,50,45,150))));
        assertNull(Reader.recover(Arrays.asList(stroke(40,0,42,90),bar)));
    }
    @Test public void pairedReport() {
        Series s=new Series();
        s.start(0);
        Reader.Reading r=new Reader.Reading();
        r.previous="5";
        r.result="1/2";
        s.submit(Arrays.asList(stroke(0,0,5,5)),5);
        s.finish(0,r);
        assertTrue(s.report().contains("улучшено 0, ухудшено 1"));
        assertTrue(s.report().contains("v0.1 → 5"));
    }
}
