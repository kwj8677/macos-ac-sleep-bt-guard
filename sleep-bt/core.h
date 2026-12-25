#ifndef GUARD_CORE_H
#define GUARD_CORE_H
#include <stdbool.h>
enum source { UNKNOWN, AC, BATTERY };
struct guard {
    enum source (*power)(void);
    bool (*is_on)(void);
    bool (*pending)(void);
    bool (*create)(void);
    void (*clear)(void);
    bool (*command)(bool on);
    void (*wait)(unsigned seconds);
    void (*schedule)(unsigned seconds);
    unsigned quiet, delay, retry, attempts;
};
const char *prepare(struct guard *g);
void wake(struct guard *g);
void restore(struct guard *g);
#endif
