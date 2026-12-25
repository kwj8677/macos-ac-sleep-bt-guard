#include "core.h"
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOMessage.h>
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <IOKit/ps/IOPowerSources.h>
#include <IOKit/ps/IOPSKeys.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static io_connect_t connection;
static CFRunLoopTimerRef timer;
static const char *off, *on, *query;
static const char marker[] = "pending";

static enum source power(void)
{
    CFTypeRef info = IOPSCopyPowerSourcesInfo();
    if (!info) return UNKNOWN;
    CFStringRef type = IOPSGetProvidingPowerSourceType(info);
    enum source result = UNKNOWN;
    if (type && CFEqual(type, CFSTR(kIOPSBatteryPowerValue))) result = BATTERY;
    else if (type && CFEqual(type, CFSTR(kIOPSACPowerValue))) result = AC;
    CFRelease(info);
    return result;
}

static bool is_on(void)
{
    FILE *pipe = popen(query, "r");
    if (!pipe) return false;
    char line[512], value[32], extra;
    bool found = false;
    while (fgets(line, sizeof line, pipe)) {
        if (sscanf(line, " State: %31s %c", value, &extra) == 1 &&
            !strcmp(value, "On")) found = true;
        if (!strcmp(line, "On\n") || !strcmp(line, "On")) found = true;
    }
    return pclose(pipe) == 0 && found;
}

static bool pending(void)
{
    struct stat st;
    return lstat(marker, &st) == 0 && S_ISREG(st.st_mode);
}

static bool create(void)
{
    int fd = open(marker, O_CREAT | O_WRONLY | O_NOFOLLOW | O_EXCL, 0600);
    if (fd < 0) {
        perror(marker);
        return false;
    }
    close(fd);
    return true;
}

static void clear(void)
{
    if (unlink(marker)) perror(marker);
}

static bool command(bool enabled)
{
    fprintf(stderr, "request %s\n", enabled ? "on" : "off");
    return system(enabled ? on : off) == 0;
}

static void wait_seconds(unsigned seconds) { sleep(seconds); }
static void schedule(unsigned seconds);
static struct guard guard = {
    power, is_on, pending, create, clear, command, wait_seconds, schedule,
    1, 2, 5, 0
};

static void tick(CFRunLoopTimerRef ref, void *context)
{
    (void)context;
    timer = NULL;
    CFRelease(ref);
    restore(&guard);
    fprintf(stderr, "restore attempt %u pending=%d\n", guard.attempts, pending());
}

static void cancel_timer(void)
{
    if (timer) {
        CFRunLoopTimerInvalidate(timer);
        CFRelease(timer);
        timer = NULL;
    }
}

static void schedule(unsigned seconds)
{
    cancel_timer();
    timer = CFRunLoopTimerCreate(NULL, CFAbsoluteTimeGetCurrent() + seconds,
                                 0, 0, 0, tick, NULL);
    if (!timer) exit(1);
    CFRunLoopAddTimer(CFRunLoopGetCurrent(), timer, kCFRunLoopDefaultMode);
}

#ifdef GUARD_TEST
static int approvals;
#endif
static void event(void *context, io_service_t service, natural_t message, void *arg)
{
    (void)context;
    (void)service;
    switch (message) {
    case kIOMessageSystemWillSleep:
        cancel_timer();
        fprintf(stderr, "%s\n", prepare(&guard));
        break;
    case kIOMessageCanSystemSleep:
        break;
    case kIOMessageSystemHasPoweredOn:
    case kIOMessageSystemWillNotSleep:
        wake(&guard);
        return;
    default:
        return;
    }
#ifdef GUARD_TEST
    (void)arg;
    approvals++;
#else
    IOAllowPowerChange(connection, (intptr_t)arg);
#endif
}

static unsigned delay(const char *key, unsigned fallback)
{
    const char *value = getenv(key);
    if (!value) return fallback;
    if (!*value || strspn(value, "0123456789") != strlen(value) ||
        strlen(value) > 2 || atoi(value) > 60) {
        fprintf(stderr, "invalid seconds for %s (0..60)\n", key);
        exit(2);
    }
    return (unsigned)atoi(value);
}

int main(int argc, char **argv)
{
    (void)argv;
    off = getenv("BT_OFF");
    on = getenv("BT_ON");
    query = getenv("BT_STATE");
    if (!query) query = "/usr/sbin/system_profiler -timeout 3 SPBluetoothDataType";
    const char *dir = getenv("BT_DIR");
    if (argc != 1 || !off || !*off || !on || !*on || !dir || *dir != '/') {
        fputs("usage: BT_OFF='off command' BT_ON='on command' BT_DIR=/absolute/path sleep-bt-guard\n", stderr);
        return 2;
    }
    guard.quiet = delay("BT_QUIET", 1);
    guard.delay = delay("BT_DELAY", 2);
    guard.retry = delay("BT_RETRY", 5);
    umask(077);
    if (chdir(dir)) {
        perror("BT_DIR");
        return 1;
    }
    IONotificationPortRef port = NULL;
    io_object_t notifier;
    connection = IORegisterForSystemPower(NULL, &port, event, &notifier);
    if (!connection) {
        fputs("power registration failed\n", stderr);
        return 1;
    }
    CFRunLoopAddSource(CFRunLoopGetCurrent(), IONotificationPortGetRunLoopSource(port),
                       kCFRunLoopDefaultMode);
    fprintf(stderr, "registered pending=%d\n", pending());
    CFRunLoopRun();
    return 1;
}
