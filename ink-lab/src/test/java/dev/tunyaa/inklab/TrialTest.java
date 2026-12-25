package dev.tunyaa.inklab;

import java.util.*;
import org.junit.Test;
import static org.junit.Assert.*;

public class TrialTest {
    @Test public void signedAndUnrecognized() {
        assertEquals("-12", Trial.read(Arrays.asList("a","− 12","12")));
        assertEquals("75", Trial.read(Arrays.asList("75","25")));
        assertNull(Trial.read(Arrays.asList("I","-","2.5","3a")));
        assertNull(Trial.read(Collections.emptyList()));
    }
    @Test public void balanced() {
        List<String> plan = Trial.sequence(4,new Random(42));
        assertEquals(40,plan.size());
        for (String s: Trial.NUMBERS) assertEquals(4,Collections.frequency(plan,s));
    }
    @Test public void lateAndRepeatedResults() {
        Trial.Entry a = new Trial.Entry("25"), b = new Trial.Entry("1");
        b.finish(null,false,32);
        a.finish("25",false,20);
        b.finish("1",false,21);
        b.waived = true;
        String s = Trial.stats(Arrays.asList(a,b));
        assertTrue(s.contains("50%"));
        assertTrue(s.contains("Без числа: 1"));
        assertTrue(s.contains("Осталось проверить: 0"));
    }
}
