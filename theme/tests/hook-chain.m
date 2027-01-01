#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
/* hook-chain.m: Cromatica's chain-safe hooks (CromaticaHook.h; the lead's
 * option B, 2027-01-01), on the pilot: CromaticaWindow's -sendEvent:,
 * pop-up tracking and toolbar drawing and opacity, and CromaticaPath's
 * nine (six replaced, three added to NSPathControl, which inherits them).
 *
 * Under every pilot method sits a counting "base" of ours (installed
 * under the GNUstep theme, before anything else), so each call's trip to
 * the original can be counted and its result checked.
 *   on: switching to Cromatica puts ours on top of every pilot method;
 *   off: switching to GNUstep puts back exactly what ours replaced (the
 *     base) for the replaced ones; an added one stays on NSPathControl;
 *   pass: under GNUstep a call through an added hook (becomeFirstResponder,
 *     still ours) reaches the superclass's method once and returns its result;
 *   before: a wrapper installed before activation is what comes back on
 *     off, and a call while Cromatica is on reaches the base once;
 *   after: a wrapper installed over ours stays on off (ours stays in its
 *     chain), and while off a call goes wrapper -> ours (passing through)
 *     -> base exactly once, with the base's result: void (-sendEvent:),
 *     BOOL (-isOpaque) and NSRect (-rectOfPathComponentCell:...);
 *   again: on, off, on, on, off with the wrapper in place: still one trip
 *     per call, no stacking, no recursion, and the wrapper's method is
 *     never overwritten;
 *   super: a wrapper put on the superclass's -becomeFirstResponder after
 *     activation is called by NSPathControl's added hook while off;
 *   reinstall: with the theme on, another part puts back exactly what ours
 *     replaced; off leaves it, and on puts ours on top again, one trip
 *     per call.
 * Stage 2, CromaticaToken (fields, search fields, buttons):
 *   own: every replaced method of every stage so far is the class's own
 *     (class_copyMethodList); every added one is ours and the class's own
 *     now, and differs from the superclass's;
 *   differs: each replaced method is another method under Cromatica than
 *     under GNUstep (so a skipped hook can't pass as ours);
 *   token-after: a wrapper over each Token hook stays on off, and once
 *     it's gone off puts back the original;
 *   token-pass: -[NSButtonCell cellSize] under a counting base: one trip
 *     on, one trip through a wrapper when off, NSSize kept; NSFormCell's
 *     added -titleRectForBounds: reaches a wrapper put on NSCell's after
 *     activation once when off, NSRect kept.
 * Classes a GNUstep build lacks (GSComboWindow, GSToolbarBackView) are
 * reported as skipped.
 * Run with -GSTheme <Cromatica.theme>. Exit 0 on pass, 1 on fail, 2 if the
 * setup is wrong. */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import <GNUstepGUI/GSToolbarView.h>
#import <objc/runtime.h>

static int bad;

static void
check(BOOL ok, NSString *what)
{
  printf("%s %s\n", ok ? "ok  " : "FAIL", [what UTF8String]);
  if (!ok)
    bad = 1;
}

static Method
meth(const char *c, const char *s)
{
  return class_getInstanceMethod(objc_getClass(c), sel_registerName(s));
}

static IMP imp(const char *c, const char *s) { Method m = meth(c, s); return m ? method_getImplementation(m) : NULL; }

static BOOL
owns(const char *c, const char *s)
{
  unsigned n = 0, i;
  Method *l = class_copyMethodList(objc_getClass(c), &n);
  SEL want = sel_registerName(s);
  BOOL found = NO;

  for (i = 0; i < n && !found; i++)
    found = sel_isEqual(method_getName(l[i]), want);
  free(l);
  return found;
}

