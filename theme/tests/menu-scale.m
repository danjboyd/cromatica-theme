/* Do the application menu and a pop-up's sleeve open where they belong, at the
 * scale that -GSScaleFactor gives? Frames on the screen are in pixels. And does
 * a context menu light the row under the pointer when the release came first?
 * Run by menu-scale.sh. */
#import <AppKit/AppKit.h>
#include <X11/Xlib.h>

static int bad;
static NSRect panel;      /* the one that opened */

static void
check(BOOL ok, NSString *what)
{
  printf("%s %s\n", ok ? "ok  " : "FAIL", [what UTF8String]);
  if (!ok)
    bad++;
}

static BOOL
near(CGFloat a, CGFloat b)
{
  return fabs(a - b) <= 1.0;
}

/* A posted event doesn't wake the loop that waits for one. The mouse does, so
 * it goes to and fro until the menu has closed. */
static void
nudge(void)
{
  static Display *d;
  static int side;

  if (d == NULL && (d = XOpenDisplay(NULL)) == NULL)
    return;
  side = !side;
  XWarpPointer(d, None, DefaultRootWindow(d), 0, 0, 0, 0, NSMidX(panel) + 9 * side,
               DisplayHeight(d, DefaultScreen(d)) - NSMidY(panel));
  XFlush(d);
}

@interface Look : NSObject
{
@public
  NSWindow *main;
  int turns;
  BOOL seen;
}
- (void) look: (NSTimer *)t;
@end

@implementation Look
/* Both menus run loops of their own, so this notes the frame from inside and
 * closes them with Escape. */
- (void) look: (NSTimer *)t
{
  if (++turns < 6)        /* it's open and has stopped moving */
    return;
  if (seen)
    {
      nudge();
      return;
    }
  for (NSWindow *w in [NSApp windows])
    if (w != main && [w isVisible] && [w level] == NSPopUpMenuWindowLevel)
      {
        panel = [w frame];
        seen = YES;
        [NSApp postEvent: [NSEvent keyEventWithType: NSKeyDown location: NSZeroPoint modifierFlags: 0 timestamp: 0
                                       windowNumber: [w windowNumber] context: nil characters: @"\033"
                        charactersIgnoringModifiers: @"\033" isARepeat: NO keyCode: 9] atStart: NO];
        nudge();
        return;
      }
  if (turns > 60)
    {
      printf("FAIL nothing opened\n");
      exit(1);
    }
}
@end

static void
opened(NSWindow *w, void (^open)(void))
{
  Look *l = [Look new];
  NSTimer *t = [NSTimer timerWithTimeInterval: 0.1 target: l selector: @selector(look:) userInfo: nil repeats: YES];

  l->main = w;
  panel = NSZeroRect;
  for (NSString *m in @[NSDefaultRunLoopMode, NSEventTrackingRunLoopMode])
    [[NSRunLoop currentRunLoop] addTimer: t forMode: m];
  open();
  [t invalidate];
}

/* A context menu, opened by a press that is released before it opens (a web
 * view's menu takes a while), released once it's open, or dragged to a row.
 * The press is at time 0, so the X server's moves are all newer. */
typedef enum { ReleasedBefore, ReleasedAfter, Dragged } Opening;

@interface Context : NSObject
{
@public
  NSMenu *menu;
  Opening how;
  int turns;
  NSInteger lit;
  NSString *chosen;
}
- (void) step: (NSTimer *)t;
- (void) choose: (id)sender;
@end

@implementation Context
- (void) choose: (id)sender
{
  chosen = [[sender title] copy];
}

- (void) post: (NSEventType)type
{
  NSMenuView *mv = [menu menuRepresentation];
  NSRect r = [mv convertRect: [mv rectOfItemAtIndex: 1] toView: nil];

  [NSApp postEvent: [NSEvent mouseEventWithType: type location: NSMakePoint(NSMidX(r), NSMidY(r)) modifierFlags: 0
                                      timestamp: 1 windowNumber: [[mv window] windowNumber] context: nil
                                    eventNumber: 0 clickCount: 1 pressure: 1] atStart: NO];
}

