/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
#import "CromaticaPainter.h"

extern BOOL CromaticaIsDark(void);   /* CromaticaTheme.m */
@interface NSGradient (CromaticaPrivate)
- (void) _drawInRect: (NSRect)rect angle: (CGFloat)angle;
@end

extern BOOL CromaticaIsHighContrast(void);
extern BOOL CromaticaAccessibleLabels(void);
#import "CromaticaPerf.h"
#include <math.h>

/* ---- colour helpers -------------------------------------------------- */

NSColor *
CromaticaColorFromHex(NSString *hex)
{
  unsigned int v = 0;
  NSScanner *s;
  CGFloat a = 1.0;

  if (![hex hasPrefix: @"#"])
    return nil;
  s = [NSScanner scannerWithString: [hex substringFromIndex: 1]];
  if (![s scanHexInt: &v])
    return nil;
  if ([hex length] == 9)
    {
      a = (v & 0xFF) / 255.0;
      v >>= 8;
    }
  return [NSColor colorWithCalibratedRed: ((v >> 16) & 0xFF) / 255.0
                                   green: ((v >> 8) & 0xFF) / 255.0
                                    blue: (v & 0xFF) / 255.0
                                   alpha: a];
}

/* OKLab (Björn Ottosson), for TOK-09: the three-stop ramp is interpolated
 * perceptually and handed to the backend as 17 sRGB stops. */
static double toLin(double c) { return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4); }
static double toGam(double c) { return c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055; }

static void
rgbToLab(NSColor *c, double lab[3])
{
  CGFloat r, g, b, a;
  double l, m, s;

  [[c colorUsingColorSpaceName: NSCalibratedRGBColorSpace]
    getRed: &r green: &g blue: &b alpha: &a];
  r = toLin(r); g = toLin(g); b = toLin(b);
  l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  lab[0] = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
  lab[1] = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
  lab[2] = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
}

static NSColor *
labToRgb(const double lab[3])
{
  double l = lab[0] + 0.3963377774 * lab[1] + 0.2158037573 * lab[2];
  double m = lab[0] - 0.1055613458 * lab[1] - 0.0638541728 * lab[2];
  double s = lab[0] - 0.0894841775 * lab[1] - 1.2914855480 * lab[2];
  double r, g, b;

  l = l * l * l; m = m * m * m; s = s * s * s;
  r = +4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s;
  g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s;
  b = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s;
  return [NSColor colorWithCalibratedRed: MIN(1, MAX(0, toGam(r)))
                                   green: MIN(1, MAX(0, toGam(g)))
                                    blue: MIN(1, MAX(0, toGam(b)))
                                   alpha: 1.0];
}

static NSColor *
labMix(NSColor *a, NSColor *b, double t)
{
  double la[3], lb[3], o[3];
  int i;

  rgbToLab(a, la);
  rgbToLab(b, lb);
  for (i = 0; i < 3; i++)
    o[i] = la[i] + (lb[i] - la[i]) * t;
  return labToRgb(o);
}

static NSString *
stateKey(CromaticaSurfaceState s)
{
  switch (s)
    {
      case CromaticaHover:    return @"hover";
      case CromaticaPressed:  return @"pressed";
      case CromaticaSelected: return @"selected";
      case CromaticaDisabled: return @"disabled";
      case CromaticaInactive: return @"inactive";
      default:                return @"normal";
    }
}

/* ---- geometry -------------------------------------------------------- */

static const CGFloat K = 0.5522847498;

@implementation CromaticaPainter

+ (NSBezierPath *) silhouetteInRect: (NSRect)r flipped: (BOOL)flipped
{
  return [self silhouetteInRect: r flipped: flipped offset: 0];
}

/* The silhouette of a rect inset by `d` from the drawn one, as an offset
 * of it: the small corners keep their centres, so their radius is the
 * small radius less d. A focus ring stroked on it stays outside the
 * fill's small corners (a plain silhouette of the inset rect keeps
 * 2.2 pt there and lets the fill's corner show past the ring). */
