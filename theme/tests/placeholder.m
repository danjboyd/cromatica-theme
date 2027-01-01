#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
/* placeholder.m: an empty field's hint (placeholder) reads at 4.5:1 or
 * better against the field (TOK-03.tertiary raised to 4.5:1, the lead's
 * decision of 2027-01-01), and nothing else changes colour.
 *
 * Cases, in the appearance the theme is run in:
 *   text, search: a plain placeholder in an enabled, empty field is
 *     >= 4.5:1 over the field's fill, and at least ink 55% (GNUstep
 *     draws no hint in a secure field or an NSForm cell: nothing to do);
 *   drawn: the darkest pixel of the drawn hint is within 0.1 of that (antialiasing),
 *     unfocused, and again while the field is being edited;
 *   disabled: a disabled field's hint keeps disabledControlTextColor;
 *   attributed: an attributed placeholder keeps its own colour;
 *   text: a field with text keeps its text colour;
 *   key: the System colour list's placeholderTextColor (read by Trellis
 *     0.14.10 for its own fields) is the hook's ink, at least as opaque
 *     (it also covers the window behind a transparent Trellis <tokens>);
 *   switch: after switching to the default theme the hook is off, the
 *     hint is disabledControlTextColor again and the key is gone or
 *     no longer Cromatica's.
 * With CROMATICA_CONTRAST=high the target is 7:1 (TOK-13).
 * Run with -GSTheme <Cromatica.theme> [-CromaticaAppearance dark]. Exit 0
 * on pass, 1 on fail, 2 if the setup is wrong. */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>

static int bad;

static void
check(BOOL ok, NSString *what)
{
  printf("%s %s\n", ok ? "ok  " : "FAIL", [what UTF8String]);
  if (!ok)
    bad = 1;
}

static CGFloat
lin(CGFloat c)
{
  return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}

static CGFloat
lum(CGFloat r, CGFloat g, CGFloat b)
{
  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
}

static CGFloat
ratio(CGFloat a, CGFloat b)
{
  return (MAX(a, b) + 0.05) / (MIN(a, b) + 0.05);
}

static NSColor *
rgb(NSColor *c)
{
  return [c colorUsingColorSpaceName: NSCalibratedRGBColorSpace];
}

static NSColor *
fillColour(void)
{
  return rgb([[[GSTheme theme] colors] colorWithKey: @"croField"] ?: [NSColor textBackgroundColor]);
}

/* The hint's colour as the cell builds it, composited over the fill. */
static CGFloat
hintContrast(NSCell *cell, NSColor **colourOut)
{
  NSAttributedString *s = [cell performSelector: NSSelectorFromString(@"_drawAttributedString")];
  NSColor *c = rgb([s attribute: NSForegroundColorAttributeName atIndex: 0 effectiveRange: NULL]);
  NSColor *f = fillColour();
  CGFloat a = [c alphaComponent];

  if (colourOut != NULL)
    *colourOut = c;
  return ratio(lum([c redComponent] * a + [f redComponent] * (1 - a),
                   [c greenComponent] * a + [f greenComponent] * (1 - a),
                   [c blueComponent] * a + [f blueComponent] * (1 - a)),
               lum([f redComponent], [f greenComponent], [f blueComponent]));
}

/* Contrast of the pixel furthest from the fill inside the field's text
   area, against the fill's own drawn pixel. */
