/* first-key.m: Tab onto and off the identity plane (WIN-02) when the
 * window's initial first responder is a placeholder in front of the first
 * control, as Trellis keeps it (TRKeyLoopSentinel), and that first control
 * is a field being edited.
 *
 * Key loop: placeholder -> A -> B -> placeholder; A and B are text fields.
 *   A to B:      with A being edited, Tab moves to B (the plane sits
 *                before A, not after it);
 *   B to plane:  Tab from B lands on the plane;
 *   plane to A:  Tab from the plane goes to A.
 * Before the fix the first step put focus on the plane and Tab never got
 * past A. Run with -GSTheme <Cromatica.theme>. Exit 0 on pass, 1 on fail,
 * 2 if the setup is wrong. The window can be miniaturised: one that can't
 * is a utility window, which has no plane. */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>

@interface Placeholder : NSView
@end
@implementation Placeholder
- (BOOL) acceptsFirstResponder { return NO; }
- (BOOL) canBecomeKeyView { return NO; }
@end

static void
deliver(NSEvent *e, NSEvent *f)
{
  NSEvent *got;

  [NSApp postEvent: e atStart: NO];
  [NSApp postEvent: f atStart: NO];
  while ((got = [NSApp nextEventMatchingMask: NSAnyEventMask
                                   untilDate: [NSDate dateWithTimeIntervalSinceNow: 0.3]
                                      inMode: NSDefaultRunLoopMode
                                     dequeue: YES]) != nil)
    [NSApp sendEvent: got];
}

static void
tab(NSWindow *w)
{
  NSEvent *d = [NSEvent keyEventWithType: NSKeyDown location: NSZeroPoint modifierFlags: 0
                               timestamp: [[NSProcessInfo processInfo] systemUptime]
                            windowNumber: [w windowNumber] context: nil
                              characters: @"\t" charactersIgnoringModifiers: @"\t"
                               isARepeat: NO keyCode: 23];
  NSEvent *u = [NSEvent keyEventWithType: NSKeyUp location: NSZeroPoint modifierFlags: 0
                               timestamp: [[NSProcessInfo processInfo] systemUptime]
                            windowNumber: [w windowNumber] context: nil
                              characters: @"\t" charactersIgnoringModifiers: @"\t"
                               isARepeat: NO keyCode: 23];
  deliver(d, u);
}

/* the field being edited, or the first responder */
static id
logical(NSWindow *w)
{
  id fr = [w firstResponder];

  if ([fr isKindOfClass: [NSText class]] && [fr isFieldEditor] && [fr delegate] != nil)
    return [fr delegate];
  return fr;
}

static BOOL
planeFocused(NSView *dv)
{
  return ((BOOL (*)(id, SEL))[dv methodForSelector: @selector(identityFocused)])(dv, @selector(identityFocused));
}

static const char *
name(NSWindow *w, NSView *a, NSView *b, NSView *dv)
{
  id l = logical(w);

  if (planeFocused(dv)) return "the plane";
  if (l == a) return "A";
  if (l == b) return "B";
  return [NSStringFromClass([l class]) UTF8String];
}

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      NSWindow *w;
      NSMenu *m;
      NSView *dv;
      Placeholder *p;
      NSTextField *a, *b;
      int bad = 0;

      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        { fprintf(stderr, "setup: Cromatica is not the active theme\n"); return 2; }
      m = [[NSMenu alloc] initWithTitle: @"Test"];
      [m addItemWithTitle: @"Quit" action: @selector(terminate:) keyEquivalent: @"q"];
      [NSApp setMainMenu: m];
      [NSApp finishLaunching];

      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(100, 100, 320, 140)
                                      styleMask: NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
                                        backing: NSBackingStoreBuffered
                                          defer: NO];
      p = [[Placeholder alloc] initWithFrame: NSMakeRect(0, 0, 1, 1)];
      a = [[NSTextField alloc] initWithFrame: NSMakeRect(20, 80, 200, 24)];
      b = [[NSTextField alloc] initWithFrame: NSMakeRect(20, 40, 200, 24)];
      [[w contentView] addSubview: p];
      [[w contentView] addSubview: a];
      [[w contentView] addSubview: b];
      [p setNextKeyView: a];
      [a setNextKeyView: b];
      [b setNextKeyView: p];
      [w setInitialFirstResponder: (NSView *)p];
      [w makeKeyAndOrderFront: nil];
      [w becomeKeyWindow];
      [w display];

      dv = [[w contentView] superview];
      if (![dv respondsToSelector: @selector(identityFocused)]
          || ![dv respondsToSelector: @selector(identityFocusable)]
          || !((BOOL (*)(id, SEL))[dv methodForSelector: @selector(identityFocusable)])(dv, @selector(identityFocusable)))
        {
          fprintf(stderr, "setup: no focusable identity plane (frame view %s)\n",
                  [NSStringFromClass([dv class]) UTF8String]);
          return 2;
        }

      [w makeFirstResponder: a];
      if (logical(w) != a || ![[w firstResponder] isKindOfClass: [NSText class]])
        { fprintf(stderr, "setup: A isn't being edited\n"); return 2; }

      tab(w);
      if (logical(w) == b && !planeFocused(dv))
        printf("ok   A to B: Tab moves on from the field being edited\n");
      else
        { printf("FAIL A to B: Tab from A went to %s\n", name(w, a, b, dv)); bad = 1; }

      [w makeFirstResponder: b];
      tab(w);
      if (planeFocused(dv))
        printf("ok   B to plane: Tab from the last control lands on the plane\n");
      else
        { printf("FAIL B to plane: Tab from B went to %s\n", name(w, a, b, dv)); bad = 1; }

      tab(w);
      if (logical(w) == a && !planeFocused(dv))
        printf("ok   plane to A: Tab from the plane goes to the first control\n");
      else
        { printf("FAIL plane to A: Tab from the plane went to %s\n", name(w, a, b, dv)); bad = 1; }
      return bad;
    }
}
