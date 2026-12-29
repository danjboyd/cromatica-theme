/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaMotion.m - see CromaticaMotion.h. */
#import "CromaticaMotion.h"
#import "CromaticaPerf.h"

@interface CromaticaFade : NSObject
{
@public
  NSWindow *window;
  NSTimeInterval start, duration;
  NSTimer *timer;
  double from, to;          /* alpha */
  NSPoint origin;           /* final frame origin */
  NSSize settle;            /* starting offset from origin, eased to zero */
  BOOL ghost;               /* close fade: order out and release at the end */
}
@end

static NSMapTable *runningFades = nil;   /* window -> CromaticaFade */
static NSHashTable *snapshotWindows = nil;   /* close-fade ghosts still on screen */

/* A menu's own window, or one of the close-fade ghosts. */
static BOOL
croIsMenuOrSnapshot(NSWindow *w)
{
  NSView *cv = [w contentView];
  NSEnumerator *en;
  NSView *sv;

  if ([snapshotWindows containsObject: w] || [cv isKindOfClass: [NSMenuView class]])
    return YES;
  en = [[cv subviews] objectEnumerator];
  while ((sv = [en nextObject]) != nil)
    if ([sv isKindOfClass: [NSMenuView class]])
      return YES;
  return NO;
}

/* MOT-05d: a ghost that leaves the screen uncovers the windows under it;
 * mark that part of each visible app window for display (screen -> window
 * base -> frame view, rounded out, clipped to bounds). Without a
 * compositor the uncovered area was not always repainted, and the
 * ghost's last picture stayed on the window beneath. All of the app's
 * windows are checked, panels included ([NSApp orderedWindows] leaves
 * NSPanels out). Marks only: no display, flush or sync. */
static void
croRedrawUnder(NSRect screen)
{
  NSEnumerator *en = [[NSApp windows] objectEnumerator];   /* panels too: orderedWindows omits them */
  NSWindow *w;

  if (NSIsEmptyRect(screen))
    return;
  while ((w = [en nextObject]) != nil)
    {
      NSRect clip, r;
      NSView *fv;

      if (![w isVisible] || croIsMenuOrSnapshot(w))
        continue;
      clip = NSIntersectionRect(screen, [w frame]);
      if (NSIsEmptyRect(clip))
        continue;
      fv = [[w contentView] superview];
      if (fv == nil)
        fv = [w contentView];
      r = [fv convertRect: [w convertRectFromScreen: clip] fromView: nil];
      r = NSIntersectionRect(NSIntegralRect(r), [fv bounds]);
      if (!NSIsEmptyRect(r))
        [fv setNeedsDisplayInRect: r];
    }
}

@implementation CromaticaFade
- (void) tick: (NSTimer *)t
{
  NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
  double p = duration > 0 ? (now - start) / duration : 1.0;

  if (p >= 1.0)
    {
      [self finish];
      return;
    }
  /* ease-out cubic */
  p = 1.0 - (1.0 - p) * (1.0 - p) * (1.0 - p);
  [window setAlphaValue: from + (to - from) * p];
  if (settle.width != 0 || settle.height != 0)
    /* whole points only: libs-back maps a fractional y one pixel off,
       and that offset outlived the final move (MOT-05d ghost was 1 px
       below the list) */
    [window setFrameOrigin: NSMakePoint(origin.x + round(settle.width * (1 - p)),
                                        origin.y + round(settle.height * (1 - p)))];
}

- (void) finish
{
  [window setAlphaValue: to];
  if (settle.width != 0 || settle.height != 0)
    [window setFrameOrigin: origin];
  if (ghost)
    {
      NSRect gone = [window frame];   /* before it leaves the screen */

      [window orderOut: nil];
      [snapshotWindows removeObject: window];
      croRedrawUnder(gone);
      AUTORELEASE(window);   /* created by +fadeOutSnapshotOfWindow: */
    }
  [self stop];
}

