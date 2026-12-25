#include "core.h"

const char *prepare(struct guard *g)
{
    g->attempts = 0;
    if (g->power() != BATTERY) return "skip entry";
    bool on = g->is_on();
    if (g->power() != BATTERY) return "skip transition after read";
    if (!on) return "skip inactive or unknown";
    bool existing = g->pending();
    if (!existing && !g->create()) return "skip marker error";
    if (g->power() != BATTERY) {
        if (!existing) g->clear();
        return "skip transition before off";
    }
    bool ok = g->command(false);
    g->wait(g->quiet);
    return ok ? "off requested" : "off failed";
}

void wake(struct guard *g)
{
    if (!g->pending()) return;
    g->attempts = 0;
    g->schedule(g->delay);
}

void restore(struct guard *g)
{
    if (!g->pending() || g->attempts >= 3) return;
    g->attempts++;
    g->command(true);
    g->wait(1);
    if (g->is_on()) g->clear();
    else if (g->attempts < 3) g->schedule(g->retry);
}
