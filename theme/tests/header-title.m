/* header-title.m: the identity plane beside a Trellis header bar (WIN-02
 * with a header bar): the title keeps its width while the bar's other
 * items can go under "...", but never takes the room of the bar's main
 * (kind="primary") button.
 *
 * Built with Trellis: clang $(gnustep-config --objc-flags) -fobjc-arc
 * -fblocks -I$T/Source/View -I$T/Source/Engine -I$T/Source header-title.m
 * $(gnustep-config --gui-libs) -L$T/obj -lTrellis -lTrellisEngine.
 *
 * 1. AIManager Next's one-row header: two view switchers and a search
 *    field in a <window-header>, the app called "AIManager". The plane's
 *    width is the decoration view's -planeWidth:
 *      wide (1440): the whole name;
 *      700:  compact (524 on 0.14.7) doesn't fit beside the plane, so the
 *            switchers go under "...": the plane keeps the whole name (it
 *            was cut to 90 pt of title);
 *      bar:  at 700 the bar keeps its minimum;
 *      420:  the plane at its floor (160);
 *      steady: 1440 down to 420 in 10 pt steps and back up give the same
 *            plane width at each width;
 *      wider: the plane never narrows as the window widens.
 * 2. The same header with a main button and a long title and subtitle:
 *      primary: from 1440 down to 420, wherever the bar can keep its
 *            primaries beside a plane at its floor, the main button is in
 *            the bar, not under "...";
 *      wider: as above.
 * Run with -GSTheme <Cromatica.theme>. Exit 0 on pass, 1 on fail, 2 if
 * the setup is wrong. */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import "TRBoxView.h"
#import "TRLoader.h"

static int bad;

static void
check(BOOL ok, NSString *what)
{
  printf("%s %s\n", ok ? "ok  " : "FAIL", [what UTF8String]);
  if (!ok)
    bad = 1;
}

static CGFloat
measure(id v, SEL s)
{
  if (![v respondsToSelector: s])
    return -1;
  if (s == @selector(planeWidth))
    return ((CGFloat (*)(id, SEL))[v methodForSelector: s])(v, s);
  return ((NSSize (*)(id, SEL))[v methodForSelector: s])(v, s).width;
}

static void
width(NSWindow *w, CGFloat x)
{
  NSRect f = [w frame];

  f.size.width = x;
  [w setFrame: f display: YES];
}

/* A window holding `page`, its decoration view and header bar; nil on a
   setup failure (reported). */
static NSWindow *
openHeader(NSString *page, NSString *subtitle, NSView **dvOut, NSView **barOut, TRBoxView **boxOut)
{
  NSError *err = nil;
  TRMarkupDocument *doc = [TRMarkupDocument documentWithString: page name: @"header-title.trellis" error: &err];
  TRBoxView *box = doc ? [TRLoader loadDocument: doc owner: nil error: &err] : nil;
  NSWindow *w;
  NSView *dv, *bar = nil;

  if (box == nil)
    {
      fprintf(stderr, "setup: load failed: %s\n", [[err localizedDescription] UTF8String]);
      return nil;
    }
  w = [[NSWindow alloc] initWithContentRect: NSMakeRect(40, 40, 1440, 300)
                                  styleMask: NSTitledWindowMask | NSClosableWindowMask
                                             | NSMiniaturizableWindowMask | NSResizableWindowMask
                                    backing: NSBackingStoreBuffered
                                      defer: NO];
  [w setReleasedWhenClosed: NO];
  [w setContentView: box];
  if (subtitle != nil)
    [w setTitle: subtitle];
  [w makeKeyAndOrderFront: nil];
  [w display];
  dv = [[w contentView] superview];
  for (NSView *v in [dv subviews])
    if ([v respondsToSelector: @selector(minimumSize)] && [v respondsToSelector: @selector(itemSlots)])
      bar = v;
  if (![dv respondsToSelector: @selector(planeWidth)] || bar == nil)
    {
      fprintf(stderr, "setup: no plane or no header bar\n");
      return nil;
    }
  *dvOut = dv;
  *barOut = bar;
  *boxOut = box;
  return w;
}

/* The plane's width at 1440 down to 420 in 10 pt steps into `steps`;
   NO if a wider window ever gives a narrower plane. */
