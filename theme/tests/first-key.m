/* first-key.m: Tab and Shift+Tab onto and off the identity plane (WIN-02)
 * when the window's initial first responder is a placeholder in front of
 * the first control, as Trellis keeps it (TRKeyLoopSentinel), and that
 * first control is a field being edited.
 *
 * Key loop: placeholder -> A -> B -> C -> placeholder. A is a text field;
 * B and C are text fields too, or buttons in the Trellis build. Each step
 * starts with the named control focused, a field being edited:
 *   A to B:        Tab from A moves to B (the plane sits before A, not
 *                  after it);
 *   C to plane:    Tab from the last field lands on the plane;
 *   plane to A:    Tab from the plane goes to the first field;
 *   A back:        Shift+Tab from A lands on the plane;
 *   plane back:    Shift+Tab from the plane goes to the last field, C.
 * Before the fix the first step put focus on the plane and Tab never got
 * past A.
 *
 * Built plain, it makes its own placeholder. Built with
 * -DFIRST_KEY_TRELLIS and linked against Trellis, it loads a Trellis page
 * whose first control is the header's search field (A) and the rest are
 * buttons, then another in its place (as an app changes screens), so the
 * placeholder is Trellis's own (Trellis 0.14.5 and later).
 * Run with -GSTheme <Cromatica.theme>. Exit 0 on pass, 1 on fail, 2 if
 * the setup is wrong. The window can be miniaturised: one that can't is a
 * utility window, which has no plane. */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#ifdef FIRST_KEY_TRELLIS
#import "TRBoxView.h"
#import "TRLoader.h"
#endif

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
tab(NSWindow *w, BOOL back)
{
  NSUInteger mods = back ? NSShiftKeyMask : 0;
  NSEvent *d = [NSEvent keyEventWithType: NSKeyDown location: NSZeroPoint modifierFlags: mods
                               timestamp: [[NSProcessInfo processInfo] systemUptime]
                            windowNumber: [w windowNumber] context: nil
                              characters: @"\t" charactersIgnoringModifiers: @"\t"
                               isARepeat: NO keyCode: 23];
  NSEvent *u = [NSEvent keyEventWithType: NSKeyUp location: NSZeroPoint modifierFlags: mods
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

static NSView *dv, *fa, *fb, *fc;

static BOOL
planeFocused(void)
{
  return ((BOOL (*)(id, SEL))[dv methodForSelector: @selector(identityFocused)])(dv, @selector(identityFocused));
}

static const char *
where(NSWindow *w)
{
  id l = logical(w);

  if (planeFocused()) return "the plane";
  if (l == fa) return "A";
  if (l == fb) return "B";
  if (l == fc) return "C";
  return [NSStringFromClass([l class]) UTF8String];
}

/* "plane" or one of the fields */
static int
step(NSWindow *w, const char *name, BOOL back, NSView *want)
{
  tab(w, back);
  if (want == nil ? planeFocused() : (logical(w) == want && !planeFocused()))
    {
      printf("ok   %s\n", name);
      return 0;
    }
  printf("FAIL %s: went to %s\n", name, where(w));
  return 1;
}

/* f has the keys, and a text field is being edited */
static BOOL
editing(NSWindow *w, NSView *f)
{
  [w makeFirstResponder: f];
  return logical(w) == f
    && (![f isKindOfClass: [NSTextField class]] || [[w firstResponder] isKindOfClass: [NSText class]]);
}

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      NSWindow *w;
      NSMenu *m;
      int bad = 0;

      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        { fprintf(stderr, "setup: Cromatica is not the active theme\n"); return 2; }
      m = [[NSMenu alloc] initWithTitle: @"Test"];
      [m addItemWithTitle: @"Quit" action: @selector(terminate:) keyEquivalent: @"q"];
      [NSApp setMainMenu: m];
      [NSApp finishLaunching];

      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(100, 100, 320, 180)
                                      styleMask: NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
                                        backing: NSBackingStoreBuffered
                                          defer: NO];
#ifdef FIRST_KEY_TRELLIS
      {
        NSError *err = nil;
        /* as on Vault's screens: the first key view is the header's
           search, which Trellis doesn't count for focus at launch, and
           the page has no other text, so the window's initial first
           responder is Trellis's placeholder */
        NSString *page = @"<column><window-header title=\"T\">"
          @"<field id=\"a\" kind=\"search\" placeholder=\"Search\"/></window-header>"
          @"<button id=\"b\">Add</button><button id=\"c\">Remove</button></column>\n";
        TRBoxView *box = nil;
        int i;

        /* a page, then another in its place, as an app moves between
           screens: the page that goes leaves Trellis's placeholder as the
           initial first responder, and the new one takes it over */
        for (i = 0; i < 2; i++)
          {
            TRMarkupDocument *doc = [TRMarkupDocument documentWithString: page name: @"first-key.trellis" error: &err];

            box = doc ? [TRLoader loadDocument: doc owner: nil error: &err] : nil;
            if (box == nil)
              { fprintf(stderr, "setup: load failed: %s\n", [[err localizedDescription] UTF8String]); return 2; }
            [w setContentView: box];
          }
        fa = [TRLoader viewWithIdentifier: @"a" inView: box];
        fb = [TRLoader viewWithIdentifier: @"b" inView: box];
        fc = [TRLoader viewWithIdentifier: @"c" inView: box];
      }
#else
      {
        Placeholder *p = [[Placeholder alloc] initWithFrame: NSMakeRect(0, 0, 1, 1)];

        fa = [[NSTextField alloc] initWithFrame: NSMakeRect(20, 120, 200, 24)];
        fb = [[NSTextField alloc] initWithFrame: NSMakeRect(20, 80, 200, 24)];
        fc = [[NSTextField alloc] initWithFrame: NSMakeRect(20, 40, 200, 24)];
        [[w contentView] addSubview: p];
        [[w contentView] addSubview: fa];
        [[w contentView] addSubview: fb];
        [[w contentView] addSubview: fc];
        [p setNextKeyView: fa];
        [fa setNextKeyView: fb];
        [fb setNextKeyView: fc];
        [fc setNextKeyView: p];
        [w setInitialFirstResponder: (NSView *)p];
      }
#endif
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
      if (fa == nil || fb == nil || fc == nil)
        { fprintf(stderr, "setup: fields missing\n"); return 2; }
      {
        NSView *first = [w initialFirstResponder];

        printf("     initial first responder %s, in front of A: %s\n",
               [NSStringFromClass([first class]) UTF8String],
               [first nextKeyView] == fa ? "yes" : "no");
        if (first == nil || first == fa || [first canBecomeKeyView])
          { fprintf(stderr, "setup: no placeholder in front of the first field\n"); return 2; }
      }

      if (!editing(w, fa)) { fprintf(stderr, "setup: A isn't being edited\n"); return 2; }
      bad |= step(w, "A to B: Tab moves on from the field being edited", NO, fb);
      if (!editing(w, fc)) { fprintf(stderr, "setup: C doesn't have the keys\n"); return 2; }
      bad |= step(w, "C to plane: Tab from the last control lands on the plane", NO, nil);
      bad |= step(w, "plane to A: Tab from the plane goes to the first field", NO, fa);
      if (!editing(w, fa)) { fprintf(stderr, "setup: A isn't being edited again\n"); return 2; }
      bad |= step(w, "A back: Shift+Tab from the first field lands on the plane", YES, nil);
      bad |= step(w, "plane back: Shift+Tab from the plane goes to the last control", YES, fc);
      return bad;
    }
}
