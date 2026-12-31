/* focus-visible.m: Cromatica draws a control's focus ring only when focus
 * came by keyboard (ST-06, :focus-visible).
 *
 * Two identical radio groups (NSMatrix) in a key window: a matrix takes
 * focus on a click and rings its focused cell (buttons don't take focus
 * on a click, and steppers never take it). Real events go through the queue,
 * as in the app's run loop, so [NSApp currentEvent] is the event behind
 * each focus change:
 *   click:  a mouse press on the first group's first radio focuses the group; it must draw the
 *           same pixels as the unfocused one (no ring);
 *   Tab:    a Tab press moves focus to the second group; it must now
 *           differ from the first (ring);
 *   arrow:  a click on the first group, then a Down arrow in it: the ring
 *           shows (a click hides it only until the keyboard is used);
 *   key up: a click on the first group, then focus moved to the second
 *           in code while the last event is a key release: the ring shows;
 *   chain:  theme on, another wrapper of -[NSWindow makeFirstResponder:]
 *           installed over Cromatica's (Trellis does this), theme off,
 *           then focus changes: no crash, and both wrappers still run
 *           once the theme is back on;
 *   again:  after that, a click hides the ring and a key press brings it
 *           back (both of Cromatica's -sendEvent: wrappers are in again).
 * Run with -GSTheme <Cromatica.theme>. Exit 0 on pass, 1 on fail, 2 if
 * the setup is wrong (theme not active, focus didn't move). */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import <objc/runtime.h>

static NSBitmapImageRep *
shot(NSView *v)
{
  NSBitmapImageRep *b;

  [[v window] display];
  [v lockFocus];
  b = [[NSBitmapImageRep alloc] initWithFocusedViewRect: [v bounds]];
  [v unlockFocus];
  return b;
}

static BOOL
same(NSBitmapImageRep *a, NSBitmapImageRep *b)
{
  NSInteger x, y;
  if ([a pixelsWide] != [b pixelsWide] || [a pixelsHigh] != [b pixelsHigh])
    return NO;
  for (y = 0; y < [a pixelsHigh]; y++)
    for (x = 0; x < [a pixelsWide]; x++)
      {
        NSUInteger p[5] = {0}, q[5] = {0};
        NSInteger i;
        [a getPixel: p atX: x y: y];
        [b getPixel: q atX: x y: y];
        for (i = 0; i < [a samplesPerPixel]; i++)
          if (p[i] != q[i])
            return NO;
      }
  return YES;
}

/* post the events, then take events from the queue and send them, as
   -run does, until it stays empty. All are posted first: a matrix tracks
   the mouse in its own loop from the press until the release. */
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

static NSMatrix *
group(NSRect r)
{
  NSButtonCell *proto = [[NSButtonCell alloc] init];
  NSMatrix *m;

  [proto setButtonType: NSRadioButton];
  [proto setTitle: @"Option"];
  m = [[NSMatrix alloc] initWithFrame: r mode: NSRadioModeMatrix prototype: proto
                         numberOfRows: 2 numberOfColumns: 1];
  [m setCellSize: NSMakeSize(NSWidth(r), NSHeight(r) / 2)];
  [m selectCellAtRow: 0 column: 0];
  return m;
}

static int otherCalls = 0;
static IMP otherStock = NULL;

static BOOL
otherMakeFirstResponder(id self, SEL _cmd, NSResponder *r)
{
  otherCalls++;
  return ((BOOL (*)(id, SEL, NSResponder *))otherStock)(self, _cmd, r);
}

static NSEvent *
mouse(NSEventType t, NSWindow *w, NSPoint p)
{
  return [NSEvent mouseEventWithType: t location: p modifierFlags: 0
                           timestamp: [[NSProcessInfo processInfo] systemUptime]
                        windowNumber: [w windowNumber] context: nil
                         eventNumber: 0 clickCount: 1 pressure: 1];
}