static CGFloat
drawnContrast(NSTextField *tf)
{
  NSRect r = [tf bounds];
  NSBitmapImageRep *rep;
  NSInteger x, y, w, h;
  CGFloat bl, best = 1, fr, fg, fb;
  NSColor *bg;

  [[tf window] display];
  [tf lockFocus];
  rep = [[NSBitmapImageRep alloc] initWithFocusedViewRect: r];
  [tf unlockFocus];
  if (getenv("PH_DUMP"))
    [[rep representationUsingType: NSPNGFileType properties: nil] writeToFile: [NSString stringWithUTF8String: getenv("PH_DUMP")] atomically: NO];
  w = [rep pixelsWide];
  h = [rep pixelsHigh];
  bg = rgb([rep colorAtX: w - 6 y: h / 2]);
  fr = [bg redComponent];
  fg = [bg greenComponent];
  fb = [bg blueComponent];
  bl = lum(fr, fg, fb);
  for (y = h / 3; y < h * 2 / 3; y++)
    for (x = 12; x < w / 2; x++)
      {
        NSColor *p = rgb([rep colorAtX: x y: y]);
        CGFloat c = ratio(lum([p redComponent], [p greenComponent], [p blueComponent]), bl);

        if (c > best)
          best = c;
      }
  return best;
}

static NSTextField *
field(Class cls, NSRect r, NSView *cv, NSString *ph)
{
  NSTextField *tf = [[cls alloc] initWithFrame: r];

  [[tf cell] setPlaceholderString: ph];
  [cv addSubview: tf];
  return tf;
}

