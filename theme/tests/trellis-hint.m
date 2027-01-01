/* trellis-hint.m: Trellis 0.14.10 and later draw the hint in their own
 * fields and text areas in the System list's placeholderTextColor. With
 * Cromatica that key is the hook's colour, so the hint in a Trellis
 * <field>, search field, <tokens> and <textarea> reads at 4.5:1 (7:1 with
 * CROMATICA_CONTRAST=high) against the background really behind it, by
 * the drawn pixels; a <tokens> field is transparent, so it is also tried
 * on the darkest light plane (croToolbarBottom) and on croSheet. A disabled field keeps disabledControlTextColor and
 * an app's own attributed placeholder keeps its colour. After a switch to
 * the GNUstep theme the hints are disabledControlTextColor again.
 * Older Trellis ignore the key: there the hints stay as they were, which
 * this test reports (exit 1) rather than hides.
 *
 * Build against a built Trellis tree T (needs LD_LIBRARY_PATH=$T/obj):
 *   clang $(gnustep-config --objc-flags) -fobjc-arc -fblocks
 *     -I$T/Source/View -I$T/Source/Engine -I$T/Source trellis-hint.m
 *     -o th $(gnustep-config --gui-libs) -L$T/obj -lTrellis -lTrellisEngine
 * Run with -GSTheme <Cromatica.theme> [-CromaticaAppearance dark]. Exit 0
 * on pass, 1 on fail, 2 if the setup is wrong. */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import "TRBoxView.h"
#import "TRLoader.h"

static int bad;
static NSView *root;
static NSWindow *win;

static void
check(BOOL ok, NSString *what)
{
  printf("%s %s\n", ok ? "ok  " : "FAIL", [what UTF8String]);
  if (!ok)
    bad = 1;
}

static NSColor *rgb(NSColor *c) { return [c colorUsingColorSpaceName: NSCalibratedRGBColorSpace]; }
static double lin(double v) { return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4); }
static double lum(NSColor *c)
{
  return 0.2126 * lin([c redComponent]) + 0.7152 * lin([c greenComponent]) + 0.0722 * lin([c blueComponent]);
}
static double ratio(NSColor *a, NSColor *b)
{
  double x = lum(a), y = lum(b);
  return (MAX(x, y) + 0.05) / (MIN(x, y) + 0.05);
}
static double apart(NSColor *a, NSColor *b)
{
  return MAX(fabs([a redComponent] - [b redComponent]),
             MAX(fabs([a greenComponent] - [b greenComponent]), fabs([a blueComponent] - [b blueComponent])));
}
static NSColor *over(NSColor *c, NSColor *bg)
{
  c = rgb(c);
  CGFloat a = [c alphaComponent], w = 1 - a;
  return [NSColor colorWithCalibratedRed: [c redComponent] * a + [bg redComponent] * w
                                   green: [c greenComponent] * a + [bg greenComponent] * w
                                    blue: [c blueComponent] * a + [bg blueComponent] * w alpha: 1];
}
static NSString *hex(NSColor *c)
{
  return c == nil ? @"nothing" : [NSString stringWithFormat: @"#%02x%02x%02x", (int)lround([c redComponent] * 255),
                                  (int)lround([c greenComponent] * 255), (int)lround([c blueComponent] * 255)];
}

/* The drawn pixel farthest from the background inside the view (its
 * border and a search field's icon left out); *bg is that background. */
static NSColor *
ink(NSString *ident, NSColor **bg)
{
  NSView *v = [TRLoader viewWithIdentifier: ident inView: root];
  if (v == nil)
    return nil;
  NSRect r = NSInsetRect([v convertRect: [v bounds] toView: root], 30, 6);
  NSBitmapImageRep *rep = [root bitmapImageRepForCachingDisplayInRect: r];
  [root cacheDisplayInRect: r toBitmapImageRep: rep];
  NSColor *back = rgb([rep colorAtX: [rep pixelsWide] - 1 y: 0]), *best = back;
  for (NSInteger y = 0; y < [rep pixelsHigh]; y++)
    for (NSInteger x = 0; x < [rep pixelsWide]; x++)
      {
        NSColor *c = rgb([rep colorAtX: x y: y]);
        if (apart(c, back) > apart(best, back))
          best = c;
      }
  *bg = back;
  return best;
}