+ (NSBezierPath *) silhouetteInRect: (NSRect)r flipped: (BOOL)flipped offset: (CGFloat)d
{
  CGFloat W = NSWidth(r), H = NSHeight(r);
  CGFloat x0 = NSMinX(r), y0 = NSMinY(r);
  CGFloat tlx, tly, brx, bry, s;
  NSBezierPath *p = [NSBezierPath bezierPath];

  if (W <= 0 || H <= 0)
    return p;
  if (H < 20)
    {
      /* GEO-02: compact, four equal circular corners. */
      s = MIN(2.6, MIN(W / 4, H / 4));
      tlx = tly = brx = bry = s;
    }
  else
    {
      tlx = MIN(0.62 * H, 0.30 * W);
      tly = MIN(0.56 * H, 0.45 * W);
      brx = MIN(0.50 * H, 0.30 * W);
      bry = MIN(0.48 * H, 0.45 * W);
      s = MIN(2.2, MIN(W / 4, H / 4));
    }
  if (d > 0)
    s = MAX(0.0, MIN(s, 2.2 + 2 * d) - d);

  /* Points are given top-left-origin (y down) and mapped once (GEO). */
#define PT(X, Y) NSMakePoint(x0 + (X), flipped ? y0 + (Y) : y0 + H - (Y))
  [p moveToPoint: PT(tlx, 0)];
  [p lineToPoint: PT(W - s, 0)];
  [p curveToPoint: PT(W, s)
    controlPoint1: PT(W - s + K * s, 0)
    controlPoint2: PT(W, s - K * s)];
  [p lineToPoint: PT(W, H - bry)];
  [p curveToPoint: PT(W - brx, H)
    controlPoint1: PT(W, H - bry + K * bry)
    controlPoint2: PT(W - brx + K * brx, H)];
  [p lineToPoint: PT(s, H)];
  [p curveToPoint: PT(0, H - s)
    controlPoint1: PT(s - K * s, H)
    controlPoint2: PT(0, H - s + K * s)];
  [p lineToPoint: PT(0, tly)];
  [p curveToPoint: PT(tlx, 0)
    controlPoint1: PT(0, tly - K * tly)
    controlPoint2: PT(tlx - K * tlx, 0)];
  [p closePath];
#undef PT
  return p;
}

- (id) initWithBundle: (NSBundle *)bundle
{
  if ((self = [super init]) != nil)
    {
      NSString *name = CromaticaIsHighContrast()
        ? (CromaticaIsDark() ? @"CromaticaStates-hc-dark" : @"CromaticaStates-hc")
        : (CromaticaIsDark() ? @"CromaticaStates-dark"
           : (CromaticaAccessibleLabels() ? @"CromaticaStates-a11y" : @"CromaticaStates"));
      NSString *path = [bundle pathForResource: name ofType: @"plist"];

      _states = RETAIN(path ? [NSDictionary dictionaryWithContentsOfFile: path] : nil);
      if (_states == nil)
        NSLog(@"Cromatica: CromaticaStates.plist missing; surfaces fall back to ivory flat");
      _ramps = [NSMutableDictionary new];
    }
  return self;
}

- (void) dealloc
{
  RELEASE(_states);
  RELEASE(_ramps);
  [super dealloc];
}

- (NSDictionary *) stopsForFamily: (NSString *)family state: (CromaticaSurfaceState)state
{
  NSDictionary *f = [_states objectForKey: family];

  if (f == nil)
    f = [_states objectForKey: @"ivory"];
  return [f objectForKey: stateKey(state)];
}

/* TOK-05 ramp: top at 0, mid at 0.55, bottom at 1, OKLab-interpolated
 * into 17 stops (TOK-09). Cached per family and state (SUR-04). */