/* every hook so far: class, selector, added (the class only inherits it) */
static const struct { const char *cls, *sel; BOOL added; } hooks[] = {
  { "NSWindow", "sendEvent:", NO },
  { "NSPopUpButtonCell", "trackMouse:inRect:ofView:untilMouseUp:", NO },
  { "GSToolbarView", "drawRect:", NO },
  { "GSToolbarView", "isOpaque", NO },
  { "NSPathCell", "drawInteriorWithFrame:inView:", NO },
  { "NSPathCell", "rectOfPathComponentCell:withFrame:inView:", NO },
  { "NSPathCell", "pathComponentCellAtPoint:withFrame:inView:", NO },
  { "NSPathControl", "mouseDown:", NO },
  { "NSPathControl", "mouseEntered:", NO },
  { "NSPathControl", "mouseExited:", NO },
  { "NSPathControl", "keyDown:", YES },
  { "NSPathControl", "becomeFirstResponder", YES },
  { "NSPathControl", "resignFirstResponder", YES },
  /* stage 2: CromaticaToken */
  { "NSTextFieldCell", "drawInteriorWithFrame:inView:", NO },
  { "NSSearchFieldCell", "searchButtonRectForBounds:", NO },
  { "NSSearchFieldCell", "cancelButtonRectForBounds:", NO },
  { "NSSearchFieldCell", "searchTextRectForBounds:", NO },
  { "NSSearchFieldCell", "drawWithFrame:inView:", NO },
  { "NSTextFieldCell", "titleRectForBounds:", YES },
  { "NSFormCell", "titleRectForBounds:", YES },
  { "NSButtonCell", "drawTitle:withFrame:inView:", NO },
  { "NSButtonCell", "cellSize", NO },
  { "NSButtonCell", "drawImage:withFrame:inView:", NO },
  { "GSComboWindow", "layoutWithComboBoxCell:", NO },
  { "NSTextFieldCell", "_drawBackgroundWithFrame:inView:", NO },
  { "NSTextField", "becomeFirstResponder", NO },
  { "NSTextField", "textDidEndEditing:", NO },
  { "GSToolbarBackView", "layout", NO },
};
#define NHOOKS (sizeof hooks / sizeof hooks[0])
#define TOKEN0 13   /* first stage-2 row */

static IMP origSize, wPrevSize, wPrevTitle;
static int nSize, wSize, wTitle;
static NSSize baseSize(id self, SEL _cmd) { nSize++; (void)origSize; return NSMakeSize(11, 22); }
static NSSize wrapSize(id self, SEL _cmd) { wSize++; return ((NSSize (*)(id, SEL))wPrevSize)(self, _cmd); }
static NSRect wrapTitle(id self, SEL _cmd, NSRect b) { wTitle++; return ((NSRect (*)(id, SEL, NSRect))wPrevTitle)(self, _cmd, b); }

/* the pilot */
static const char *pilot[][2] = {
  { "NSWindow", "sendEvent:" },
  { "NSPopUpButtonCell", "trackMouse:inRect:ofView:untilMouseUp:" },
  { "GSToolbarView", "drawRect:" },
  { "GSToolbarView", "isOpaque" },
  { "NSPathCell", "drawInteriorWithFrame:inView:" },
  { "NSPathCell", "rectOfPathComponentCell:withFrame:inView:" },
  { "NSPathCell", "pathComponentCellAtPoint:withFrame:inView:" },
  { "NSPathControl", "mouseDown:" },
  { "NSPathControl", "mouseEntered:" },
  { "NSPathControl", "mouseExited:" },
};
#define NPILOT (sizeof pilot / sizeof pilot[0])
static const char *added[] = { "keyDown:", "becomeFirstResponder", "resignFirstResponder" };
#define NADDED (sizeof added / sizeof added[0])

/* counting bases: call the original, count the trip */
static IMP origSend, origOpaque, origRect;
static int nSend, nOpaque, nRect;
static void baseSend(id self, SEL _cmd, NSEvent *e) { nSend++; ((void (*)(id, SEL, NSEvent *))origSend)(self, _cmd, e); }
static BOOL baseOpaque(id self, SEL _cmd) { nOpaque++; (void)origOpaque; return YES; }
static NSRect baseRect(id self, SEL _cmd, id c, NSRect f, NSView *v) { nRect++; return NSMakeRect(1, 2, 3, 4); }

