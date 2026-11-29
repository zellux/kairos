package org.wereader.kindle;

public final class PullDownGestureTest {
    private static void expect(int actual, int expected) {
        if (actual != expected) throw new AssertionError("Expected " + expected + ", got " + actual);
    }
    public static void main(String[] args) {
        PullDownGesture g = new PullDownGesture();
        expect(g.event(0, 600, 400, 10, 1, true), g.PASS);
        expect(g.event(2, 600, 700, 200, 1, true), g.PASS);
        expect(g.event(1, 600, 700, 210, 1, true), g.PASS);
        expect(g.event(0, 600, 20, 300, 1, true), g.HOLD);
        expect(g.event(1, 600, 20, 350, 1, true), g.FLUSH);
        expect(g.event(0, 600, 20, 400, 1, true), g.HOLD);
        expect(g.event(2, 610, 200, 550, 1, true), g.OPEN);
        expect(g.event(2, 610, 250, 560, 1, false), g.DROP);
        expect(g.event(1, 610, 250, 600, 1, false), g.DROP);
        expect(g.event(0, 600, 200, 700, 1, true), g.PASS);
        expect(g.event(1, 600, 200, 710, 1, true), g.PASS);
        expect(g.event(0, 600, 20, 800, 1, true), g.HOLD);
        expect(g.event(2, 800, 80, 900, 1, true), g.FLUSH);
        expect(g.event(1, 800, 80, 910, 1, true), g.PASS);
        expect(g.event(0, 600, 20, 1000, 1, true), g.HOLD);
        expect(g.event(5, 600, 100, 1100, 2, true), g.FLUSH);
        expect(g.event(1, 600, 100, 1200, 1, true), g.PASS);
        expect(g.event(0, 600, 20, 1300, 1, true), g.HOLD);
        expect(g.event(3, 600, 100, 1350, 1, true), g.FLUSH);
        expect(g.event(0, 600, 20, 1400, 1, true), g.HOLD);
        g.timeout();
        expect(g.event(2, 600, 250, 2200, 1, true), g.PASS);
        expect(g.event(1, 600, 250, 2210, 1, true), g.PASS);
        expect(g.event(0, 600, 20, 2300, 1, true), g.HOLD);
        expect(g.event(2, 600, 250, 3100, 1, true), g.FLUSH);
        expect(g.event(0, 600, 20, 3200, 1, false), g.PASS);
        expect(g.event(0, 600, 20, 3300, 1, true), g.HOLD);
        expect(g.event(1, 600, 250, 3400, 1, true), g.OPEN);
        expect(g.event(0, 600, 400, 3500, 1, true), g.PASS);
        System.out.println("PASS: edge recognition, normal turns/taps, cancellation, multitouch, timeout and disabled input");
    }
}