- (NSGradient *) rampForFamily: (NSString *)family state: (CromaticaSurfaceState)state
{
  NSString *key = [NSString stringWithFormat: @"%@/%@", family, stateKey(state)];
  NSGradient *g = [_ramps objectForKey: key];

  if (g == nil)
    {
      CRO_PERF_BEGIN("GradientBuild", "%s", [key UTF8String]);
      NSDictionary *st = [self stopsForFamily: family state: state];
      NSColor *top = CromaticaColorFromHex([st objectForKey: @"top"]);
      NSColor *mid = CromaticaColorFromHex([st objectForKey: @"mid"]);
      NSColor *bot = CromaticaColorFromHex([st objectForKey: @"bottom"]);
      NSMutableArray *colors = [NSMutableArray array];
      CGFloat locs[17];
      int i;

      if (top == nil || mid == nil || bot == nil)
        {
          CRO_PERF_END("GradientBuild");
          return nil;
        }
      for (i = 0; i < 17; i++)
        {
          double t = i / 16.0;
          locs[i] = t;
          if (t <= 0.55)
            [colors addObject: labMix(top, mid, t / 0.55)];
          else
            [colors addObject: labMix(mid, bot, (t - 0.55) / 0.45)];
        }
      g = AUTORELEASE([[NSGradient alloc] initWithColors: colors
                                             atLocations: locs
                                              colorSpace: nil]);
      [_ramps setObject: g forKey: key];
      CRO_PERF_END("GradientBuild");
    }
  return g;
}

- (NSColor *) labelColorForFamily: (NSString *)family state: (CromaticaSurfaceState)state
{
  return CromaticaColorFromHex([[self stopsForFamily: family state: state] objectForKey: @"label"]);
}

/* A 1 pt band along the top (down = YES: the band inside the upper edge)
 * or bottom of the silhouette, filled with c, clipped to the silhouette. */
/* The junction region being painted (paintFamily:...clip:), or nil.
 * GNUstep's cairo backend widens a curved clip to its bounding box when
 * the graphics state is saved, so the region is clipped again after
 * every save below, and the ramp is drawn without NSGradient's own save. */
static NSBezierPath *croRegionClip = nil;

static void
croClipRegion(void)
{
  if (croRegionClip != nil)
    [croRegionClip addClip];
}

static void
fillEdgeBand(NSBezierPath *shape, NSRect r, BOOL flipped, BOOL top, NSColor *c)
{
  NSBezierPath *band = [NSBezierPath bezierPath];
  NSBezierPath *moved = [shape copy];
  NSAffineTransform *t = [NSAffineTransform transform];
  /* Move the copy 1 pt into the shape: down for the top band, up for the
   * bottom band (visually), whatever the coordinate flip. */
  CGFloat dy = top ? 1.0 : -1.0;

  if (!flipped)
    dy = -dy;
  [t translateXBy: 0 yBy: dy];
  [moved transformUsingAffineTransform: t];
  [band appendBezierPath: shape];
  [band appendBezierPath: moved];
  [band setWindingRule: NSEvenOddWindingRule];
  RELEASE(moved);

  [NSGraphicsContext saveGraphicsState];
  croClipRegion();
  [shape addClip];
  [c set];
  [band fill];
  [NSGraphicsContext restoreGraphicsState];
}

- (void) paintFamily: (NSString *)family
               state: (CromaticaSurfaceState)state
              inRect: (NSRect)r
             flipped: (BOOL)flipped
           pressable: (BOOL)pressable
{
  CRO_PERF_BEGIN("PaintSurface", "%s/%d %.0fx%.0f", [family UTF8String], (int)state,
                 (double)r.size.width, (double)r.size.height);
  [self _paintFamily: family state: state inRect: r flipped: flipped pressable: pressable recessed: NO shape: nil];
  CRO_PERF_END("PaintSurface");
}