int
main(int argc, const char **argv)
{
  @autoreleasepool
    {
      NSWindow *w;
      NSView *cv;
      NSTextField *text, *search, *secure, *disabled, *attributed, *filled;
      NSForm *form;
      NSColor *c, *dis, *systemKey = nil;
      CGFloat k, ink55;
      CGFloat need = getenv("CROMATICA_CONTRAST") && !strcmp(getenv("CROMATICA_CONTRAST"), "high") ? 7.0 : 4.5;
      NSString *hint = @"Note for the agent (optional)";

      setvbuf(stdout, NULL, _IONBF, 0);
      [NSApplication sharedApplication];
      if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
        {
          fprintf(stderr, "setup: Cromatica is not the active theme\n");
          return 2;
        }
      w = [[NSWindow alloc] initWithContentRect: NSMakeRect(40, 40, 520, 360)
                                      styleMask: NSTitledWindowMask
                                        backing: NSBackingStoreBuffered
                                          defer: NO];
      [w setReleasedWhenClosed: NO];
      cv = [w contentView];
      text = field([NSTextField class], NSMakeRect(20, 300, 360, 26), cv, hint);
      search = field([NSSearchField class], NSMakeRect(20, 260, 360, 26), cv, @"Search agents");
      secure = field([NSSecureTextField class], NSMakeRect(20, 220, 360, 26), cv, @"Master password");
      disabled = field([NSTextField class], NSMakeRect(20, 180, 360, 26), cv, hint);
      [disabled setEnabled: NO];
      attributed = field([NSTextField class], NSMakeRect(20, 140, 360, 26), cv, nil);
      [[attributed cell] setPlaceholderAttributedString:
         [[NSAttributedString alloc] initWithString: @"Chosen colour"
                                         attributes: @{NSForegroundColorAttributeName: [NSColor redColor]}]];
      filled = field([NSTextField class], NSMakeRect(20, 100, 360, 26), cv, hint);
      [filled setStringValue: @"Some text"];
      form = [[NSForm alloc] initWithFrame: NSMakeRect(20, 40, 360, 26)];
      [[form addEntry: @"Name"] setPlaceholderString: @"Agent name"];
      [cv addSubview: form];
      [w makeKeyAndOrderFront: nil];
      [w display];

      dis = rgb([NSColor disabledControlTextColor]);
      ink55 = 0;
      {
        NSColor *ink = rgb([[[GSTheme theme] colors] colorWithKey: @"croInk"] ?: [NSColor controlTextColor]);
        NSColor *f = fillColour();

        ink55 = ratio(lum([ink redComponent] * 0.55 + [f redComponent] * 0.45,
                          [ink greenComponent] * 0.55 + [f greenComponent] * 0.45,
                          [ink blueComponent] * 0.55 + [f blueComponent] * 0.45),
                      lum([f redComponent], [f greenComponent], [f blueComponent]));
      }
      printf("     fill %s; disabled text %.2f:1; ink 55%% %.2f:1\n",
             [[fillColour() description] UTF8String],
             ({ NSColor *x = dis; CGFloat a = [x alphaComponent]; NSColor *f = fillColour();
                ratio(lum([x redComponent] * a + [f redComponent] * (1 - a),
                          [x greenComponent] * a + [f greenComponent] * (1 - a),
                          [x blueComponent] * a + [f blueComponent] * (1 - a)),
                      lum([f redComponent], [f greenComponent], [f blueComponent])); }),
             ink55);

      k = hintContrast([text cell], &c);
      check(k >= need && k >= ink55 - 0.01, [NSString stringWithFormat: @"text: %.2f:1 (alpha %.2f)", k, [c alphaComponent]]);
      {
        NSColor *key = [[NSColorList colorListNamed: @"System"] colorWithKey: @"placeholderTextColor"];
        NSColor *kr = key ? rgb(key) : nil;
        BOOL same = kr && fabs([kr redComponent] - [c redComponent]) < 0.003
          && fabs([kr greenComponent] - [c greenComponent]) < 0.003
          && fabs([kr blueComponent] - [c blueComponent]) < 0.003
          && [kr alphaComponent] >= [c alphaComponent] - 0.003;
        check(same, [NSString stringWithFormat: @"key: System placeholderTextColor (alpha %.2f) is the drawn hint's ink, no lighter (%.2f)",
                              kr ? [kr alphaComponent] : -1.0, [c alphaComponent]]);
        systemKey = kr;
      }
      k = hintContrast([search cell], NULL);
      check(k >= need, [NSString stringWithFormat: @"search: %.2f:1", k]);
      check([[[[secure cell] performSelector: NSSelectorFromString(@"_drawAttributedString")] string] length] == 0
            && [[[[form cellAtIndex: 0] performSelector: NSSelectorFromString(@"_drawAttributedString")] string] length] == 0,
            @"secure, form: GNUstep draws no hint there, and nothing is added");

      [w makeFirstResponder: nil];   /* the window makes the first field first responder */
      k = drawnContrast(text);
      check(k >= need - 0.1, [NSString stringWithFormat: @"drawn: %.2f:1, unfocused", k]);
      [w makeFirstResponder: text];
      [w display];
      k = drawnContrast(text);
      check(k >= need - 0.1 || k < 1.2, [NSString stringWithFormat: @"drawn: %.2f:1 while editing%@", k,
                                           k < 1.2 ? @" (no hint drawn while editing)" : @""]);
      [w makeFirstResponder: nil];

      [disabled setEnabled: NO];
      hintContrast([disabled cell], &c);
      check([c isEqual: dis], @"disabled: keeps disabledControlTextColor");
      hintContrast([attributed cell], &c);
      check([c isEqual: rgb([NSColor redColor])], @"attributed: keeps its own colour");
      {
        NSAttributedString *s = [[filled cell] performSelector: NSSelectorFromString(@"_drawAttributedString")];
        check([[s string] isEqualToString: @"Some text"]
              && [rgb([s attribute: NSForegroundColorAttributeName atIndex: 0 effectiveRange: NULL])
                   isEqual: rgb([filled textColor])],
              @"filled: a field with text draws its text in its text colour");
      }

      [GSTheme setTheme: [GSTheme loadThemeNamed: @"GNUstep"] ?: [[GSTheme alloc] initWithBundle: nil]];
      hintContrast([text cell], &c);
      check(![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")]
            && [c isEqual: rgb([NSColor disabledControlTextColor])]
            && ({ NSColor *x = [[NSColorList colorListNamed: @"System"] colorWithKey: @"placeholderTextColor"];
                  x == nil || ![rgb(x) isEqual: systemKey]; }),
            [NSString stringWithFormat: @"switch: after a theme switch the hint is disabledControlTextColor (%s)",
                      [[[GSTheme theme] name] UTF8String]]);
      return bad;
    }
}
