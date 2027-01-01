/* textarea-ring.m: a text area (a bezelled NSScrollView around an
 * NSTextView) shows Cromatica's field focus ring (CMP-13/CMP-16) while
 * its text view has the keyboard, and the ring comes and goes with the
 * focus without anything else asking for a redraw.
 *
 * Two identical empty text areas and a field in a key window. Only the
 * scroll views' edges are compared (3 px all round), since the focused
 * text view also draws its insertion point:
 *   drawn:  the second area's text view made first responder and the
 *           window drawn in full: its edge differs from the first's;
 *   away:   focus moved to the field: after -displayIfNeeded the second
 *           area's edge is the same as the first's again;
 *   Tab:    a Tab press in the field moves focus into the second area:
 *           after -displayIfNeeded its edge differs (ring);
 *   click:  a click in the first area focuses it: after -displayIfNeeded
 *           its edge differs from the second's, and the second's is back
 *           to the unfocused edge (text takes focus by mouse, and typing
 *           needs the ring: ST-06 keeps it for fields and text).
 * Run with -GSTheme <Cromatica.theme>. Exit 0 on pass, 1 on fail, 2 if
 * the setup is wrong (theme not active, focus didn't move). */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>

static NSBitmapImageRep *
look(NSView *v, BOOL full)
{
  NSBitmapImageRep *b;

  if (full)
    [[v window] display];
  else
    [[v window] displayIfNeeded];
  [v lockFocus];
  b = [[NSBitmapImageRep alloc] initWithFocusedViewRect: [v bounds]];
  [v unlockFocus];
  return b;
}

/* the same pixels within `edge` of the sides */
static BOOL
sameEdge(NSBitmapImageRep *a, NSBitmapImageRep *b, NSInteger edge)
{
  NSInteger x, y, wd = [a pixelsWide], ht = [a pixelsHigh];

  if (wd != [b pixelsWide] || ht != [b pixelsHigh])
    return NO;
  for (y = 0; y < ht; y++)
    for (x = 0; x < wd; x++)
      {
        NSUInteger p[5] = {0}, q[5] = {0};
        NSInteger i;

        if (x >= edge && x < wd - edge && y >= edge && y < ht - edge)
          continue;
        [a getPixel: p atX: x y: y];
        [b getPixel: q atX: x y: y];
        for (i = 0; i < [a samplesPerPixel]; i++)
          if (p[i] != q[i])
            return NO;
      }
  return YES;
}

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

static NSScrollView *
area(NSRect r, NSTextView **tv)
{
  NSScrollView *s = [[NSScrollView alloc] initWithFrame: r];
  NSSize c = [s contentSize];

  [s setBorderType: NSBezelBorder];
  [s setHasVerticalScroller: NO];
  [s setHasHorizontalScroller: NO];
  c = [NSScrollView contentSizeForFrameSize: r.size hasHorizontalScroller: NO
                      hasVerticalScroller: NO borderType: NSBezelBorder];
  *tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, c.width, c.height)];
  [s setDocumentView: *tv];
  return s;
}

#define CHECK(ok, good, fail) \
  do { if (ok) printf("ok   %s\n", good); else { printf("FAIL %s\n", fail); bad = 1; } } while (0)

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      NSWindow *w;
      NSTextField *f;
      NSTextView *t1, *t2;
      NSScrollView *s1, *s2;
      NSBitmapImageRep *plain;
      NSPoint p;
      int bad = 0;

      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(100, 100, 340, 200)
                                      styleMask: NSTitledWindowMask
                                        backing: NSBackingStoreBuffered
                                          defer: NO];
      f = [[NSTextField alloc] initWithFrame: NSMakeRect(20, 160, 300, 24)];
      s1 = area(NSMakeRect(20, 20, 140, 120), &t1);
      s2 = area(NSMakeRect(180, 20, 140, 120), &t2);
      [[w contentView] addSubview: f];
      [[w contentView] addSubview: s1];
      [[w contentView] addSubview: s2];
      [w setAutorecalculatesKeyViewLoop: NO];
      [w makeKeyAndOrderFront: nil];
      [w becomeKeyWindow];
      [f setNextKeyView: t2];     /* after the window has made its own loop */
      [w makeFirstResponder: w];
      plain = look(s1, YES);
      if (!sameEdge(plain, look(s2, NO), 3))
        {
          fprintf(stderr, "setup: the two unfocused areas differ at the edge\n");
          return 2;
        }

      [w makeFirstResponder: t2];
      CHECK(!sameEdge(plain, look(s2, YES), 3),
            "drawn: the focused area's edge shows a ring",
            "drawn: the focused area's edge is the unfocused one (no ring)");

      [w makeFirstResponder: f];
      CHECK(sameEdge(plain, look(s2, NO), 3),
            "away: the ring goes when focus leaves",
            "away: the ring stays after focus left (no redraw)");

      if ([w firstResponder] != [f currentEditor])
        {
          fprintf(stderr, "setup: the field isn't being edited\n");
          return 2;
        }
      deliver(key(NSKeyDown, w, @"\t", 23), key(NSKeyUp, w, @"\t", 23));
      if ([w firstResponder] != t2)
        {
          fprintf(stderr, "setup: Tab didn't move focus to the text view (first responder %s)\n",
                  [NSStringFromClass([[w firstResponder] class]) UTF8String]);
          return 2;
        }
      CHECK(!sameEdge(plain, look(s2, NO), 3),
            "Tab: the ring shows without a full redraw",
            "Tab: no ring after -displayIfNeeded (nothing asked for a redraw)");

      p = [s1 convertPoint: NSMakePoint(NSMidX([s1 bounds]), NSMidY([s1 bounds])) toView: nil];
      deliver(mouse(NSLeftMouseDown, w, p), mouse(NSLeftMouseUp, w, p));
      if ([w firstResponder] != t1)
        {
          fprintf(stderr, "setup: the click didn't focus the first area (first responder %s)\n",
                  [NSStringFromClass([[w firstResponder] class]) UTF8String]);
          return 2;
        }
      {
        NSBitmapImageRep *a = look(s1, NO), *b = look(s2, NO);
        CHECK(!sameEdge(a, b, 3) && sameEdge(plain, b, 3),
              "click: the clicked area rings, the other doesn't",
              "click: the clicked area shows no ring, or the other kept its ring");
      }
      return bad;
    }
}