- (void) paintFamily: (NSString *)family
               state: (CromaticaSurfaceState)state
              inRect: (NSRect)r
             flipped: (BOOL)flipped
           pressable: (BOOL)pressable
                clip: (NSBezierPath *)clip
{
  CRO_PERF_BEGIN("PaintSurface", "region %s/%d %.0fx%.0f", [family UTF8String], (int)state,
                 (double)r.size.width, (double)r.size.height);
  croRegionClip = clip;
  [self _paintFamily: family state: state inRect: r flipped: flipped pressable: pressable recessed: NO shape: nil];
  croRegionClip = nil;
  CRO_PERF_END("PaintSurface");
}

- (void) paintPlaneFamily: (NSString *)family
                    state: (CromaticaSurfaceState)state
                   inPath: (NSBezierPath *)path
                     rect: (NSRect)r
                  flipped: (BOOL)flipped
{
  CRO_PERF_BEGIN("PaintSurface", "plane %s/%d %.0fx%.0f", [family UTF8String], (int)state,
                 (double)r.size.width, (double)r.size.height);
  [self _paintFamily: family state: state inRect: r flipped: flipped pressable: NO recessed: NO shape: path];
  CRO_PERF_END("PaintSurface");
}

- (void) paintRecessedPlaneFamily: (NSString *)family
                           inPath: (NSBezierPath *)path
                             rect: (NSRect)r
                          flipped: (BOOL)flipped
{
  CRO_PERF_BEGIN("PaintSurface", "recessed %s %.0fx%.0f", [family UTF8String],
                 (double)r.size.width, (double)r.size.height);
  [self _paintFamily: family state: CromaticaPressed inRect: r flipped: flipped
           pressable: NO recessed: YES shape: path];
  CRO_PERF_END("PaintSurface");
}

