/* CromaticaHook.h: chain-safe method hooks (the lead, 2027-01-01, option B;
 * aimanager-hub-2's finding that croSwap/croUnswap put their saved method
 * back unconditionally).
 *
 * A hook replaces one method of a class with Cromatica's function. Another
 * part of the app (Trellis, an app, another library) may wrap the same
 * method before the theme activates or after it, so:
 *   - on: ours goes on top of whatever the method is now, and calls that;
 *     if ours is already in the chain nothing changes (no stacking); if
 *     another part has since put back the very method ours replaced, ours
 *     has left the chain and is installed again;
 *   - off: the replaced method goes back only while ours is still the one
 *     installed; if another part wrapped ours, its wrapper stays and ours
 *     stays in its chain;
 *   - while the theme is off (CromaticaHooksLive NO) every hook of ours
 *     that is still called passes the call, once, to what it replaced and
 *     returns its result: CRO_PASS / CRO_PASS_VOID at the top of each hook.
 * A class that only inherits the selector gets ours as its own method
 * (CroHook.addIfInherited), so the superclass and its other subclasses
 * are untouched; the replaced method is then the superclass's, looked up
 * at each call, so a wrapper put on the superclass later is honoured. An
 * added method can't be taken away again: off, it only passes through.
 * Without addIfInherited, a method the class only inherits is refused
 * (logged, hook skipped): replacing it would change it for every class
 * under the superclass.
 * Not covered: a wrapper installed BEFORE activation, taken off while the
 * theme is on, puts back the method under it, which drops ours out of the
 * chain. The method is then neither ours nor what ours replaced, which
 * can't be told from ours being wrapped, so ours counts as installed and
 * stays out until the app restarts (the old code came back at the next
 * theme switch). It is logged once, at the next switch off. */
#ifndef CROMATICA_HOOK_H
#define CROMATICA_HOOK_H

#import <Foundation/Foundation.h>
#import <objc/runtime.h>

typedef struct
{
  const char *cls;        /* class name (a missing class: the hook is skipped) */
  const char *sel;        /* selector name */
  IMP mine;
  IMP *stock;             /* what ours replaced; never cleared once set */
  BOOL addIfInherited;    /* give cls its own method if it only inherits sel */
  BOOL installed;         /* ours is in the method's chain */
  BOOL added;             /* ours was added to cls */
  BOOL refused;           /* cls only inherits sel and addIfInherited is NO: skipped */
  BOOL unsure;            /* logged once: not on top at off */
} CroHook;

/* YES from the start of -[CromaticaTheme activate] to the start of
 * -deactivate: off, still-chained hooks pass through */
extern BOOL CromaticaHooksLive;

void CroHookSet(CroHook *h, BOOL on);
/* What ours replaced, for calling it: the superclass's method, looked up
 * now, for an added hook */
IMP CroHookStock(CroHook *h);

#define CRO_PASS(h, T, ...) \
  do { if (!CromaticaHooksLive) return ((T)CroHookStock(&(h)))(self, _cmd, ##__VA_ARGS__); } while (0)
#define CRO_PASS_VOID(h, T, ...) \
  do { if (!CromaticaHooksLive) { ((T)CroHookStock(&(h)))(self, _cmd, ##__VA_ARGS__); return; } } while (0)

#endif
