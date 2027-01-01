/* hook-rechain.m: Cromatica's method hooks come back after another part
 * puts the original method back (aimanager-hub-2's LOW: the `installed`
 * flag went stale and the hook was never installed again), and are never
 * doubled or undone when another part wraps them.
 *
 * Hooks checked: NSWindow -makeFirstResponder: and -sendEvent: (ST-06
 * focus-visible) and NSTextFieldCell -_drawAttributedString (the field
 * placeholder, 0.1.8).
 *   stock: after switching to the default theme each method is the
 *     original again;
 *   back: switching to Cromatica installs ours;
 *   rechain: another part sets the original back; after the theme is
 *     switched off and on, ours is installed again, and the placeholder
 *     reads at 4.5:1 again;
 *   wrapped: another part wraps ours (-makeFirstResponder:, and the
 *     placeholder); switching off and on leaves its wrapper in place
 *     (ours stays in its chain), a call goes through the wrapper once,
 *     and the placeholder is still ours under it.
 * (-sendEvent: is also swapped by CromaticaWindow.m's croSwap, which
 * restores its original unconditionally: a known, separate finding.)
 * Run with -GSTheme <Cromatica.theme>. Exit 0 on pass, 1 on fail, 2 if
 * the setup is wrong. */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import <objc/runtime.h>

static int bad;

static void
check(BOOL ok, NSString *what)
{
  printf("%s %s\n", ok ? "ok  " : "FAIL", [what UTF8String]);
  if (!ok)
    bad = 1;
}

static IMP
impOf(Class c, NSString *sel)
{
  Method m = class_getInstanceMethod(c, NSSelectorFromString(sel));

  return m ? method_getImplementation(m) : NULL;
}

static void
setImp(Class c, NSString *sel, IMP imp)
{
  method_setImplementation(class_getInstanceMethod(c, NSSelectorFromString(sel)), imp);
}

/* another part's wrappers, calling what they replaced */
static IMP foreignPrev, foreignPrevPH;
static int foreignCalls, foreignCallsPH;

static BOOL
foreignMFR(id self, SEL _cmd, NSResponder *r)
{
  foreignCalls++;
  return ((BOOL (*)(id, SEL, NSResponder *))foreignPrev)(self, _cmd, r);
}

static id
foreignPH(id self, SEL _cmd)
{
  foreignCallsPH++;
  return ((id (*)(id, SEL))foreignPrevPH)(self, _cmd);
}

static NSColor *
hintColour(void)
{
  NSTextField *tf = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 200, 24)];
  NSAttributedString *s;

  [[tf cell] setPlaceholderString: @"Hint"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
  s = [[tf cell] performSelector: NSSelectorFromString(@"_drawAttributedString")];
#pragma clang diagnostic pop
  return [[s attribute: NSForegroundColorAttributeName atIndex: 0 effectiveRange: NULL]
           colorUsingColorSpaceName: NSCalibratedRGBColorSpace];
}

static CGFloat
hintAlpha(void)
{
  return [hintColour() alphaComponent];
}

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      GSTheme *cro, *plain;
      Class W = [NSWindow class], C = [NSTextFieldCell class];
      NSArray *sels = @[@"makeFirstResponder:", @"sendEvent:"];
      IMP ours[3], orig[3];
      int i;
      NSWindow *w;
      CGFloat a;

      setvbuf(stdout, NULL, _IONBF, 0);
      [NSApplication sharedApplication];
      cro = [GSTheme theme];
      if (![cro isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      plain = [GSTheme loadThemeNamed: @"GNUstep"] ?: [[GSTheme alloc] initWithBundle: nil];
      for (i = 0; i < 2; i++)
        ours[i] = impOf(W, sels[i]);
      ours[2] = impOf(C, @"_drawAttributedString");

      [GSTheme setTheme: plain];
      for (i = 0; i < 2; i++)
        orig[i] = impOf(W, sels[i]);
      orig[2] = impOf(C, @"_drawAttributedString");
      check(orig[0] != ours[0] && orig[1] != ours[1] && orig[2] != ours[2],
            @"stock: the default theme has the original methods");

      [GSTheme setTheme: cro];
      check(impOf(W, sels[0]) == ours[0] && impOf(W, sels[1]) == ours[1]
            && impOf(C, @"_drawAttributedString") == ours[2],
            @"back: switching to Cromatica installs ours");

      /* another part puts the originals back */
      for (i = 0; i < 2; i++)
        setImp(W, sels[i], orig[i]);
      setImp(C, @"_drawAttributedString", orig[2]);
      [GSTheme setTheme: plain];
      [GSTheme setTheme: cro];
      check(impOf(W, sels[0]) == ours[0] && impOf(W, sels[1]) == ours[1]
            && impOf(C, @"_drawAttributedString") == ours[2],
            @"rechain: after the originals were put back, ours is installed again");
      check(hintAlpha() > 0.5, [NSString stringWithFormat: @"rechain: the placeholder is ours again (alpha %.2f)", hintAlpha()]);

      /* another part wraps ours */
      foreignPrev = method_setImplementation(class_getInstanceMethod(W, @selector(makeFirstResponder:)), (IMP)foreignMFR);
      foreignPrevPH = method_setImplementation(class_getInstanceMethod(C, NSSelectorFromString(@"_drawAttributedString")),
                                               (IMP)foreignPH);
      [GSTheme setTheme: plain];
      [GSTheme setTheme: cro];
      check(impOf(W, @"makeFirstResponder:") == (IMP)foreignMFR && foreignPrev == ours[0]
            && impOf(C, @"_drawAttributedString") == (IMP)foreignPH && foreignPrevPH == ours[2],
            @"wrapped: another part's wrappers stay in place around ours");
      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 100, 100)
                                      styleMask: NSTitledWindowMask
                                        backing: NSBackingStoreBuffered
                                          defer: YES];
      [w setReleasedWhenClosed: NO];
      foreignCalls = 0;
      [w makeFirstResponder: nil];
      check(foreignCalls == 1, [NSString stringWithFormat: @"wrapped: a call goes through the wrapper once (%d)", foreignCalls]);
      foreignCallsPH = 0;
      a = hintAlpha();
      check(foreignCallsPH == 1 && a > 0.5,
            [NSString stringWithFormat: @"wrapped: the placeholder goes through the wrapper once and is ours (alpha %.2f)", a]);
      [GSTheme setTheme: plain];
      check([hintColour() isEqual: [[NSColor disabledControlTextColor] colorUsingColorSpaceName: NSCalibratedRGBColorSpace]],
            @"wrapped: with the theme off ours passes the stock colour on");
      return bad;
    }
}