- (void) step: (NSTimer *)t
{
  NSMenuView *mv = [menu menuRepresentation];
  NSWindow *w = [mv window];

  turns++;
  if (turns == 1 || w == nil)
    return;
  panel = [mv convertRect: [mv rectOfItemAtIndex: 1] toView: nil];
  panel.origin = [w convertBaseToScreen: panel.origin];
  if (turns == 3 && how == ReleasedAfter)
    [self post: NSRightMouseUp];
  if (turns == 6 && how == Dragged)
    [self post: NSRightMouseDragged];
  if (turns == 12)
    {
      lit = [mv highlightedItemIndex];
      if (how == Dragged)
        [self post: NSRightMouseUp];
      else
        {
          [self post: NSLeftMouseDown];
          [self post: NSLeftMouseUp];
        }
    }
  if (turns > 5)
    nudge();
  if (turns > 60)
    {
      printf("FAIL the context menu doesn't close\n");
      exit(1);
    }
}
@end

static void
contextMenu(NSWindow *w, Opening how, NSString *name)
{
  Context *c = [Context new];
  NSTimer *t = [NSTimer timerWithTimeInterval: 0.1 target: c selector: @selector(step:) userInfo: nil repeats: YES];
  NSEvent *press = [NSEvent mouseEventWithType: NSRightMouseDown location: NSMakePoint(60, 200) modifierFlags: 0
                                     timestamp: 0 windowNumber: [w windowNumber] context: nil
                                   eventNumber: 0 clickCount: 1 pressure: 1];

  c->how = how;
  c->lit = -1;
  c->menu = [[NSMenu alloc] initWithTitle: @""];
  [c->menu setAutoenablesItems: NO];
  for (NSString *s in @[@"Open link", @"Copy link", @"Select all"])
    [[c->menu addItemWithTitle: s action: @selector(choose:) keyEquivalent: @""] setTarget: c];
  [[NSRunLoop currentRunLoop] addTimer: t forMode: NSEventTrackingRunLoopMode];
  [NSMenu popUpContextMenu: c->menu withEvent: press forView: [w contentView]];
  [t invalidate];
  check(c->lit == 1, [NSString stringWithFormat: @"a context menu %@: the row under the pointer lights (%d)", name, (int)c->lit]);
  check([c->chosen isEqualToString: @"Copy link"], [NSString stringWithFormat: @"a context menu %@: that row is chosen (%@)", name, c->chosen]);
}

static void
settle(void)
{
  NSEvent *e;

  while ((e = [NSApp nextEventMatchingMask: NSAnyEventMask untilDate: [NSDate dateWithTimeIntervalSinceNow: 0.4]
                                    inMode: NSDefaultRunLoopMode dequeue: YES]) != nil)
    [NSApp sendEvent: e];
}

/* The control on the screen, without the 2 points of shadow under it. */
static NSRect
onScreen(NSWindow *w, NSView *v)
{
  NSRect r = [v bounds];

  r.size.height -= 2.0;
  if (![v isFlipped])
    r.origin.y += 2.0;
  r = [v convertRect: r toView: nil];
  r.origin = [w convertBaseToScreen: r.origin];
  return r;
}

static void
sleeve(NSWindow *w, NSPopUpButton *b, NSString *where, BOOL up)
{
  NSRect at = onScreen(w, b), vis = [[w screen] visibleFrame];
  NSEvent *press = [NSEvent mouseEventWithType: NSLeftMouseDown location: [b convertPoint: NSMakePoint(9, 9) toView: nil]
                                 modifierFlags: 0 timestamp: 0 windowNumber: [w windowNumber] context: nil
                                   eventNumber: 0 clickCount: 1 pressure: 1];

  opened(w, ^{ [[b cell] trackMouse: press inRect: [b bounds] ofView: b untilMouseUp: YES]; });
  printf("     the button %s, the sleeve %s\n", [NSStringFromRect(at) UTF8String], [NSStringFromRect(panel) UTF8String]);
  check(near(NSMinX(panel), NSMinX(at)), [where stringByAppendingString: @": the sleeve starts at the button's left edge"]);
  if (up)
    check(near(NSMinY(panel), NSMinY(at)), [where stringByAppendingString: @": it goes up from the button's lower edge"]);
  else
    check(near(NSMaxY(panel), NSMaxY(at)), [where stringByAppendingString: @": it goes down from the button's upper edge"]);
  check(NSHeight(panel) > 3 * NSHeight(at), [where stringByAppendingString: @": it has room for its rows"]);
  check(NSMaxX(panel) <= NSMaxX(vis) + 1 && NSMinY(panel) >= NSMinY(vis) - 1 && NSMaxY(panel) <= NSMaxY(vis) + 1,
        [where stringByAppendingString: @": it's on the screen"]);
}

