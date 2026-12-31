/* segment-ring.m: Cromatica draws a Trellis segmented control's focus ring
 * only while the control's window is key (ST-06, CMP-06).
 *
 * Two identical TRSegmentedControls in one window; the first is the first
 * responder, so Trellis marks its selected segment as focused. The window's
 * key state is set directly (no window manager needed). Pass when:
 *   key:      the focused control draws differently from the other (ring);
 *   not key:  the two draw the same pixels (no ring).
 * Then the real path, redrawing only what is marked: after
 * resignKeyWindow the ring is gone, after becomeKeyWindow it is back
 * (Cromatica's INA-01 observer marks the window for redraw). A control
 * step turns key off without a notification and checks the ring stays,
 * so the test can see a missing redraw.
 * Run with -GSTheme <Cromatica.theme>. Exit 0 on pass, 1 on fail, 2 if
 * the setup is wrong (theme not active, no focused segment). */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import "TRLoader.h"

@interface KeyWindow : NSWindow
{
@public
  BOOL key;
}
@end
@implementation KeyWindow
- (BOOL) isKeyWindow { return key; }
- (BOOL) isMainWindow { return key; }
- (BOOL) canBecomeKeyWindow { return YES; }
@end

static TRSegmentedControl *
control(NSRect r)
{
  TRSegmentedControl *s = [[TRSegmentedControl alloc] initWithFrame: r];
  [s setSegmentCount: 2];
  [s setLabel: @"Details" forSegment: 0];
  [s setLabel: @"Versions" forSegment: 1];
  [s setWidth: 110 forSegment: 0];
  [s setWidth: 110 forSegment: 1];
  [s setSelectedSegment: 0];
  return s;
}

static BOOL forceDisplay = YES;

static NSBitmapImageRep *
shot(NSView *v)
{
  NSBitmapImageRep *b;

  /* from the window's own backing, after a full redraw unless the test
     is checking what displayIfNeeded alone redraws: a cached display
     draws outside the window, where it isn't key */
  if (forceDisplay)
    [[v window] display];
  [v lockFocus];
  b = [[NSBitmapImageRep alloc] initWithFocusedViewRect: [v bounds]];
  [v unlockFocus];
  if (getenv("SEGRING_PNG"))   /* SEGRING_PNG=dir: keep each picture */
    {
      static int k;
      [[b representationUsingType: NSPNGFileType properties: @{}]
        writeToFile: [NSString stringWithFormat: @"%s/shot%d.png", getenv("SEGRING_PNG"), k++] atomically: NO];
    }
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

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      KeyWindow *w;
      TRSegmentedControl *focused, *other;
      int bad = 0;

      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      w = [[KeyWindow alloc] initWithContentRect: NSMakeRect(100, 100, 300, 140)
                                       styleMask: NSTitledWindowMask
                                         backing: NSBackingStoreBuffered
                                           defer: NO];
      focused = control(NSMakeRect(20, 80, 240, 34));
      other = control(NSMakeRect(20, 20, 240, 34));
      [[w contentView] addSubview: focused];
      [[w contentView] addSubview: other];
      [w orderFront: nil];
      w->key = YES;
      [w makeFirstResponder: focused];
      if ([focused trellisFocusedSegment] != 0 || [other trellisFocusedSegment] != -1)
        {
          fprintf(stderr, "setup: focused segment %ld/%ld, want 0/-1\n",
                  (long)[focused trellisFocusedSegment], (long)[other trellisFocusedSegment]);
          return 2;
        }

      w->key = YES;
      if (same(shot(focused), shot(other)))
        { printf("FAIL key window: the focused control shows no ring\n"); bad = 1; }
      else
        printf("ok   key window: the focused control shows its ring\n");

      w->key = NO;
      if (!same(shot(focused), shot(other)))
        { printf("FAIL inactive window: the focused control still shows a ring\n"); bad = 1; }
      else
        printf("ok   inactive window: no ring\n");

      w->key = YES; [w becomeKeyWindow]; [w display];
      forceDisplay = NO;
      w->key = NO; [w displayIfNeeded];
      if (same(shot(focused), shot(other)))
        {
          fprintf(stderr, "setup: redrawn without a key notification; the transition checks can't see a missing redraw\n");
          return 2;
        }
      w->key = YES; [w display];
      w->key = NO; [w resignKeyWindow]; [w displayIfNeeded];
      if (!same(shot(focused), shot(other)))
        { printf("FAIL resign key: the ring stays until something else redraws\n"); bad = 1; }
      else
        printf("ok   resign key: the ring goes\n");
      w->key = YES; [w becomeKeyWindow]; [w displayIfNeeded];
      if (same(shot(focused), shot(other)))
        { printf("FAIL become key: no ring until something else redraws\n"); bad = 1; }
      else
        printf("ok   become key: the ring comes back\n");
      return bad;
    }
}