/* The hint in `ident` is `want` over its background (within antialiasing). */
static void
is(NSString *when, NSString *ident, NSColor *want, double need)
{
  NSColor *bg = nil, *got = ink(ident, &bg), *w = got ? over(want, bg) : nil;
  BOOL same = got && apart(got, w) < 0.07;
  if (need > 0)
    check(same && ratio(got, bg) >= need,
          [NSString stringWithFormat: @"%@: %@ hint %@ on %@ at %.2f:1 (want %@, >= %.1f:1)",
                    when, ident, hex(got), hex(bg), got ? ratio(got, bg) : 0.0, hex(w), need]);
  else
    check(same, [NSString stringWithFormat: @"%@: %@ hint %@ on %@ (want %@)", when, ident, hex(got), hex(bg), hex(w)]);
}

int
main(void)
{
  @autoreleasepool
    {
      NSError *err = nil;
      double need = getenv("CROMATICA_CONTRAST") && !strcmp(getenv("CROMATICA_CONTRAST"), "high") ? 7.0 : 4.5;

      setvbuf(stdout, NULL, _IONBF, 0);
      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      NSString *src = @"<column style=\"padding: 20px; gap: 12px; align-items: stretch\">"
        @"<style> .h { font-size: 30px; height: 52px; } </style>"
        @"<field id=\"field\" class=\"h\" placeholder=\"MMMMMM\"/>"
        @"<field id=\"search\" kind=\"search\" class=\"h\" placeholder=\"MMMMMM\"/>"
        @"<tokens id=\"tokens\" class=\"h\" placeholder=\"MMMMMM\"/>"
        @"<textarea id=\"area\" class=\"h\" placeholder=\"MMMMMM\"/>"
        @"<column style=\"padding: 4px; background-color: -tr-system(croToolbarBottom)\">"
        @"<tokens id=\"tokens-bar\" class=\"h\" placeholder=\"MMMMMM\"/></column>"
        @"<column style=\"padding: 4px; background-color: -tr-system(croSheet)\">"
        @"<tokens id=\"tokens-sheet\" class=\"h\" placeholder=\"MMMMMM\"/></column>"
        @"<field id=\"off\" class=\"h\" placeholder=\"MMMMMM\"/>"
        @"<field id=\"own\" class=\"h\"/>"
        @"</column>";
      TRMarkupDocument *doc = [TRMarkupDocument documentWithString: src name: @"hint.trellis" error: &err];
      root = doc ? [TRLoader loadDocument: doc owner: nil error: &err] : nil;
      if (root == nil)
        {
          fprintf(stderr, "setup: %s\n", [[err localizedDescription] UTF8String]);
          return 2;
        }
      win = [[NSWindow alloc] initWithContentRect: NSMakeRect(50, 50, 480, 680) styleMask: NSTitledWindowMask
                                          backing: NSBackingStoreBuffered defer: NO];
      [win setReleasedWhenClosed: NO];
      [win setContentView: root];
      [(NSTextField *)[TRLoader viewWithIdentifier: @"off" inView: root] setEnabled: NO];
      NSColor *mine = [NSColor colorWithCalibratedRed: 0.8 green: 0.4 blue: 0 alpha: 1];
      [[(NSTextField *)[TRLoader viewWithIdentifier: @"own" inView: root] cell] setPlaceholderAttributedString:
         [[NSAttributedString alloc] initWithString: @"MMMMMM" attributes:
            @{ NSForegroundColorAttributeName: mine, NSFontAttributeName: [NSFont systemFontOfSize: 30] }]];
      [win orderFront: nil];
      [win makeFirstResponder: nil];
      [win display];

      NSColor *key = [[NSColorList colorListNamed: @"System"] colorWithKey: @"placeholderTextColor"];
      printf("     placeholderTextColor %s alpha %.2f\n", [hex(rgb(key)) UTF8String], key ? [rgb(key) alphaComponent] : 0.0);
      check(key != nil, @"key: the System list has placeholderTextColor");
      for (NSString *ident in @[ @"field", @"search", @"tokens", @"area", @"tokens-bar", @"tokens-sheet" ])
        is(@"Cromatica", ident, key ?: [NSColor disabledControlTextColor], need);
      is(@"Cromatica", @"off", [NSColor disabledControlTextColor], 0);
      is(@"Cromatica", @"own", mine, 0);

      [GSTheme setTheme: [GSTheme loadThemeNamed: @"GNUstep"] ?: [[GSTheme alloc] initWithBundle: nil]];
      for (int i = 0; i < 5; i++)
        [[NSRunLoop currentRunLoop] runMode: NSDefaultRunLoopMode beforeDate: [NSDate dateWithTimeIntervalSinceNow: 0.01]];
      [win display];
      for (NSString *ident in @[ @"field", @"area" ])
        is(@"after a switch to GNUstep", ident, [NSColor disabledControlTextColor], 0);
      return bad;
    }
}