/* another part's wrappers */
static IMP wPrevSend, wPrevOpaque, wPrevRect, wPrevBecome;
static int wSend, wOpaque, wRect, wBecome;
static void wrapSend(id self, SEL _cmd, NSEvent *e) { wSend++; ((void (*)(id, SEL, NSEvent *))wPrevSend)(self, _cmd, e); }
static BOOL wrapOpaque(id self, SEL _cmd) { wOpaque++; return ((BOOL (*)(id, SEL))wPrevOpaque)(self, _cmd); }
static NSRect wrapRect(id self, SEL _cmd, id c, NSRect f, NSView *v)
{
  wRect++;
  return ((NSRect (*)(id, SEL, id, NSRect, NSView *))wPrevRect)(self, _cmd, c, f, v);
}
static BOOL wrapBecome(id self, SEL _cmd) { wBecome++; return ((BOOL (*)(id, SEL))wPrevBecome)(self, _cmd); }
/* a do-nothing wrapper for the methods that are only checked by IMP */
static void wrapAny(id self, SEL _cmd) { }

static GSTheme *cro, *plain;

static void
use(GSTheme *t)
{
  [GSTheme setTheme: t];
  for (int i = 0; i < 3; i++)
    [[NSRunLoop currentRunLoop] runMode: NSDefaultRunLoopMode beforeDate: [NSDate dateWithTimeIntervalSinceNow: 0.01]];
}

static NSEvent *
appEvent(void)
{
  return [NSEvent otherEventWithType: NSApplicationDefined location: NSZeroPoint modifierFlags: 0
                           timestamp: 0 windowNumber: 0 context: nil subtype: 0 data1: 0 data2: 0];
}

