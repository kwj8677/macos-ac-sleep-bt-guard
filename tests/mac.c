#define GUARD_TEST
#define main agent_main
#include "../sleep-bt/agent.c"
#undef main
#include <assert.h>
static enum source mock_power(void) { return AC; }
static bool forbidden(void) { abort(); }
int main(void)
{
    guard.power = mock_power;
    guard.is_on = forbidden;
    event(NULL, 0, kIOMessageCanSystemSleep, NULL);
    event(NULL, 0, kIOMessageSystemWillSleep, NULL);
    assert(approvals == 2);
    puts("mac mock PASS");
}