int
main(void)
{
  @autoreleasepool
    {
      NSWindow *w;
      NSPopUpButton *b;
      NSView *deco;
      NSRect vis, f;
      NSMenu *m, *sub;
      CGFloat k;

      setvbuf(stdout, NULL, _IOLBF, 0);
      [NSApplication sharedApplication];
      m = [[NSMenu alloc] initWithTitle: @"Test"];
      sub = [[NSMenu alloc] initWithTitle: @"File"];
      [sub addItemWithTitle: @"New" action: @selector(terminate:) keyEquivalent: @"n"];
      [sub addItemWithTitle: @"Open" action: @selector(terminate:) keyEquivalent: @"o"];
      [[m addItemWithTitle: @"File" action: NULL keyEquivalent: @""] setSubmenu: sub];
      [m addItemWithTitle: @"Quit" action: @selector(terminate:) keyEquivalent: @"q"];
      [NSApp setMainMenu: m];
      [NSApp finishLaunching];

      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(200, 400, 420, 260)
        styleMask: NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask
          | NSResizableWindowMask
          backing: NSBackingStoreBuffered defer: NO];
      [w setTitle: @"Test"];
      b = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(180, 120, 130, 28) pullsDown: NO];
      for (NSString *t in @[@"One", @"Two", @"Three", @"Four", @"A fifth one with a much longer name"])
        [b addItemWithTitle: t];
      [[w contentView] addSubview: b];
      [w makeKeyAndOrderFront: nil];
      settle();
      k = [w userSpaceScaleFactor];
      vis = [[w screen] visibleFrame];
      printf("     scale %g, screen %s\n", k, [NSStringFromRect(vis) UTF8String]);
      sleeve(w, b, @"in the middle", NO);
      settle();
      contextMenu(w, ReleasedBefore, @"released before it opens");
      settle();
      contextMenu(w, ReleasedAfter, @"released after it opens");
      settle();
      contextMenu(w, Dragged, @"with a drag");
      settle();

      /* As far right as it goes with the button still on the screen, where the
       * longest title doesn't fit. */
      f = [w frame];
      [w setFrameOrigin: NSMakePoint(NSMaxX(vis) - 320 * k, NSMinY(f))];
      settle();
      sleeve(w, b, @"at the right edge", NO);
      [w setFrameOrigin: NSMakePoint(NSMinX(vis) + 40, NSMinY(vis) - 80 * k)];
      settle();
      sleeve(w, b, @"at the lower edge", YES);

      [w setFrameOrigin: NSMakePoint(NSMinX(vis) + 100, NSMaxY(vis) - NSHeight(f) - 20)];
      settle();
      f = [w frame];
      for (deco = [w contentView]; deco != nil && ![deco respondsToSelector: @selector(openAppMenu)]; deco = [deco superview])
        ;
      check(deco != nil, @"the theme draws the window's header");
      opened(w, ^{ [deco performSelector: @selector(openAppMenu)]; });
      printf("     the window %s, the menu %s\n", [NSStringFromRect(f) UTF8String], [NSStringFromRect(panel) UTF8String]);
      check(near(NSMinX(panel), NSMinX(f)), @"the application menu starts at the window's left edge");
      check(near(NSMaxY(panel), NSMaxY(f) - 60 * k), @"it hangs from the header's lower edge");
    }
  return bad != 0;
}