- (void) _paintFamily: (NSString *)family
                state: (CromaticaSurfaceState)state
               inRect: (NSRect)r
              flipped: (BOOL)flipped
            pressable: (BOOL)pressable
             recessed: (BOOL)recessed
                shape: (NSBezierPath *)given
{
  BOOL ivory = [family isEqualToString: @"ivory"];
  BOOL pressed = (state == CromaticaPressed);
  BOOL quiet = (state == CromaticaDisabled || state == CromaticaInactive);
  NSBezierPath *shape;
  NSGradient *ramp = [self rampForFamily: family state: state];
  NSDictionary *st = [self stopsForFamily: family state: state];
  NSColor *mid = CromaticaColorFromHex([st objectForKey: @"mid"]);

  if (pressable)
    {
      /* Leave room for the drop shadow below (TOK-07c: blur 2.8, dy 1.7). */
      r.size.height -= 2.0;
      if (!flipped)
        r.origin.y += 2.0;
    }
  shape = given ? given : [CromaticaPainter silhouetteInRect: r flipped: flipped];

  /* TOK-13 items 1-2: a flat mid fill (the hc states are flat), no
     bands, shadow or occlusion, and a 1.5 pt border in ink (light) or
     white (dark), drawn inside the shape. */
  if (CromaticaIsHighContrast())
    {
      [NSGraphicsContext saveGraphicsState];
      croClipRegion();
      [(mid ? mid : [NSColor controlColor]) set];
      [shape fill];
      [NSGraphicsContext restoreGraphicsState];
      [NSGraphicsContext saveGraphicsState];
      croClipRegion();
      [shape addClip];
      [(CromaticaIsDark() ? [NSColor whiteColor]
                          : [NSColor colorWithCalibratedRed: 23/255.0 green: 44/255.0 blue: 48/255.0 alpha: 1.0]) set];
      [shape setLineWidth: 3.0];      /* clipped: 1.5 pt shows inside */
      [shape stroke];
      [shape setLineWidth: 1.0];
      [NSGraphicsContext restoreGraphicsState];
      return;
    }

  /* 1. Drop shadow (pressable only), TOK-07c. */
  if (pressable && mid != nil)
    {
      NSShadow *sh = AUTORELEASE([NSShadow new]);
      CGFloat alpha = pressed ? 0.19 : (quiet ? 0.14 : 0.32);

      [NSGraphicsContext saveGraphicsState];
      croClipRegion();
      [sh setShadowColor: CromaticaIsDark()
        ? [NSColor colorWithCalibratedWhite: 0.0 alpha: MIN(1.0, alpha * 1.6)]
        : [NSColor colorWithCalibratedRed: 59/255.0 green: 48/255.0 blue: 36/255.0 alpha: alpha]];
      [sh setShadowBlurRadius: 2.8];
      [sh setShadowOffset: NSMakeSize(0, pressed ? -0.77 : -1.7)];
      [sh set];
      [mid set];
      [shape fill];
      [NSGraphicsContext restoreGraphicsState];
    }

  /* 2. Fill: the vertical three-stop ramp, top to bottom. */
  if (ramp != nil && croRegionClip != nil
      && [ramp respondsToSelector: @selector(_drawInRect:angle:)])
    {
      [NSGraphicsContext saveGraphicsState];
      croClipRegion();
      [shape addClip];
      [ramp _drawInRect: [shape bounds] angle: flipped ? 90 : -90];
      [NSGraphicsContext restoreGraphicsState];
    }
  else if (ramp != nil)
    [ramp drawInBezierPath: shape angle: flipped ? 90 : -90];
  else
    {
      [NSGraphicsContext saveGraphicsState];
      croClipRegion();
      [[NSColor controlColor] set];
      [shape fill];
      [NSGraphicsContext restoreGraphicsState];
    }

  /* 3. Inset top light, TOK-07a (not pressed, disabled or inactive). */
  if (!pressed && !quiet)
    fillEdgeBand(shape, r, flipped, YES,
                 [NSColor colorWithCalibratedRed: 1.0 green: 246/255.0 blue: 226/255.0
                                           alpha: ivory ? 0.70 : 0.26]);

  /* 4. Pressed occlusion, TOK-07d: an inner shadow from the top edge. */
  if (pressed && (pressable || recessed))
    {
      NSDictionary *nst = [self stopsForFamily: family state: CromaticaNormal];
      NSColor *face = CromaticaColorFromHex([nst objectForKey: @"mid"]);
      NSDictionary *fam = [_states objectForKey: family];
      NSColor *shade = CromaticaColorFromHex([[fam objectForKey: @"pressed"] objectForKey: @"top"]);
      NSColor *occ = (face && shade) ? labMix(face, shade, 0.8) : [NSColor blackColor];
      NSShadow *sh = AUTORELEASE([NSShadow new]);
      NSBezierPath *outside = [NSBezierPath bezierPathWithRect: NSInsetRect(r, -12, -12)];

      [outside appendBezierPath: shape];
      [outside setWindingRule: NSEvenOddWindingRule];
      [NSGraphicsContext saveGraphicsState];
      croClipRegion();
      [shape addClip];
      [sh setShadowColor: [occ colorWithAlphaComponent: 0.55]];
      [sh setShadowBlurRadius: 2.4];
      [sh setShadowOffset: NSMakeSize(0, -1.1)];
      [sh set];
      [[NSColor blackColor] set];
      [outside fill];
      [NSGraphicsContext restoreGraphicsState];
    }

  /* 5. Inset bottom shade, TOK-07b. */
  fillEdgeBand(shape, r, flipped, NO,
               [NSColor colorWithCalibratedWhite: 0.0
                                           alpha: (pressed || quiet) ? 0.06 : (ivory ? 0.10 : 0.18)]);
}

@end

#if defined(CROMATICA_SIGNPOSTS)
os_log_t
CromaticaPerfLog(void)
{
  static os_log_t log = NULL;
  if (log == NULL)
    log = os_log_create("org.gnustep.themes.cromatica", OS_LOG_CATEGORY_POINTS_OF_INTEREST);
  return log;
}
#endif
