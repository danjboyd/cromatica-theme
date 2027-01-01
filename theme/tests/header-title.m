/* header-title.m: the identity plane keeps the app's whole name when the
 * Trellis header bar would overflow anyway (WIN-02 with a header bar).
 *
 * A window with AIManager Next's one-row header: two view switchers
 * and a search field in a <window-header>. Built with Trellis (see the
* flags in the build line below). At each width the plane's width
 * (the decoration view's -planeWidth) is read:
 *   wide (1440): the whole name fits beside the whole bar;
 *   700:  the bar's compact width (524 on 0.14.7, the switches counted)
 *         doesn't fit even beside a plane at its 160 pt floor, so the
 *         switches go under "..." anyway: the plane keeps the whole name
 *         (it was cut to 90 pt of title);
 *   bar:  at 700, the bar still gets at least its minimum width;
 *   420:  too narrow for both: the plane is at its floor (160);
 *   steady: from 1440 down to 420 in 10 pt steps and back up, the plane
 *         width at each width is the same both ways.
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

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      NSWindow *w;
      NSView *dv, *bar;
      NSError *err = nil;
      TRMarkupDocument *doc;
      TRBoxView *box;
      NSDictionary *a;
      CGFloat nameW, full, p, x, steps[200];
      int n = 0, i;
      NSString *page = @"<column><window-header title=\"All agents\" subtitle=\"18 agents\">"
        @"<view-switcher><view-item title=\"Mine\" selected=\"yes\"/><view-item title=\"Everyone\"/></view-switcher>"
        @"<view-switcher><view-item title=\"Table\"/><view-item title=\"List\" selected=\"yes\"/></view-switcher>"
        @"<field kind=\"search\" id=\"find\" placeholder=\"Search agents\"/>"
        @"</window-header><label>body</label></column>\n";

      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      [NSApp setMainMenu: [[NSMenu alloc] initWithTitle: @"AIManager"]];
      [NSApp finishLaunching];
      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(40, 40, 1440, 300)
                                      styleMask: NSTitledWindowMask | NSClosableWindowMask
                                                 | NSMiniaturizableWindowMask | NSResizableWindowMask
                                        backing: NSBackingStoreBuffered
                                          defer: NO];
      doc = [TRMarkupDocument documentWithString: page name: @"header-title.trellis" error: &err];
      box = doc ? [TRLoader loadDocument: doc owner: nil error: &err] : nil;
      if (box == nil)
        {
          fprintf(stderr, "setup: load failed: %s\n", [[err localizedDescription] UTF8String]);
          return 2;
        }
      [w setContentView: box];
      [w makeKeyAndOrderFront: nil];
      [w display];
      dv = [[w contentView] superview];
      bar = nil;
      for (NSView *v in [dv subviews])
        if ([v respondsToSelector: @selector(minimumSize)] && [v respondsToSelector: @selector(itemSlots)])
          bar = v;
      if (![dv respondsToSelector: @selector(planeWidth)] || bar == nil
          || ![[dv performSelector: @selector(appTitle)] isEqualToString: @"AIManager"])
        {
          fprintf(stderr, "setup: no plane, no header bar, or the title isn't AIManager\n");
          return 2;
        }
      a = [NSDictionary dictionaryWithObject: [dv performSelector: @selector(titleFont)]
                                      forKey: NSFontAttributeName];
      nameW = ceil([@"AIManager" sizeWithAttributes: a].width);
      printf("     bar natural %.0f, compact %.0f, minimum %.0f; name %.0f\n",
             measure(bar, @selector(naturalSize)), measure(bar, @selector(compactSize)),
             measure(bar, @selector(minimumSize)), nameW);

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

      for (x = 1440; x >= 420; x -= 10)
        {
          width(w, x);
          steps[n++] = measure(dv, @selector(planeWidth));
        }
      for (i = n - 1, x = 420; i >= 0; i--, x += 10)
        {
          width(w, x);
          if (fabs(measure(dv, @selector(planeWidth)) - steps[i]) > 0.5)
            break;
        }
      check(i < 0, i < 0 ? @"steady: the same plane width shrinking and growing"
                         : [NSString stringWithFormat: @"steady: differs at %.0f", x]);
      return bad;
    }
}