- (void) stop
{
  [timer invalidate];
  timer = nil;
  if (window != nil)
    NSMapRemove(runningFades, window);   /* releases self */
}
@end

@implementation CromaticaMotion

/* GNOME's enable-animations, read once off the main thread (a process
 * launch must never sit in front of the first menu): -1 until known. */
static volatile int gnomeReduce = -1;

+ (void) prefetchSystemSetting
{
  if (gnomeReduce < 0)
    [NSThread detachNewThreadSelector: @selector(readSystemSetting:) toTarget: self withObject: nil];
}

+ (void) readSystemSetting: (id)unused
{
  CREATE_AUTORELEASE_POOL(pool);
  {
    {
      /* GNOME's own switch. gsettings may be missing; then motion stays on. */
      NSString *out = nil;
      NS_DURING
        {
          NSTask *task = [NSTask new];
          NSPipe *pipe = [NSPipe pipe];
          [task setLaunchPath: @"/usr/bin/gsettings"];
          [task setArguments: [NSArray arrayWithObjects: @"get",
                               @"org.gnome.desktop.interface", @"enable-animations", nil]];
          [task setStandardOutput: pipe];
          [task setStandardError: [NSFileHandle fileHandleWithNullDevice]];
          if ([[NSFileManager defaultManager] isExecutableFileAtPath: [task launchPath]])
            {
              [task launch];
              [task waitUntilExit];
              out = AUTORELEASE([[NSString alloc] initWithData:
                                   [[pipe fileHandleForReading] readDataToEndOfFile]
                                                      encoding: NSUTF8StringEncoding]);
            }
          RELEASE(task);
        }
      NS_HANDLER
        out = nil;
      NS_ENDHANDLER
      gnomeReduce = [out hasPrefix: @"false"] ? 1 : 0;
    }
  }
  [pool drain];
}

+ (BOOL) reduceMotion
{
  /* set either way (Theme Settings), it wins over GNOME's setting */
  if ([[NSUserDefaults standardUserDefaults] objectForKey: @"CromaticaReduceMotion"] != nil)
    return [[NSUserDefaults standardUserDefaults] boolForKey: @"CromaticaReduceMotion"];
  return gnomeReduce == 1;   /* unknown yet: motion on */
}

/* Theme Settings stores a number as the string typed ("200"); doubleValue
   reads both that and an NSNumber. A value out of range or not a number
   falls back to the default (gnustep-themes theme-authors.md section 3). */
static double
croNumberSetting(NSString *key, double dflt, double lo, double hi)
{
  id v = [[NSUserDefaults standardUserDefaults] objectForKey: key];
  double d;

  if (![v respondsToSelector: @selector(doubleValue)])
    return dflt;
  if ([v isKindOfClass: [NSString class]]
      && [[v stringByTrimmingCharactersInSet: [NSCharacterSet whitespaceCharacterSet]] length] == 0)
    return dflt;
  d = [v doubleValue];
  return (d >= lo && d <= hi) ? d : dflt;
}

+ (NSTimeInterval) menuOpenDuration
{
  return croNumberSetting(@"CromaticaMenuOpenDuration", 200, 0, 1000) / 1000.0;
}

+ (CGFloat) menuOpenDrop
{
  return croNumberSetting(@"CromaticaMenuOpenDrop", 6, 0, 24);
}

static double
motionScale(void)
{
  /* CromaticaMotionScale (a debugging aid, default 1) stretches every
     transition so it can be inspected frame by frame. */
  double scale = [[NSUserDefaults standardUserDefaults] doubleForKey: @"CromaticaMotionScale"];
  return scale > 0 ? scale : 1.0;
}

+ (void) run: (CromaticaFade *)f
{
  NSTimer *t = [NSTimer timerWithTimeInterval: 1.0 / 60.0 target: f selector: @selector(tick:)
                                     userInfo: nil repeats: YES];
  f->timer = t;   /* the timer retains f; the map keeps f until it stops */
  [runningFades setObject: f forKey: f->window];
  [[NSRunLoop currentRunLoop] addTimer: t forMode: NSDefaultRunLoopMode];
  [[NSRunLoop currentRunLoop] addTimer: t forMode: NSModalPanelRunLoopMode];
  [[NSRunLoop currentRunLoop] addTimer: t forMode: NSEventTrackingRunLoopMode];
}