int
main(void)
{
  @autoreleasepool
    {
      IMP base[NPILOT], ours[NPILOT], oursAdded[NADDED];
      NSWindow *w;
      GSToolbarView *tb;
      NSPathCell *pc;
      NSPathControl *ctl;
      NSRect r;
      BOOL b;
      size_t i;
      int fails0;

      setvbuf(stdout, NULL, _IONBF, 0);
      [NSApplication sharedApplication];
      cro = [GSTheme theme];
      if (![cro isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      plain = [GSTheme loadThemeNamed: @"GNUstep"] ?: [[GSTheme alloc] initWithBundle: nil];
      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(40, 40, 300, 200) styleMask: NSTitledWindowMask
                                        backing: NSBackingStoreBuffered defer: NO];
      [w setReleasedWhenClosed: NO];
      tb = [[GSToolbarView alloc] initWithFrame: NSMakeRect(0, 0, 200, 40)];
      pc = [[NSPathCell alloc] init];
      ctl = [[NSPathControl alloc] initWithFrame: NSMakeRect(0, 0, 200, 24)];
      [[w contentView] addSubview: ctl];

      /* ours, as installed at launch */
      for (i = 0; i < NPILOT; i++)
        ours[i] = imp(pilot[i][0], pilot[i][1]);
      for (i = 0; i < NADDED; i++)
        oursAdded[i] = imp("NSPathControl", added[i]);

      /* off: back to the originals; put the counting bases under everything */
      use(plain);
      origSend = method_setImplementation(meth("NSWindow", "sendEvent:"), (IMP)baseSend);
      origOpaque = method_setImplementation(meth("GSToolbarView", "isOpaque"), (IMP)baseOpaque);
      origRect = method_setImplementation(meth("NSPathCell", "rectOfPathComponentCell:withFrame:inView:"), (IMP)baseRect);
      for (i = 0; i < NPILOT; i++)
        base[i] = imp(pilot[i][0], pilot[i][1]);

      /* on */
      use(cro);
      fails0 = 0;
      for (i = 0; i < NPILOT; i++)
        if (imp(pilot[i][0], pilot[i][1]) != ours[i])
          {
            fails0++;
            printf("     not ours: %s %s\n", pilot[i][0], pilot[i][1]);
          }
      for (i = 0; i < NADDED; i++)
        if (imp("NSPathControl", added[i]) != oursAdded[i])
          fails0++;
      check(fails0 == 0, @"on: ours is on top of every pilot method (10 replaced, 3 added)");
      nSend = nOpaque = 0;
      [w sendEvent: appEvent()];
      b = [tb isOpaque];
      check(nSend == 1 && nOpaque == 1 && b, [NSString stringWithFormat:
              @"on: a call reaches the original once (sendEvent %d, isOpaque %d -> %d)", nSend, nOpaque, b]);

      /* off */
      use(plain);
      fails0 = 0;
      for (i = 0; i < NPILOT; i++)
        if (imp(pilot[i][0], pilot[i][1]) != base[i])
          {
            fails0++;
            printf("     not the original: %s %s\n", pilot[i][0], pilot[i][1]);
          }
      check(fails0 == 0, @"off: every replaced method is exactly what ours replaced again");
      check(imp("NSPathControl", "becomeFirstResponder") == oursAdded[1],
            @"off: an added method stays on NSPathControl (it can't be removed)");
      {
        Class sup = class_getSuperclass([NSPathControl class]);
        Method sm = class_getInstanceMethod(sup, @selector(becomeFirstResponder));
        wPrevBecome = method_setImplementation(sm, (IMP)wrapBecome);
        wBecome = 0;
        b = [ctl becomeFirstResponder];
        check(wBecome == 1 && b == ((BOOL (*)(id, SEL))wPrevBecome)(ctl, @selector(becomeFirstResponder)),
              [NSString stringWithFormat: @"pass, super: off, the added hook calls the superclass's method as it is now, once (%d)", wBecome]);
        method_setImplementation(sm, wPrevBecome);
      }

      /* before: wrappers installed while off, then on and off */
      wPrevSend = method_setImplementation(meth("NSWindow", "sendEvent:"), (IMP)wrapSend);
      wPrevOpaque = method_setImplementation(meth("GSToolbarView", "isOpaque"), (IMP)wrapOpaque);
      use(cro);
      wSend = wOpaque = nSend = nOpaque = 0;
      [w sendEvent: appEvent()];
      b = [tb isOpaque];
      check(imp("NSWindow", "sendEvent:") != (IMP)wrapSend && wSend == 1 && nSend == 1 && wOpaque == 1 && nOpaque == 1 && b,
            [NSString stringWithFormat: @"before: on goes over the wrapper, and a call passes it once (wrap %d/%d, base %d/%d)",
                      wSend, wOpaque, nSend, nOpaque]);
      use(plain);
      check(imp("NSWindow", "sendEvent:") == (IMP)wrapSend && imp("GSToolbarView", "isOpaque") == (IMP)wrapOpaque,
            @"before: off puts back the wrapper (what ours replaced), not the original under it");
      method_setImplementation(meth("NSWindow", "sendEvent:"), wPrevSend);
      method_setImplementation(meth("GSToolbarView", "isOpaque"), wPrevOpaque);

      /* after: wrappers installed over ours */
      use(cro);
      wPrevSend = method_setImplementation(meth("NSWindow", "sendEvent:"), (IMP)wrapSend);
      wPrevOpaque = method_setImplementation(meth("GSToolbarView", "isOpaque"), (IMP)wrapOpaque);
      wPrevRect = method_setImplementation(meth("NSPathCell", "rectOfPathComponentCell:withFrame:inView:"), (IMP)wrapRect);
      {
        IMP others[NPILOT];
        for (i = 0; i < NPILOT; i++)
          if (strcmp(pilot[i][1], "sendEvent:") && strcmp(pilot[i][1], "isOpaque")
              && strcmp(pilot[i][1], "rectOfPathComponentCell:withFrame:inView:"))
            others[i] = method_setImplementation(meth(pilot[i][0], pilot[i][1]), (IMP)wrapAny);
          else
            others[i] = NULL;
        use(plain);
        fails0 = 0;
        for (i = 0; i < NPILOT; i++)
          {
            IMP now = imp(pilot[i][0], pilot[i][1]);
            IMP want = others[i] ? (IMP)wrapAny
              : !strcmp(pilot[i][1], "sendEvent:") ? (IMP)wrapSend
              : !strcmp(pilot[i][1], "isOpaque") ? (IMP)wrapOpaque : (IMP)wrapRect;
            if (now != want)
              {
                fails0++;
                printf("     wrapper undone: %s %s\n", pilot[i][0], pilot[i][1]);
              }
          }
        check(fails0 == 0, @"after: off leaves every wrapper over ours in place");
        wSend = wOpaque = wRect = nSend = nOpaque = nRect = 0;
        [w sendEvent: appEvent()];
        b = [tb isOpaque];
        r = [pc rectOfPathComponentCell: nil withFrame: NSMakeRect(0, 0, 100, 20) inView: nil];
        check(wSend == 1 && nSend == 1 && wOpaque == 1 && nOpaque == 1 && b && wRect == 1 && nRect == 1
              && NSEqualRects(r, NSMakeRect(1, 2, 3, 4)),
              [NSString stringWithFormat: @"after: off, wrapper -> ours -> original once each, results kept "
                        @"(send %d/%d, opaque %d/%d -> %d, rect %d/%d -> %@)", wSend, nSend, wOpaque, nOpaque, b,
                        wRect, nRect, NSStringFromRect(r)]);

        /* again: switch on and off with the wrappers still there */
        use(cro);
        use(cro);
        wSend = nSend = wOpaque = nOpaque = 0;
        [w sendEvent: appEvent()];
        b = [tb isOpaque];
        check(imp("NSWindow", "sendEvent:") == (IMP)wrapSend && imp("GSToolbarView", "isOpaque") == (IMP)wrapOpaque
              && wSend == 1 && nSend == 1 && wOpaque == 1 && nOpaque == 1,
              [NSString stringWithFormat: @"again: on twice keeps the wrappers and stacks nothing (send %d/%d, opaque %d/%d)",
                        wSend, nSend, wOpaque, nOpaque]);
        use(plain);
        use(cro);
        use(plain);
        wSend = nSend = wRect = nRect = 0;
        [w sendEvent: appEvent()];
        r = [pc rectOfPathComponentCell: nil withFrame: NSMakeRect(0, 0, 100, 20) inView: nil];
        check(imp("NSWindow", "sendEvent:") == (IMP)wrapSend && wSend == 1 && nSend == 1 && wRect == 1 && nRect == 1
              && NSEqualRects(r, NSMakeRect(1, 2, 3, 4)),
              [NSString stringWithFormat: @"again: off, on, off: still one trip each (send %d/%d, rect %d/%d)",
                        wSend, nSend, wRect, nRect]);

        /* the wrappers come off (each puts back what it replaced: ours) */
        method_setImplementation(meth("NSWindow", "sendEvent:"), wPrevSend);
        method_setImplementation(meth("GSToolbarView", "isOpaque"), wPrevOpaque);
        method_setImplementation(meth("NSPathCell", "rectOfPathComponentCell:withFrame:inView:"), wPrevRect);
        for (i = 0; i < NPILOT; i++)
          if (others[i] != NULL)
            method_setImplementation(meth(pilot[i][0], pilot[i][1]), others[i]);
      }
      use(cro);
      use(plain);
      fails0 = 0;
      for (i = 0; i < NPILOT; i++)
        if (imp(pilot[i][0], pilot[i][1]) != base[i])
          fails0++;
      check(fails0 == 0, @"after: once the wrappers are gone, on and off leave the originals again");

      /* reinstall: on, another part puts back exactly what ours replaced,
         then off and on: ours is on top again, one trip per call */
      use(cro);
      method_setImplementation(meth("GSToolbarView", "isOpaque"), base[3]);
      method_setImplementation(meth("NSPathCell", "rectOfPathComponentCell:withFrame:inView:"), base[5]);
      use(plain);
      check(imp("GSToolbarView", "isOpaque") == base[3]
            && imp("NSPathCell", "rectOfPathComponentCell:withFrame:inView:") == base[5],
            @"reinstall: off leaves the put-back originals alone");
      use(cro);
      nOpaque = 0;
      b = [tb isOpaque];
      check(imp("GSToolbarView", "isOpaque") == ours[3]
            && imp("NSPathCell", "rectOfPathComponentCell:withFrame:inView:") == ours[5] && nOpaque == 1 && b,
            [NSString stringWithFormat: @"reinstall: on puts ours back on top, one trip per call (%d)", nOpaque]);
      use(plain);
      check(imp("GSToolbarView", "isOpaque") == base[3], @"reinstall: and off takes it off again");

      /* own, differs: every hook so far (theme is GNUstep here) */
      {
        IMP offImp[NHOOKS], t2base[NHOOKS], t2wrap[NHOOKS];
        int own = 0, diff = 0, skip = 0, n = 0;

        for (i = 0; i < NHOOKS; i++)
          offImp[i] = objc_getClass(hooks[i].cls) ? imp(hooks[i].cls, hooks[i].sel) : NULL;
        use(cro);
        for (i = 0; i < NHOOKS; i++)
          {
            Class c = objc_getClass(hooks[i].cls);
            IMP on, sup;

            if (c == Nil)
              {
                printf("     skipped, no class: %s\n", hooks[i].cls);
                skip++;
                continue;
              }
            n++;
            on = imp(hooks[i].cls, hooks[i].sel);
            sup = class_getMethodImplementation(class_getSuperclass(c), sel_registerName(hooks[i].sel));
            if (!owns(hooks[i].cls, hooks[i].sel) || (hooks[i].added && on == sup))
              {
                own++;
                printf("     not own%s: %s %s\n", hooks[i].added ? " (added)" : "", hooks[i].cls, hooks[i].sel);
              }
            if (!hooks[i].added && on == offImp[i])
              {
                diff++;
                printf("     same under both themes: %s %s\n", hooks[i].cls, hooks[i].sel);
              }
          }
        check(own == 0, [NSString stringWithFormat: @"own: each of %d hooked methods is the class's own (%d skipped)", n, skip]);
        check(diff == 0, @"differs: each replaced method is another under Cromatica than under GNUstep");

        /* token-after: wrappers over every Token hook survive off */
        for (i = TOKEN0; i < NHOOKS; i++)
          t2wrap[i] = objc_getClass(hooks[i].cls) ? method_setImplementation(meth(hooks[i].cls, hooks[i].sel), (IMP)wrapAny) : NULL;
        use(plain);
        fails0 = 0;
        for (i = TOKEN0; i < NHOOKS; i++)
          if (t2wrap[i] && imp(hooks[i].cls, hooks[i].sel) != (IMP)wrapAny)
            {
              fails0++;
              printf("     wrapper undone: %s %s\n", hooks[i].cls, hooks[i].sel);
            }
        check(fails0 == 0, @"token-after: off leaves a wrapper over each Token hook in place");
        for (i = TOKEN0; i < NHOOKS; i++)
          if (t2wrap[i])
            method_setImplementation(meth(hooks[i].cls, hooks[i].sel), t2wrap[i]);
        use(cro);
        use(plain);
        fails0 = 0;
        for (i = TOKEN0; i < NHOOKS; i++)
          if (t2wrap[i] && !hooks[i].added && imp(hooks[i].cls, hooks[i].sel) != offImp[i])
            fails0++;
        check(fails0 == 0, @"token-after: once the wrappers are gone, off puts back each original");
        (void)t2base;

        /* token-pass: cellSize (NSSize) and NSFormCell's added titleRectForBounds: (NSRect) */
        {
          NSButtonCell *bc = [[NSButtonCell alloc] initTextCell: @"x"];
          NSFormCell *fc = [[NSFormCell alloc] initTextCell: @"x"];
          Method sm = meth("NSCell", "titleRectForBounds:");
          NSSize sz;

          origSize = method_setImplementation(meth("NSButtonCell", "cellSize"), (IMP)baseSize);
          use(cro);
          nSize = 0;
          sz = [bc cellSize];
          check(nSize == 1, [NSString stringWithFormat: @"token-pass: on, cellSize reaches the original once (%d)", nSize]);
          wPrevSize = method_setImplementation(meth("NSButtonCell", "cellSize"), (IMP)wrapSize);
          wPrevTitle = method_setImplementation(sm, (IMP)wrapTitle);
          use(plain);
          nSize = wSize = wTitle = 0;
          sz = [bc cellSize];
          r = [fc titleRectForBounds: NSMakeRect(0, 0, 120, 22)];
          check(wSize == 1 && nSize == 1 && NSEqualSizes(sz, NSMakeSize(11, 22)) && wTitle == 1
                && NSEqualRects(r, ((NSRect (*)(id, SEL, NSRect))wPrevTitle)(fc, @selector(titleRectForBounds:), NSMakeRect(0, 0, 120, 22))),
                [NSString stringWithFormat: @"token-pass: off, wrapper -> ours -> original once, results kept "
                          @"(cellSize %d/%d -> %@, NSCell title wrapper %d)", wSize, nSize, NSStringFromSize(sz), wTitle]);
          method_setImplementation(sm, wPrevTitle);
          method_setImplementation(meth("NSButtonCell", "cellSize"), wPrevSize);
          method_setImplementation(meth("NSButtonCell", "cellSize"), origSize);
        }
      }
      return bad;
    }
}