static NSEvent *
key(NSEventType t, NSWindow *w, NSString *c, unsigned short code)
{
  return [NSEvent keyEventWithType: t location: NSZeroPoint modifierFlags: 0
                         timestamp: [[NSProcessInfo processInfo] systemUptime]
                      windowNumber: [w windowNumber] context: nil
                        characters: c charactersIgnoringModifiers: c
                         isARepeat: NO keyCode: code];
}

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      NSWindow *w;
      NSMatrix *a, *b;
      NSPoint p;
      int bad = 0;

      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(100, 100, 300, 140)
                                      styleMask: NSTitledWindowMask
                                        backing: NSBackingStoreBuffered
                                          defer: NO];
      a = group(NSMakeRect(20, 70, 110, 50));
      b = group(NSMakeRect(150, 70, 110, 50));
      [[w contentView] addSubview: a];
      [[w contentView] addSubview: b];
      [a setNextKeyView: b];
      [b setNextKeyView: a];
      [w makeKeyAndOrderFront: nil];
      [w becomeKeyWindow];
      [w makeFirstResponder: w];
      [w display];

      /* press and release on the first group's first (already chosen) radio */
      p = [a convertPoint: NSMakePoint(NSMinX([a cellFrameAtRow: 0 column: 0]) + 8, NSMidY([a cellFrameAtRow: 0 column: 0])) toView: nil];
      deliver(mouse(NSLeftMouseDown, w, p), mouse(NSLeftMouseUp, w, p));
      if ([w firstResponder] != a)
        {
          fprintf(stderr, "setup: the click didn't focus the group (first responder %s)\n",
                  [NSStringFromClass([[w firstResponder] class]) UTF8String]);
          return 2;
        }
      if (!same(shot(a), shot(b)))
        { printf("FAIL click: the clicked group shows a ring\n"); bad = 1; }
      else
        printf("ok   click: no ring\n");

      deliver(key(NSKeyDown, w, @"\t", 23), key(NSKeyUp, w, @"\t", 23));
      if ([w firstResponder] != b)
        {
          fprintf(stderr, "setup: Tab didn't move focus (first responder %s)\n",
                  [NSStringFromClass([[w firstResponder] class]) UTF8String]);
          return 2;
        }
      if (same(shot(a), shot(b)))
        { printf("FAIL Tab: the focused group shows no ring\n"); bad = 1; }
      else
        printf("ok   Tab: ring\n");

      /* arrow: click the first group, then press Down in it */
      deliver(mouse(NSLeftMouseDown, w, p), mouse(NSLeftMouseUp, w, p));
      if ([w firstResponder] != a)
        { fprintf(stderr, "setup: the second click didn't focus the group\n"); return 2; }
      {
        unichar dn = NSDownArrowFunctionKey;
        NSString *ds = [NSString stringWithCharacters: &dn length: 1];
        deliver(key(NSKeyDown, w, ds, 116), key(NSKeyUp, w, ds, 116));
      }
      [b selectCellAtRow: [a selectedRow] column: 0];
      if (same(shot(a), shot(b)))
        { printf("FAIL arrow: no ring after a click and then an arrow key\n"); bad = 1; }
      else
        printf("ok   arrow: ring\n");
      [a selectCellAtRow: 0 column: 0];
      [b selectCellAtRow: 0 column: 0];

      /* key up: click, a lone key release, then focus moved in code */
      deliver(mouse(NSLeftMouseDown, w, p), mouse(NSLeftMouseUp, w, p));
      if ([w firstResponder] != a)
        { fprintf(stderr, "setup: the third click didn't focus the group\n"); return 2; }
      {
        NSEvent *up = key(NSKeyUp, w, @"x", 53), *got;
        [NSApp postEvent: up atStart: NO];
        got = [NSApp nextEventMatchingMask: NSAnyEventMask
                                 untilDate: [NSDate dateWithTimeIntervalSinceNow: 0.3]
                                    inMode: NSDefaultRunLoopMode dequeue: YES];
        if (got == nil || [got type] != NSKeyUp)
          { fprintf(stderr, "setup: the key release didn't arrive\n"); return 2; }
        [NSApp sendEvent: got];
      }
      [w makeFirstResponder: b];
      if (same(shot(a), shot(b)))
        { printf("FAIL key up: no ring when focus moves after a key release\n"); bad = 1; }
      else
        printf("ok   key up: ring\n");

      /* chain: another wrapper over Cromatica's, then theme off and on */
      {
        GSTheme *cro = [[GSTheme theme] retain];  /* setTheme: nil releases it */
        Method m = class_getInstanceMethod([NSWindow class], @selector(makeFirstResponder:));
        int before;

        otherStock = method_setImplementation(m, (IMP)otherMakeFirstResponder);
        [GSTheme setTheme: nil];
        if ([[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
          { fprintf(stderr, "setup: Cromatica stayed active\n"); return 2; }
        before = otherCalls;
        [w makeFirstResponder: a];
        [w makeFirstResponder: b];
        if ([w firstResponder] != b || otherCalls != before + 2)
          { printf("FAIL chain: focus with the theme off (responder ok %d, calls %d)\n",
                   [w firstResponder] == b, otherCalls - before); bad = 1; }
        else
          printf("ok   chain: theme off, focus changes, the other wrapper runs\n");
        [GSTheme setTheme: cro];
        before = otherCalls;
        deliver(key(NSKeyDown, w, @"\t", 23), key(NSKeyUp, w, @"\t", 23));
        if ([w firstResponder] != a || otherCalls != before + 1 || same(shot(a), shot(b)))
          { printf("FAIL chain: theme back on (responder ok %d, calls %d)\n",
                   [w firstResponder] == a, otherCalls - before); bad = 1; }
        else
          printf("ok   chain: theme back on, Tab rings, both wrappers run\n");

        /* after the theme went off and on: a click hides, a key press
           brings the ring back (the -sendEvent: wrapper is in again) */
        [a selectCellAtRow: 0 column: 0];
        [b selectCellAtRow: 0 column: 0];
        [w makeFirstResponder: w];
        deliver(mouse(NSLeftMouseDown, w, p), mouse(NSLeftMouseUp, w, p));
        if ([w firstResponder] != a)
          { fprintf(stderr, "setup: the click after the theme came back didn't focus the group\n"); return 2; }
        if (!same(shot(a), shot(b)))
          { printf("FAIL again: a click rings after the theme went off and on\n"); bad = 1; }
        else
          {
            unichar dn = NSDownArrowFunctionKey;
            NSString *ds = [NSString stringWithCharacters: &dn length: 1];
            deliver(key(NSKeyDown, w, ds, 116), key(NSKeyUp, w, ds, 116));
            [b selectCellAtRow: [a selectedRow] column: 0];
            if (same(shot(a), shot(b)))
              { printf("FAIL again: no ring on a key press after the theme went off and on\n"); bad = 1; }
            else
              printf("ok   again: after the theme went off and on, a click hides and a key brings the ring\n");
          }
      }
      return bad;
    }
}
