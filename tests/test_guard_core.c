#include "../sleep-bt/core.h"
#include <assert.h>
#include <stdio.h>

static int reads, change, calls, checks, scheduled;
static bool marker, radio, fail;
static enum source target;
static enum source power(void) { return ++reads >= change ? target : BATTERY; }
static bool state(void) { checks++; return radio; }
static bool pending(void) { return marker; }
static bool create(void) { marker = !fail; return marker; }
static void clear(void) { marker = false; }
static bool command(bool on) { calls++; radio = on && !fail; return true; }
static void pause_mock(unsigned s) { assert(s == 1); }
static void schedule(unsigned s) { scheduled = (int)s; }

int main(void)
{
    struct guard g = {power,state,pending,create,clear,command,pause_mock,schedule,1,2,5,0};
    radio = true;
    for (target = UNKNOWN; target <= AC; target++) {
        for (change = 1; change <= 3; change++) {
            reads = checks = 0;
            prepare(&g);
            assert(!marker && !calls && checks == (change > 1));
        }
    }
    wake(&g);
    assert(!scheduled);
    target = BATTERY;
    fail = true;
    prepare(&g);
    assert(!calls && !marker);
    fail = false;
    prepare(&g);
    assert(marker && calls == 1 && !radio);
    wake(&g);
    assert(scheduled == 2);
    restore(&g);
    assert(!marker && calls == 2 && radio);
    prepare(&g);
    wake(&g);
    fail = true;
    for (int i = 1; i <= 3; i++) {
        scheduled = 0;
        restore(&g);
        assert(marker && scheduled == (i < 3 ? 5 : 0));
    }
    restore(&g);
    assert(calls == 6 && g.attempts == 3);
    puts("core PASS");
}