+ (void) fadeInWindow: (NSWindow *)window duration: (NSTimeInterval)ms
{
  [self fadeInWindow: window duration: ms settle: NSZeroSize];
}

+ (void) fadeInWindow: (NSWindow *)window duration: (NSTimeInterval)ms settle: (NSSize)offset
{
  CromaticaFade *f;

  if (window == nil)
    return;
  if (runningFades == nil)
    runningFades = RETAIN([NSMapTable mapTableWithKeyOptions: NSMapTableObjectPointerPersonality
                                                valueOptions: NSMapTableStrongMemory]);
  [(CromaticaFade *)[runningFades objectForKey: window] finish];
  if ([self reduceMotion] || ms <= 0)
    {
      [window setAlphaValue: 1.0];
      return;
    }
  f = AUTORELEASE([CromaticaFade new]);
  f->window = window;
  f->start = [NSDate timeIntervalSinceReferenceDate];
  f->duration = ms / 1000.0 * motionScale();
  f->from = 0.0;
  f->to = 1.0;
  f->origin = [window frame].origin;
  f->settle = offset;
  [window setAlphaValue: 0.0];
  if (offset.width != 0 || offset.height != 0)
    [window setFrameOrigin: NSMakePoint(f->origin.x + offset.width, f->origin.y + offset.height)];
  [self run: f];
}

+ (void) fadeOutSnapshotOfWindow: (NSWindow *)window duration: (NSTimeInterval)ms
{
  NSView *cv = [window contentView];
  NSBitmapImageRep *rep;
  NSImage *img;
  NSImageView *iv;
  NSWindow *g;
  CromaticaFade *f;

  if (window == nil || ![window isVisible] || [self reduceMotion] || ms <= 0 || cv == nil)
    return;
  [(CromaticaFade *)[runningFades objectForKey: window] finish];   /* an open fade still running */
  rep = [cv bitmapImageRepForCachingDisplayInRect: [cv bounds]];
  if (rep == nil)
    return;
  [cv cacheDisplayInRect: [cv bounds] toBitmapImageRep: rep];
  img = AUTORELEASE([[NSImage alloc] initWithSize: [cv bounds].size]);
  [img addRepresentation: rep];
  g = [[NSWindow alloc] initWithContentRect: [window frame] styleMask: NSBorderlessWindowMask
                                    backing: NSBackingStoreBuffered defer: NO];
  [g setReleasedWhenClosed: NO];
  [g setLevel: [window level]];
  [g setOpaque: NO];
  [g setHasShadow: NO];
  iv = AUTORELEASE([[NSImageView alloc] initWithFrame: [cv bounds]]);
  [iv setImageFrameStyle: NSImageFrameNone];
  [iv setImageScaling: NSImageScaleNone];
  [iv setImage: img];
  [g setContentView: iv];
  [g setAlphaValue: [window alphaValue]];
  if (snapshotWindows == nil)
    snapshotWindows = RETAIN([NSHashTable hashTableWithOptions: NSPointerFunctionsObjectPointerPersonality]);
  [snapshotWindows addObject: g];
  [g orderFront: nil];
  if (runningFades == nil)
    runningFades = RETAIN([NSMapTable mapTableWithKeyOptions: NSMapTableObjectPointerPersonality
                                                valueOptions: NSMapTableStrongMemory]);
  f = AUTORELEASE([CromaticaFade new]);
  f->window = g;   /* owned by the fade until -finish */
  f->ghost = YES;
  f->start = [NSDate timeIntervalSinceReferenceDate];
  f->duration = ms / 1000.0 * motionScale();
  f->from = [window alphaValue];
  f->to = 0.0;
  f->origin = [g frame].origin;
  [self run: f];
}
@end