static BOOL
widerNeverNarrower(NSWindow *w, NSView *dv, CGFloat *steps, int *n, CGFloat *at)
{
  CGFloat x;
  BOOL ok = YES;

  *n = 0;
  for (x = 1440; x >= 420; x -= 10)
    {
      width(w, x);
      steps[*n] = measure(dv, @selector(planeWidth));
      if (*n > 0 && steps[*n] > steps[*n - 1] + 0.5 && ok)
        ok = NO, *at = x;
      (*n)++;
    }
  return ok;
}

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      NSWindow *w;
      NSView *dv, *bar;
      TRBoxView *box;
      NSDictionary *a;
      CGFloat nameW, full, p, x, at = 0, steps[200], keep;
      int n = 0, i;
      BOOL inBar = YES;
      NSString *header = @"<view-switcher><view-item title=\"Mine\" selected=\"yes\"/><view-item title=\"Everyone\"/></view-switcher>"
        @"<view-switcher><view-item title=\"Table\"/><view-item title=\"List\" selected=\"yes\"/></view-switcher>"
        @"<field kind=\"search\" id=\"find\" placeholder=\"Search agents\"/>";

      setvbuf(stdout, NULL, _IONBF, 0);
      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      [NSApp setMainMenu: [[NSMenu alloc] initWithTitle: @"AIManager"]];
      [NSApp finishLaunching];

      /* 1. AIManager Next's header */
      w = openHeader([NSString stringWithFormat: @"<column><window-header title=\"All agents\">%@</window-header>"
                          @"<label>body</label></column>\n", header], nil, &dv, &bar, &box);
      if (w == nil)
        return 2;
      if (![[dv performSelector: @selector(appTitle)] isEqualToString: @"AIManager"])
        {
          fprintf(stderr, "setup: the title isn't AIManager\n");
          return 2;
        }
      a = [NSDictionary dictionaryWithObject: [dv performSelector: @selector(titleFont)]
                                      forKey: NSFontAttributeName];
      nameW = ceil([@"AIManager" sizeWithAttributes: a].width);
      printf("     bar natural %.0f, compact %.0f, minimum %.0f, keeping primaries %.0f; name %.0f\n",
             measure(bar, @selector(naturalSize)), measure(bar, @selector(compactSize)),
             measure(bar, @selector(minimumSize)), measure(bar, @selector(minimumSizeKeepingPrimaries)), nameW);

      full = measure(dv, @selector(planeWidth));
      check(full - 70 >= nameW, [NSString stringWithFormat: @"wide: the whole name (plane %.0f)", full]);
      width(w, 700);
      p = measure(dv, @selector(planeWidth));
      check(p - 70 >= nameW, [NSString stringWithFormat: @"700: the whole name (plane %.0f)", p]);
      check(NSWidth([dv bounds]) - 172 - 30 - p >= measure(bar, @selector(minimumSize)),
            [NSString stringWithFormat: @"bar: %.0f left for the bar", NSWidth([dv bounds]) - 172 - 30 - p]);
      width(w, 420);
      p = measure(dv, @selector(planeWidth));
      check(p <= 160.5, [NSString stringWithFormat: @"420: the plane at its floor (%.0f)", p]);

      check(widerNeverNarrower(w, dv, steps, &n, &at),
            [NSString stringWithFormat: @"wider: a wider window never gives a narrower plane%@",
                      at > 0 ? [NSString stringWithFormat: @" (narrower at %.0f)", at] : @""]);
      for (i = n - 1, x = 420; i >= 0; i--, x += 10)
        {
          width(w, x);
          if (fabs(measure(dv, @selector(planeWidth)) - steps[i]) > 0.5)
            break;
        }
      check(i < 0, i < 0 ? @"steady: the same plane width shrinking and growing"
                         : [NSString stringWithFormat: @"steady: differs at %.0f", x]);
      [w close];

      /* 2. With a main button, a long title and a long subtitle */
      [[NSApp mainMenu] setTitle: @"AIManager Next for the Hearing Data Pipeline"];
      w = openHeader([NSString stringWithFormat: @"<column><window-header title=\"All agents\">%@"
                          @"<button id=\"go\" kind=\"primary\">New agent</button></window-header>"
                          @"<label>body</label></column>\n", header],
               @"18 agents in the hearing data pipeline, 8 need you", &dv, &bar, &box);
      if (w == nil)
        return 2;
      {
        NSView *go = [TRLoader viewWithIdentifier: @"go" inView: box];

        if (go == nil || ![bar respondsToSelector: @selector(minimumSizeKeepingPrimaries)])
          {
            fprintf(stderr, "setup: no main button, or this Trellis has no -minimumSizeKeepingPrimaries\n");
            return 2;
          }
        keep = measure(bar, @selector(minimumSizeKeepingPrimaries));
        printf("     bar natural %.0f, compact %.0f, minimum %.0f, keeping primaries %.0f\n",
               measure(bar, @selector(naturalSize)), measure(bar, @selector(compactSize)),
               measure(bar, @selector(minimumSize)), keep);
        for (x = 1440; x >= 420; x -= 10)
          {
            width(w, x);
            [w displayIfNeeded];
            if (NSWidth([dv bounds]) - 172 - 30 - 160 >= keep
                && ([go isHiddenOrHasHiddenAncestor] || [go window] != w))
              {
                inBar = NO;
                break;
              }
          }
        check(inBar, inBar ? @"primary: the main button stays in the bar wherever it can"
                           : [NSString stringWithFormat: @"primary: the main button went under \"...\" at %.0f (plane %.0f)",
                                       x, measure(dv, @selector(planeWidth))]);
        at = 0;
        check(widerNeverNarrower(w, dv, steps, &n, &at),
              [NSString stringWithFormat: @"wider (main button): a wider window never gives a narrower plane%@",
                        at > 0 ? [NSString stringWithFormat: @" (narrower at %.0f)", at] : @""]);
      }
      return bad;
    }
}
