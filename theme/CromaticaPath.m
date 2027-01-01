/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaPath: the CMP-09 path bar with the CMP-41 collapse, drawn for
 * NSPathControl (standard and navigation-bar styles; the pop-up style
 * stays stock).
 *
 * libs-gui lays a path control's component cells out at equal widths and
 * hit-tests its mouse-down in window coordinates against the control's
 * frame (NSPathControl.m -mouseDown:). The theme replaces both while
 * Cromatica is active, restoring them on -deactivate:
 *   - NSPathCell -drawInteriorWithFrame:inView: draws one junction group
 *     (CMP-06): one silhouette, a region per segment cut by GEO-03 seams,
 *     place segments in their place family, other folders ivory, the
 *     current segment 500 weight, a 16 pt place glyph on the first;
 *   - -rectOfPathComponentCell:..., -pathComponentCellAtPoint:... use the
 *     measured widths and the drawn seams (HIT-01);
 *   - NSPathControl -mouseDown: tracks the press in view coordinates and
 *     sends the action on release over the same segment. The current
 *     segment does nothing (CMP-09).
 *
 * Collapse (CMP-41): when more than 4 segments show, keep the first,
 * every place and the last two; each run of hidden segments becomes one
 * "…" segment standing for the deepest hidden folder. Under the home
 * folder the bar starts at Home (the folders above it are hidden, not
 * collapsed): a theme decision, recorded in the spec map. */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import <objc/runtime.h>
#import "CromaticaPainter.h"
#import "CromaticaPlaces.h"
#import "CromaticaHook.h"

extern BOOL CromaticaIsHighContrast(void);
extern CGFloat CromaticaSeamX(CGFloat m, CGFloat H, CGFloat y);

@interface GSTheme (CromaticaPathPainter)
- (CromaticaPainter *) painter;
@end

@interface NSPathCell (CromaticaPrivate)
- (void) _setClickedPathComponentCell: (NSPathComponentCell *)c;
@end

/* One drawn segment. Lives only for the call that builds it, so its
 * object references are not retained (the cell array and the
 * autorelease pool keep them). */
@interface CroPathSeg : NSObject
{
@public
  NSPathComponentCell *cell;
  NSString *label, *family, *glyph;
  BOOL place, ellipsis, current;
  CGFloat x, w, textW, minW, fullW;
}
@end
@implementation CroPathSeg
@end

typedef struct { NSRect group; CGFloat H, pad, a, fontSize; } CroPathGeom;

static NSColor *
PCOL(NSString *key)
{
  NSColor *c = [[[GSTheme theme] colors] colorWithKey: key];
  return c ? c : [NSColor magentaColor];
}

static NSColor *
PINK(CGFloat alpha)
{
  return [PCOL(@"croInk") colorWithAlphaComponent: alpha];
}

/* ---- ART-02 glyphs ------------------------------------------------------ */

/* A minimal SVG path reader (M L H V C Z, absolute and relative, implicit
 * repeats) for the ART-02 strings, in the 16 x 16 viewBox (y down). */
static NSBezierPath *
croSVGPath(const char *d)
{
  NSBezierPath *p = [NSBezierPath bezierPath];
  char cmd = 0;
  CGFloat cx = 0, cy = 0, sx = 0, sy = 0;
  const char *s = d;

  while (*s)
    {
      double v[6];
      int need, k;
      BOOL rel;

      while (*s == ' ' || *s == ',')
        s++;
      if (*s == 0)
        break;
      if (strchr("MmLlHhVvCcZz", *s))
        cmd = *s++;
      else if (cmd == 'M')
        cmd = 'L';
      else if (cmd == 'm')
        cmd = 'l';
      if (cmd == 'Z' || cmd == 'z')
        {
          [p closePath];
          cx = sx; cy = sy;
          continue;
        }
      need = strchr("Cc", cmd) ? 6 : strchr("HhVv", cmd) ? 1 : 2;
      for (k = 0; k < need; k++)
        {
          char *end;
          while (*s == ' ' || *s == ',')
            s++;
          v[k] = strtod(s, &end);
          if (end == s)
            return p;   /* malformed: stop with what we have */
          s = end;
        }
      rel = (cmd >= 'a');
      switch (cmd)
        {
        case 'M': case 'm':
          cx = (rel ? cx : 0) + v[0]; cy = (rel ? cy : 0) + v[1];
          sx = cx; sy = cy;
          [p moveToPoint: NSMakePoint(cx, cy)];
          break;
        case 'L': case 'l':
          cx = (rel ? cx : 0) + v[0]; cy = (rel ? cy : 0) + v[1];
          [p lineToPoint: NSMakePoint(cx, cy)];
          break;
        case 'H': case 'h':
          cx = (rel ? cx : 0) + v[0];
          [p lineToPoint: NSMakePoint(cx, cy)];
          break;
        case 'V': case 'v':
          cy = (rel ? cy : 0) + v[0];
          [p lineToPoint: NSMakePoint(cx, cy)];
          break;
        case 'C': case 'c':
          {
            CGFloat ox = rel ? cx : 0, oy = rel ? cy : 0;
            [p curveToPoint: NSMakePoint(ox + v[4], oy + v[5])
              controlPoint1: NSMakePoint(ox + v[0], oy + v[1])
              controlPoint2: NSMakePoint(ox + v[2], oy + v[3])];
            cx = ox + v[4]; cy = oy + v[5];
          }
          break;
        }
    }
  return p;
}

static const char *
croGlyphPath(NSString *name)
{
  if ([name isEqualToString: @"home"])     return "M2.5 7.5 8 2.5l5.5 5M4 6.3v7.2h8V6.3";
  if ([name isEqualToString: @"doc"])      return "M4 1.8h5.4L12.5 5v9.2H4zM9.4 1.8V5h3.1";
  if ([name isEqualToString: @"download"]) return "M8 2.5v8M4.5 7 8 10.5 11.5 7M3 13.5h10";
  if ([name isEqualToString: @"image"])    return "M2.5 3h11v10h-11zM2.5 11l3.5-3.5 3 3 2-2 2.5 2.5";
  if ([name isEqualToString: @"trash"])    return "M3 4.5h10M6.5 4.5V3h3v1.5M4.5 4.5l.7 9h5.6l.7-9";
  if ([name isEqualToString: @"back"])     return "M10 3.5 5.5 8 10 12.5";
  if ([name isEqualToString: @"forward"])  return "M6 3.5 10.5 8 6 12.5";
  if ([name isEqualToString: @"sidebar"])  return "M2.5 3h11v10h-11zM6.5 3v10M3.8 5.5h1.4M3.8 7.5h1.4";
  if ([name isEqualToString: @"eye"])      return "M1.8 8C3.4 5.2 5.5 3.8 8 3.8s4.6 1.4 6.2 4.2C12.6 10.8 10.5 12.2 8 12.2S3.4 10.8 1.8 8zM8 6.4a1.6 1.6 0 1 0 .01 0";
  if ([name isEqualToString: @"drive"])    return "M2.5 9.5h11v3.5h-11zM3.5 9.5 5 3.5h6l1.5 6M11 11.3h.01";
  if ([name isEqualToString: @"desktop"])  return "M2 3h12v8H2zM6 14h4M8 11v3";
  if ([name isEqualToString: @"music"])    return "M5.6 12V3.6l7.8-1.6v8.4M5.6 12C5.6 12.9 4.9 13.6 4 13.6C3.1 13.6 2.4 12.9 2.4 12C2.4 11.1 3.1 10.4 4 10.4C4.9 10.4 5.6 11.1 5.6 12zM13.4 10.4C13.4 11.3 12.7 12 11.8 12C10.9 12 10.2 11.3 10.2 10.4C10.2 9.5 10.9 8.8 11.8 8.8C12.7 8.8 13.4 9.5 13.4 10.4z";
  if ([name isEqualToString: @"video"])    return "M2 4h9v8H2zM11 7l3.5-2v6L11 9";
  if ([name isEqualToString: @"pin"])      return "M4.5 2h7v12L8 11l-3.5 3z";
  if ([name isEqualToString: @"network"])  return "M2.5 2.5h11v4h-11zM2.5 9.5h11v4h-11zM5 4.5h.01M5 11.5h.01";
  if ([name isEqualToString: @"clock"])    return "M13.5 8C13.5 11 11 13.5 8 13.5C5 13.5 2.5 11 2.5 8C2.5 5 5 2.5 8 2.5C11 2.5 13.5 5 13.5 8zM8 5v3.2l2.2 1.4";
  if ([name isEqualToString: @"eject"])    return "M3.5 9.5 8 4l4.5 5.5zM3.5 12.5h9";
  return "M2 4h4.2l1.6 1.6H14V13H2z";   /* folder */
}

/* The 16 pt glyph with its viewBox centred at c, in view coordinates. */
static void
croDrawGlyph(NSString *name, NSPoint c, BOOL flipped, NSColor *colour)
{
  NSBezierPath *p = croSVGPath(croGlyphPath(name));
  NSAffineTransform *t = [NSAffineTransform transform];

  [t translateXBy: c.x - 8 yBy: flipped ? c.y - 8 : c.y + 8];
  if (!flipped)
    [t scaleXBy: 1 yBy: -1];
  p = [t transformBezierPath: p];
  [p setLineWidth: 1.5];
  [p setLineCapStyle: NSRoundLineCapStyle];
  [p setLineJoinStyle: NSRoundLineJoinStyle];
  [colour setStroke];
  [p stroke];
}

void
CromaticaDrawGlyph(NSString *name, NSPoint c, BOOL flipped, NSColor *colour)
{
  croDrawGlyph(name, c, flipped, colour);
}

/* ---- places (PLC, §16) -------------------------------------------------- */

static NSString *
croPlaceFamily(NSString *path, NSString **label, NSString **glyph)
{
  NSString *home = [NSHomeDirectory() stringByStandardizingPath];
  unsigned i;

  path = [path stringByStandardizingPath];
  /* the user folders follow user-dirs.dirs (renamed or translated);
     the label is the folder's own name */
  {
    static NSString *const keys[][3] = {
      { @"DOCUMENTS", @"olive", @"doc" },
      { @"DOWNLOAD", @"aubergine", @"download" },
      { @"PICTURES", @"saffron", @"image" },
    };
    for (i = 0; i < sizeof(keys) / sizeof(keys[0]); i++)
      {
        NSString *u = CromaticaUserDir(keys[i][0]);
        if (u != nil && ![u isEqualToString: home] && [path isEqualToString: u])
          {
            *label = [u lastPathComponent];
            *glyph = keys[i][2];
            return keys[i][1];
          }
      }
  }
  if ([path isEqualToString: home])
    {
      *label = @"Home";
      *glyph = @"home";
      return @"petrol";
    }
  if ([path isEqualToString: [home stringByAppendingPathComponent: @".local/share/Trash"]])
    {
      *label = @"Trash";
      *glyph = @"trash";
      return @"cinnabar";
    }
  return nil;
}

NSString *
CromaticaPlaceFamily(NSString *path, NSString **label, NSString **glyph)
{
  NSString *l = nil, *g = nil, *f = croPlaceFamily(path, &l, &g);

  if (label != NULL)
    *label = l;
  if (glyph != NULL)
    *glyph = g;
  return f;
}

static NSFont *
croPathFont(BOOL medium, CGFloat size)
{
  NSFont *f = [NSFont fontWithName: medium ? @"CromaticaSans-Medium" : @"CromaticaSans-Regular"
                              size: size];
  if (f == nil)
    f = medium ? [NSFont boldSystemFontOfSize: size] : [NSFont systemFontOfSize: size];
  return f;
}

/* The segments shown at a collapse level (see croPathLayout). */
static NSArray *
croCollapse(NSArray *all, int level)
{
  NSUInteger c = [all count], i, tail = level >= 2 ? 1 : 2;
  NSMutableArray *segs = [NSMutableArray arrayWithCapacity: c];
  CroPathSeg *run = nil;

  for (i = 0; i < c; i++)
    {
      CroPathSeg *s = [all objectAtIndex: i];
      BOOL keep = c <= 4 && level == 0;

      keep = keep || i == 0 || i + tail >= c || (level == 0 && s->place);
      if (keep)
        {
          if (run != nil)
            [segs addObject: run];
          run = nil;
          s->current = (i == c - 1);
          [segs addObject: s];
        }
      else
        {
          /* the run's segment stands for its deepest hidden folder */
          CroPathSeg *e = AUTORELEASE([CroPathSeg new]);
          e->cell = s->cell;
          e->label = @"\u2026";
          e->family = @"ivory";
          e->ellipsis = YES;
          run = e;
        }
    }
  if ([segs count] > 0 && ((CroPathSeg *)[segs objectAtIndex: 0])->glyph == nil)
    ((CroPathSeg *)[segs objectAtIndex: 0])->glyph = @"folder";
  return segs;
}

/* GEO-03 widths (label + 2 pad + 0.9a after a seam + 0.3a before one,
 * + 22 for the first segment's glyph), shrinking the widest folder label
 * (never below 3 letters and an ellipsis), then the current one, until
 * the group fits. Returns the total width. */
static CGFloat
croFit(NSArray *segs, CroPathGeom *g, CGFloat avail)
{
  NSUInteger n = [segs count], i;
  CGFloat total = 0;

  for (i = 0; i < n; i++)
    {
      CroPathSeg *s = [segs objectAtIndex: i];
      NSDictionary *attrs = [NSDictionary dictionaryWithObject: croPathFont(s->current, g->fontSize)
                                                        forKey: NSFontAttributeName];
      NSString *stub = [s->label length] > 3
        ? [[s->label substringToIndex: 3] stringByAppendingString: @"\u2026"] : s->label;

      s->textW = s->fullW = ceil([s->label sizeWithAttributes: attrs].width);
      s->minW = MIN(s->textW, ceil([stub sizeWithAttributes: attrs].width));
    }
  for (;;)
    {
      CroPathSeg *widest = nil;

      total = 0;
      for (i = 0; i < n; i++)
        {
          CroPathSeg *s = [segs objectAtIndex: i];
          s->w = ceil(s->textW + 2 * g->pad + (i > 0 ? 0.9 * g->a : 0)
                      + (i < n - 1 ? 0.3 * g->a : 0) + (i == 0 && s->glyph != nil ? 22 : 0));
          total += s->w;
          if (!s->current && s->textW > s->minW && (widest == nil || s->textW > widest->textW))
            widest = s;
        }
      if (total <= avail)
        break;
      if (widest == nil)
        {
          CroPathSeg *last = [segs lastObject];
          if (last->textW > last->minW)
            widest = last;
        }
      if (widest == nil)
        break;
      widest->textW = MAX(widest->minW, widest->textW - MAX(1, ceil(total - avail)));
    }
  return total;
}

/* The label cut to fit width with a trailing ellipsis (TYP: truncate at
 * the end; GNUstep's string drawing clips instead). */
static NSString *
croTruncate(NSString *label, NSDictionary *attrs, CGFloat width)
{
  NSUInteger lo = 0, hi;

  if ([label sizeWithAttributes: attrs].width <= width + 0.5)
    return label;
  hi = [label length];
  while (lo < hi)
    {
      NSUInteger mid = (lo + hi + 1) / 2;
      NSString *t = [[label substringToIndex: mid] stringByAppendingString: @"\u2026"];
      if ([t sizeWithAttributes: attrs].width <= width + 0.5)
        lo = mid;
      else
        hi = mid - 1;
    }
  return [[label substringToIndex: lo] stringByAppendingString: @"\u2026"];
}

/* ---- layout ------------------------------------------------------------- */

static NSArray *croPathLayout(NSPathCell *pc, NSRect frame, NSView *v, CroPathGeom *g);
static BOOL croPathOwned(NSPathCell *pc);

/* For the header's hit test: is p (in the control's coordinates) on a
 * drawn segment? The control is wider than its segments; the rest of it
 * belongs to the header, which drags the window. */
BOOL
CromaticaPathHitsSegment(NSPathControl *pcv, NSPoint p)
{
  CroPathGeom g;
  NSPathCell *pc = [pcv cell];

  if (![pc isKindOfClass: [NSPathCell class]] || !croPathOwned(pc))
    return YES;
  croPathLayout(pc, [pcv bounds], pcv, &g);
  return NSPointInRect(p, g.group);
}

static NSArray *
croPathLayout(NSPathCell *pc, NSRect frame, NSView *v, CroPathGeom *g)
{
  NSArray *cells = [pc pathComponentCells];
  NSUInteger n = [cells count], i, start = 0;
  NSMutableArray *all = [NSMutableArray arrayWithCapacity: n];
  NSArray *segs = nil;
  NSWindow *w = [v window];
  CGFloat H, total = 0, avail = NSWidth(frame);
  int level;

  for (i = 0; i < n; i++)
    {
      CroPathSeg *s = AUTORELEASE([CroPathSeg new]);
      NSString *path = [[[cells objectAtIndex: i] URL] path], *label = nil, *glyph = nil;
      NSString *fam = croPlaceFamily(path, &label, &glyph);

      s->cell = [cells objectAtIndex: i];
      s->place = fam != nil;
      s->family = fam ? fam : @"ivory";
      s->glyph = glyph;
      if (label == nil)
        label = ([path length] == 0 || [path isEqualToString: @"/"]) ? @"/" : [path lastPathComponent];
      s->label = label;
      /* Home and Trash are roots: the folders above them are hidden
         (Trash lives at ~/.local/share/Trash, which read as Home ›
         .local › share › Trash; found by the Files demo, 2026-12-22) */
      if (fam != nil && ([glyph isEqualToString: @"home"] || [glyph isEqualToString: @"trash"]))
        start = i;
      [all addObject: s];
    }
  if (start > 0)
    [all removeObjectsInRange: NSMakeRange(0, start)];

  H = MIN(34, NSHeight(frame));
  if (w != nil && NSWidth([w frame]) < 640)
    H = MIN(H, 30);
  g->H = H;
  g->a = MIN(0.40 * H, 18);
  g->pad = 14;
  g->fontSize = H >= 34 ? 15 : 14;

  /* CMP-41 at level 0; when even the shortest labels don't fit, level 1
   * keeps only the first and the last two, level 2 the first and last. */
  for (level = 0; ; level++)
    {
      segs = croCollapse(all, MIN(level, 2));
      /* level 4: the first place's glyph and the current folder, no
         ellipsis between; level 5: the current folder alone, cut with an
         ellipsis (a 72 pt path in the Files demo's 540 pt window) */
      if (level == 4 && [segs count] > 2 && ((CroPathSeg *)[segs objectAtIndex: 0])->place)
        segs = [NSArray arrayWithObjects: [segs objectAtIndex: 0], [segs lastObject], nil];
      else if (level == 5 && [segs count] > 1)
        {
          CroPathSeg *last = [segs lastObject];
          segs = [NSArray arrayWithObject: last];
          if (!last->place)
            last->glyph = nil;
        }
      n = [segs count];
      if (n == 0)
        break;
      /* level 3: the first place shows its glyph alone, before the
         current folder's name is cut (found by the Files demo at 800 pt,
         2026-12-22) */
      if (level >= 3 && level < 5 && n > 1 && ((CroPathSeg *)[segs objectAtIndex: 0])->glyph != nil)
        ((CroPathSeg *)[segs objectAtIndex: 0])->label = @"";
      total = croFit(segs, g, avail);
      /* collapse further rather than cut the current folder's name */
      if ((total <= avail && ((CroPathSeg *)[segs lastObject])->textW >= ((CroPathSeg *)[segs lastObject])->fullW)
          || level == 5)
        break;
    }
  if (n == 0)
    {
      g->group = NSMakeRect(NSMinX(frame), NSMidY(frame) - H / 2, 0, H);
      return segs;
    }
  {
    CGFloat x = NSMinX(frame);
    for (i = 0; i < n; i++)
      {
        CroPathSeg *s = [segs objectAtIndex: i];
        s->x = x;
        x += s->w;
      }
  }
  g->group = NSMakeRect(NSMinX(frame), floor(NSMidY(frame) - H / 2), MIN(total, avail), H);
  return segs;
}

/* A group point (y down, origin at the group's top left) in view
 * coordinates. Paths are built through this rather than transformed
 * afterwards: a transformed curve clipped wrongly under the cairo backend. */
static NSPoint
croGP(CroPathGeom *g, BOOL flipped, CGFloat x, CGFloat y)
{
  return NSMakePoint(NSMinX(g->group) + x,
                     flipped ? NSMinY(g->group) + y : NSMaxY(g->group) - y);
}

/* Region i bounded by seam i-1 and seam i, extended past the group so the
 * silhouette's shadow falls inside one region (as the triad's). */
/* Group x on a whole view pixel. */
static CGFloat
croPixel(CroPathGeom *g, CGFloat x)
{
  return round(NSMinX(g->group) + x) - NSMinX(g->group);
}

static NSBezierPath *
croRegionPath(NSArray *segs, NSUInteger i, CroPathGeom *g, BOOL fl)
{
  NSUInteger n = [segs count];
  CroPathSeg *s = [segs objectAtIndex: i];
  CGFloat H = g->H, a = g->a, left = s->x - NSMinX(g->group), m = left + s->w;
  NSBezierPath *p = [NSBezierPath bezierPath];
#define GP(X, Y) croGP(g, fl, (X), (Y))
  if (i == 0)
    [p moveToPoint: GP(-8, -6)];
  else
    {
      [p moveToPoint: GP(left + a, -6)];
      [p lineToPoint: GP(left + a, 0)];
    }
  if (i == n - 1)
    {
      [p lineToPoint: GP(m + 8, -6)];
      [p lineToPoint: GP(m + 8, H + 6)];
    }
  else
    {
      [p lineToPoint: GP(m + a, -6)];
      [p lineToPoint: GP(m + a, 0)];
      [p curveToPoint: GP(m - a, H) controlPoint1: GP(m + a, 0.33 * H) controlPoint2: GP(m - a, 0.67 * H)];
      /* below the group (the shadow) neighbours meet on a whole pixel, so
         their anti-aliased edges don't show as a light tick */
      [p lineToPoint: GP(croPixel(g, m - a), H)];
      [p lineToPoint: GP(croPixel(g, m - a), H + 6)];
    }
  if (i == 0)
    [p lineToPoint: GP(-8, H + 6)];
  else
    {
      [p lineToPoint: GP(croPixel(g, left - a), H + 6)];
      [p lineToPoint: GP(croPixel(g, left - a), H)];
      [p lineToPoint: GP(left - a, H)];
      [p curveToPoint: GP(left + a, 0) controlPoint1: GP(left - a, 0.67 * H) controlPoint2: GP(left + a, 0.33 * H)];
    }
  [p closePath];
  return p;
}

static NSBezierPath *
croSeamPath(CroPathSeg *s, CroPathGeom *g, BOOL fl)
{
  CGFloat m = s->x + s->w - NSMinX(g->group), a = g->a, H = g->H;
  NSBezierPath *p = [NSBezierPath bezierPath];

  [p moveToPoint: GP(m + a, 0)];
  [p curveToPoint: GP(m - a, H) controlPoint1: GP(m + a, 0.33 * H) controlPoint2: GP(m - a, 0.67 * H)];
  return p;
}
#undef GP

/* The segment under a view point, by the drawn seams; NSNotFound outside. */
static NSUInteger
croPathHit(NSArray *segs, CroPathGeom *g, NSPoint p, BOOL flipped)
{
  NSUInteger n = [segs count], i;
  CGFloat xd = p.x - NSMinX(g->group);
  CGFloat yd = flipped ? p.y - NSMinY(g->group) : NSMaxY(g->group) - p.y;

  if (n == 0 || xd < 0 || xd > NSWidth(g->group) || yd < 0 || yd > g->H)
    return NSNotFound;
  for (i = 0; i + 1 < n; i++)
    {
      CroPathSeg *s = [segs objectAtIndex: i];
      if (xd < CromaticaSeamX(s->x + s->w - NSMinX(g->group), g->H, yd))
        return i;
    }
  return n - 1;
}

/* ---- drawing ------------------------------------------------------------ */

static char croPathPressedKey;

static NSInteger
croPathPressed(NSView *v)
{
  NSNumber *n = objc_getAssociatedObject(v, &croPathPressedKey);
  return n ? [n integerValue] : -1;
}

/* Hover and keyboard focus (CMP-09): the segment under the pointer and
 * the one Left/Right moves to, per control. */
static char croPathHoverKey, croPathFocusKey, croPathTagsKey, croPathTrackedKey, croPathVisibleKey;

static NSInteger
croPathIndex(NSView *v, const void *key)
{
  NSNumber *n = objc_getAssociatedObject(v, key);
  return n ? [n integerValue] : -1;
}

static void
croPathSetIndex(NSView *v, const void *key, NSInteger i)
{
  objc_setAssociatedObject(v, key, i < 0 ? nil : [NSNumber numberWithInteger: i],
                           OBJC_ASSOCIATION_RETAIN);
}

/* ST-06: the ring shows only when focus arrived by keyboard (Tab, or a
 * key pressed in the control) and the window is key. */
static BOOL
croPathHasFocus(NSView *v)
{
  return [[v window] isKeyWindow] && [[v window] firstResponder] == v
    && objc_getAssociatedObject(v, &croPathVisibleKey) != nil;
}

static void
croPathSetVisible(NSView *v, BOOL yes)
{
  objc_setAssociatedObject(v, &croPathVisibleKey, yes ? @YES : nil, OBJC_ASSOCIATION_RETAIN);
}

#define CroPathTagBase 0x43500000   /* "CP": our tracking rects' userData */

/* One tracking rect per segment (except the current one, which does
 * nothing), rebuilt when the layout changes. */
static void
croPathTrack(NSView *v, NSArray *segs, CroPathGeom *g)
{
  NSMutableString *sig = [NSMutableString stringWithFormat: @"%@", NSStringFromRect([v frame])];
  NSArray *old;
  NSMutableArray *tags;
  NSUInteger i, n = [segs count];

  if ([v window] == nil)
    return;
  for (i = 0; i < n; i++)
    [sig appendFormat: @"|%.1f,%.1f", ((CroPathSeg *)[segs objectAtIndex: i])->x,
         ((CroPathSeg *)[segs objectAtIndex: i])->w];
  if ([sig isEqualToString: objc_getAssociatedObject(v, &croPathTrackedKey)])
    return;
  old = objc_getAssociatedObject(v, &croPathTagsKey);
  for (NSNumber *t in old)
    [v removeTrackingRect: [t integerValue]];
  tags = [NSMutableArray array];
  for (i = 0; i + 1 < n; i++)
    {
      CroPathSeg *s = [segs objectAtIndex: i];
      NSRect r = NSMakeRect(s->x, NSMinY(g->group), s->w, g->H);
      [tags addObject: [NSNumber numberWithInteger:
        [v addTrackingRect: r owner: v userData: (void *)(intptr_t)(CroPathTagBase + i) assumeInside: NO]]];
    }
  objc_setAssociatedObject(v, &croPathTagsKey, tags, OBJC_ASSOCIATION_RETAIN);
  objc_setAssociatedObject(v, &croPathTrackedKey, sig, OBJC_ASSOCIATION_RETAIN);
  croPathSetIndex(v, &croPathHoverKey, -1);
}

static void
croPathDraw(NSPathCell *pc, NSRect frame, NSView *v)
{
  CroPathGeom g;
  NSArray *segs = croPathLayout(pc, frame, v, &g);
  NSUInteger n = [segs count], i;
  CromaticaPainter *painter = [(id)[GSTheme theme] painter];
  BOOL fl = [v isFlipped], enabled = [pc isEnabled], hc = CromaticaIsHighContrast();
  NSInteger pressed = croPathPressed(v);
  NSBezierPath *sil;

  NSInteger hover = croPathIndex(v, &croPathHoverKey);
  NSInteger focus = croPathHasFocus(v) ? croPathIndex(v, &croPathFocusKey) : -1;

  if (n == 0 || painter == nil)
    return;
  if ([v isKindOfClass: [NSPathControl class]])
    croPathTrack(v, segs, &g);
  if (focus >= (NSInteger)n - 1 || (croPathHasFocus(v) && focus < 0))
    focus = (NSInteger)n - 2;                 /* the deepest clickable one */
  /* the painted surface: the group less the 2 pt the painter keeps for
     its shadow, so seams and the focus ring stop where the fill does (no
     1 px tick below a seam) */
  {
    NSRect painted = g.group;
    painted.size.height -= 2.0;
    if (!fl)
      painted.origin.y += 2.0;
    sil = [CromaticaPainter silhouetteInRect: painted flipped: fl];
  }

  [NSGraphicsContext saveGraphicsState];
  NSRectClip(NSInsetRect(frame, 0, -4));
  for (i = 0; i < n; i++)
    {
      CroPathSeg *s = [segs objectAtIndex: i];
      CromaticaSurfaceState st = !enabled ? CromaticaDisabled
                               : ((NSInteger)i == pressed ? CromaticaPressed
                                  : (NSInteger)i == hover && pressed < 0 ? CromaticaHover : CromaticaNormal);

      [painter paintFamily: s->family state: st inRect: g.group flipped: fl pressable: YES
                      clip: croRegionPath(segs, i, &g, fl)];
    }

  /* seams: an ink line between ivory regions (TOK-07m); a light edge
   * plus shadow on a coloured one (TOK-07k/l) */
  [NSGraphicsContext saveGraphicsState];
  [sil addClip];
  for (i = 0; i + 1 < n; i++)
    {
      CroPathSeg *s = [segs objectAtIndex: i], *t = [segs objectAtIndex: i + 1];
      NSBezierPath *seam = croSeamPath(s, &g, fl);
      BOOL coloured = ![s->family isEqualToString: @"ivory"] || ![t->family isEqualToString: @"ivory"];

      [seam setLineWidth: 1];
      if (coloured && !hc && enabled)
        {
          /* light on the coloured side */
          NSAffineTransform *nudge = [NSAffineTransform transform];
          BOOL rightColoured = ![t->family isEqualToString: @"ivory"];
          [nudge translateXBy: rightColoured ? 0.6 : -0.6 yBy: 0];
          [[NSColor colorWithCalibratedRed: 1.0 green: 246 / 255.0 blue: 226 / 255.0 alpha: 0.35] setStroke];
          [[nudge transformBezierPath: seam] stroke];
          [PINK(0.20) setStroke];
        }
      else
        [PINK(hc ? 1.0 : 0.16) setStroke];
      [seam stroke];
    }
  [NSGraphicsContext restoreGraphicsState];

  /* labels and the first segment's place glyph */
  for (i = 0; i < n; i++)
    {
      CroPathSeg *s = [segs objectAtIndex: i];
      CromaticaSurfaceState st = !enabled ? CromaticaDisabled
                               : ((NSInteger)i == pressed ? CromaticaPressed : CromaticaNormal);
      BOOL ivory = [s->family isEqualToString: @"ivory"];
      NSColor *colour = ivory ? PINK(enabled ? 1.0 : 0.40)
                              : [painter labelColorForFamily: s->family state: st];
      NSMutableParagraphStyle *ps = AUTORELEASE([[NSParagraphStyle defaultParagraphStyle] mutableCopy]);
      NSFont *font = croPathFont(s->current, g.fontSize);
      NSDictionary *attrs;
      CGFloat tx = s->x + g.pad + (i > 0 ? 0.9 * g.a : 0), th;
      NSRect r;

      if (i == 0 && s->glyph != nil)
        {
          /* a glyph with no label sits in the middle of its region */
          CGFloat gx = [s->label length] ? tx + 8
            : s->x + (s->w - (i + 1 < n ? 0.3 * g.a : 0)) / 2;
          croDrawGlyph(s->glyph, NSMakePoint(gx, NSMidY(g.group) + (fl ? -1 : 1)), fl,
                       ivory ? PINK(enabled ? (hc ? 1.0 : 0.74) : 0.36) : colour);
          tx += 22;
        }
      [ps setLineBreakMode: NSLineBreakByTruncatingTail];
      attrs = [NSDictionary dictionaryWithObjectsAndKeys:
                 font, NSFontAttributeName, colour, NSForegroundColorAttributeName,
                 ps, NSParagraphStyleAttributeName, nil];
      th = [s->label sizeWithAttributes: attrs].height;
      /* optical centre: the satin surface keeps 2 pt below for its shadow */
      r = NSMakeRect(tx, NSMidY(g.group) - th / 2 + (fl ? -1 : 1), s->textW, th);
      [croTruncate(s->label, attrs, s->textW) drawInRect: r withAttributes: attrs];
    }

  /* ST-06 on the focused segment: a 2 pt ring just inside its region
   * (TOK-13: 3 pt) */
  if (enabled && focus >= 0 && focus < (NSInteger)n)
    {
      NSBezierPath *reg = croRegionPath(segs, focus, &g, fl);
      [NSGraphicsContext saveGraphicsState];
      [reg addClip];
      [sil addClip];
      CroPathSeg *fs = [segs objectAtIndex: focus];
      /* ST-06: on a coloured region the 2 pt inset ring is #FFFDF6
         (TOK-04.focusOnColour); on an ivory one, where that wouldn't
         show, the focus colour; TOK-13 keeps its own */
      if (![fs->family isEqualToString: @"ivory"] && !hc)
        [[NSColor colorWithCalibratedRed: 1.0 green: 253 / 255.0 blue: 246 / 255.0 alpha: 1.0] setStroke];
      else
        [[[[GSTheme theme] colors] colorWithKey: @"croFocus"] ?: [NSColor keyboardFocusIndicatorColor] setStroke];
      [reg setLineWidth: hc ? 6 : 4];
      [reg stroke];
      [sil setLineWidth: hc ? 6 : 4];
      [sil stroke];
      [NSGraphicsContext restoreGraphicsState];
    }
  [NSGraphicsContext restoreGraphicsState];
}

/* ---- the swizzled methods ----------------------------------------------- */

static IMP stockPathInterior = NULL, stockPathRect = NULL, stockPathAtPoint = NULL,
           stockPathMouseDown = NULL;
static CroHook hPathInterior, hPathRect, hPathAtPoint, hPathMouseDown;   /* defined below */

static BOOL
croPathOwned(NSPathCell *pc)
{
  return [pc pathStyle] != NSPathStylePopUp;
}

static void
cromaticaPathInterior(id self, SEL _cmd, NSRect f, NSView *v)
{
  CRO_PASS_VOID(hPathInterior, void (*)(id, SEL, NSRect, NSView *), f, v);
  if (!croPathOwned(self))
    {
      ((void (*)(id, SEL, NSRect, NSView *))stockPathInterior)(self, _cmd, f, v);
      return;
    }
  croPathDraw(self, f, v);
}

static NSRect
cromaticaPathRect(id self, SEL _cmd, NSPathComponentCell *cell, NSRect f, NSView *v)
{
  CRO_PASS(hPathRect, NSRect (*)(id, SEL, id, NSRect, NSView *), cell, f, v);
  CroPathGeom g;
  NSArray *segs;
  NSUInteger i;

  if (!croPathOwned(self))
    return ((NSRect (*)(id, SEL, id, NSRect, NSView *))stockPathRect)(self, _cmd, cell, f, v);
  segs = croPathLayout(self, f, v, &g);
  for (i = 0; i < [segs count]; i++)
    {
      CroPathSeg *s = [segs objectAtIndex: i];
      if (s->cell == cell)
        return NSMakeRect(s->x, NSMinY(g.group), s->w, g.H);
    }
  return NSZeroRect;   /* hidden by the collapse */
}

/* The point is in the view's coordinates and the frame is its bounds
 * (the documented contract; NSPathControl's own mouse-down, which passes
 * window coordinates, is replaced below). */
static NSPathComponentCell *
cromaticaPathAtPoint(id self, SEL _cmd, NSPoint p, NSRect f, NSView *v)
{
  CRO_PASS(hPathAtPoint, id (*)(id, SEL, NSPoint, NSRect, NSView *), p, f, v);
  CroPathGeom g;
  NSArray *segs;
  NSUInteger i;

  if (!croPathOwned(self))
    return ((id (*)(id, SEL, NSPoint, NSRect, NSView *))stockPathAtPoint)(self, _cmd, p, f, v);
  segs = croPathLayout(self, f, v, &g);
  i = croPathHit(segs, &g, p, [v isFlipped]);
  return i == NSNotFound ? nil : ((CroPathSeg *)[segs objectAtIndex: i])->cell;
}

static void
cromaticaPathMouseDown(id self, SEL _cmd, NSEvent *event)
{
  CRO_PASS_VOID(hPathMouseDown, void (*)(id, SEL, NSEvent *), event);
  NSPathControl *pcv = self;
  NSPathCell *pc = [pcv cell];
  CroPathGeom g;
  NSArray *segs;
  NSUInteger hit, n;
  NSPoint p;
  BOOL inside = YES;

  if (![pcv isEnabled] || ![pc isKindOfClass: [NSPathCell class]] || !croPathOwned(pc))
    {
      ((void (*)(id, SEL, NSEvent *))stockPathMouseDown)(self, _cmd, event);
      return;
    }
  segs = croPathLayout(pc, [pcv bounds], pcv, &g);
  n = [segs count];
  p = [pcv convertPoint: [event locationInWindow] fromView: nil];
  hit = croPathHit(segs, &g, p, [pcv isFlipped]);
  if (hit == NSNotFound || hit == n - 1)
    return;   /* outside, or the current segment: does nothing (CMP-09) */

  objc_setAssociatedObject(pcv, &croPathPressedKey, [NSNumber numberWithInteger: hit],
                           OBJC_ASSOCIATION_RETAIN);
  croPathSetIndex(pcv, &croPathFocusKey, hit);
  croPathSetVisible(pcv, NO);
  [pcv setNeedsDisplay: YES];
  for (;;)
    {
      NSEvent *e = [NSApp nextEventMatchingMask: NSLeftMouseUpMask | NSLeftMouseDraggedMask
                                      untilDate: [NSDate distantFuture]
                                         inMode: NSEventTrackingRunLoopMode
                                        dequeue: YES];
      BOOL now;

      p = [pcv convertPoint: [e locationInWindow] fromView: nil];
      now = croPathHit(segs, &g, p, [pcv isFlipped]) == hit;
      if (now != inside)
        {
          inside = now;
          objc_setAssociatedObject(pcv, &croPathPressedKey,
                                   inside ? [NSNumber numberWithInteger: hit] : nil,
                                   OBJC_ASSOCIATION_RETAIN);
          [pcv setNeedsDisplay: YES];
        }
      if ([e type] == NSLeftMouseUp)
        break;
    }
  objc_setAssociatedObject(pcv, &croPathPressedKey, nil, OBJC_ASSOCIATION_RETAIN);
  [pcv setNeedsDisplay: YES];
  if (inside)
    {
      if ([pc respondsToSelector: @selector(_setClickedPathComponentCell:)])
        [pc _setClickedPathComponentCell: ((CroPathSeg *)[segs objectAtIndex: hit])->cell];
      if ([pc action])
        [pcv sendAction: [pc action] to: [pc target]];
    }
}

static IMP stockPathEntered = NULL, stockPathExited = NULL, stockPathKeyDown = NULL,
           stockPathBecome = NULL, stockPathResign = NULL;
static CroHook hPathEntered, hPathExited, hPathKeyDown, hPathBecome, hPathResign;

static BOOL
croPathOurs(NSEvent *e)
{
  intptr_t d = (intptr_t)[e userData];
  return d >= CroPathTagBase && d < CroPathTagBase + 0x10000;
}

static void
cromaticaPathEntered(id self, SEL _cmd, NSEvent *e)
{
  CRO_PASS_VOID(hPathEntered, void (*)(id, SEL, NSEvent *), e);
  if (!croPathOurs(e))
    {
      ((void (*)(id, SEL, NSEvent *))stockPathEntered)(self, _cmd, e);
      return;
    }
  if ([self isEnabled])
    {
      croPathSetIndex(self, &croPathHoverKey, (intptr_t)[e userData] - CroPathTagBase);
      [self setNeedsDisplay: YES];
    }
}

static void
cromaticaPathExited(id self, SEL _cmd, NSEvent *e)
{
  CRO_PASS_VOID(hPathExited, void (*)(id, SEL, NSEvent *), e);
  if (!croPathOurs(e))
    {
      ((void (*)(id, SEL, NSEvent *))stockPathExited)(self, _cmd, e);
      return;
    }
  if (croPathIndex(self, &croPathHoverKey) == (intptr_t)[e userData] - CroPathTagBase)
    {
      croPathSetIndex(self, &croPathHoverKey, -1);
      [self setNeedsDisplay: YES];
    }
}

/* Keyboard (CMP-09): Left/Right move between the clickable segments,
 * Home/End to the first and the deepest, Space or Return opens the
 * focused one as a click would. */
static void
cromaticaPathKeyDown(id self, SEL _cmd, NSEvent *e)
{
  CRO_PASS_VOID(hPathKeyDown, void (*)(id, SEL, NSEvent *), e);
  NSPathControl *pcv = self;
  NSPathCell *pc = [pcv cell];
  NSString *ch = [e charactersIgnoringModifiers];
  unichar c = [ch length] ? [ch characterAtIndex: 0] : 0;
  CroPathGeom g;
  NSArray *segs;
  NSInteger n, f;

  if (![pc isKindOfClass: [NSPathCell class]] || !croPathOwned(pc) || ![pcv isEnabled])
    {
      ((void (*)(id, SEL, NSEvent *))CroHookStock(&hPathKeyDown))(self, _cmd, e);
      return;
    }
  segs = croPathLayout(pc, [pcv bounds], pcv, &g);
  n = (NSInteger)[segs count];
  f = croPathIndex(pcv, &croPathFocusKey);
  if (f < 0 || f > n - 2)
    f = n - 2;
  switch (c)
    {
      case NSLeftArrowFunctionKey:  f = MAX(0, f - 1); break;
      case NSRightArrowFunctionKey: f = MIN(n - 2, f + 1); break;
      case NSHomeFunctionKey:       f = 0; break;
      case NSEndFunctionKey:        f = n - 2; break;
      case ' ': case '\r': case 3:
        if (f >= 0)
          {
            if ([pc respondsToSelector: @selector(_setClickedPathComponentCell:)])
              [pc _setClickedPathComponentCell: ((CroPathSeg *)[segs objectAtIndex: f])->cell];
            if ([pc action])
              [pcv sendAction: [pc action] to: [pc target]];
          }
        return;
      default:
        ((void (*)(id, SEL, NSEvent *))CroHookStock(&hPathKeyDown))(self, _cmd, e);
        return;
    }
  croPathSetIndex(pcv, &croPathFocusKey, f);
  croPathSetVisible(pcv, YES);
  [pcv setNeedsDisplay: YES];
}

static BOOL
cromaticaPathBecome(id self, SEL _cmd)
{
  CRO_PASS(hPathBecome, BOOL (*)(id, SEL));
  BOOL ok = ((BOOL (*)(id, SEL))CroHookStock(&hPathBecome))(self, _cmd);
  if (ok)
    {
      croPathSetVisible(self, [[NSApp currentEvent] type] == NSKeyDown);
      [self setNeedsDisplay: YES];
    }
  return ok;
}

static BOOL
cromaticaPathResign(id self, SEL _cmd)
{
  CRO_PASS(hPathResign, BOOL (*)(id, SEL));
  BOOL ok = ((BOOL (*)(id, SEL))CroHookStock(&hPathResign))(self, _cmd);
  if (ok)
    [self setNeedsDisplay: YES];
  return ok;
}

/* Swap a method NSPathControl inherits: add ours to it and call the
 * superclass's (NSPathControl's own class is the only one touched). */
/* Chain-safe hooks (CromaticaHook.h). keyDown:, becomeFirstResponder and
   resignFirstResponder are NSControl's or NSResponder's: NSPathControl gets
   its own, and those pass to the superclass's as it is at each call. */
static CroHook hPathInterior = { "NSPathCell", "drawInteriorWithFrame:inView:",
                                 (IMP)cromaticaPathInterior, &stockPathInterior };
static CroHook hPathRect = { "NSPathCell", "rectOfPathComponentCell:withFrame:inView:",
                             (IMP)cromaticaPathRect, &stockPathRect };
static CroHook hPathAtPoint = { "NSPathCell", "pathComponentCellAtPoint:withFrame:inView:",
                                (IMP)cromaticaPathAtPoint, &stockPathAtPoint };
static CroHook hPathMouseDown = { "NSPathControl", "mouseDown:", (IMP)cromaticaPathMouseDown,
                                  &stockPathMouseDown };
static CroHook hPathEntered = { "NSPathControl", "mouseEntered:", (IMP)cromaticaPathEntered, &stockPathEntered };
static CroHook hPathExited = { "NSPathControl", "mouseExited:", (IMP)cromaticaPathExited, &stockPathExited };
static CroHook hPathKeyDown = { "NSPathControl", "keyDown:", (IMP)cromaticaPathKeyDown, &stockPathKeyDown, YES };
static CroHook hPathBecome = { "NSPathControl", "becomeFirstResponder", (IMP)cromaticaPathBecome,
                               &stockPathBecome, YES };
static CroHook hPathResign = { "NSPathControl", "resignFirstResponder", (IMP)cromaticaPathResign,
                               &stockPathResign, YES };
static CroHook *croPathHooks[] = { &hPathInterior, &hPathRect, &hPathAtPoint, &hPathMouseDown,
                                   &hPathEntered, &hPathExited, &hPathKeyDown, &hPathBecome, &hPathResign };

void
CromaticaPathActivate(void)
{
  size_t i;

  for (i = 0; i < sizeof croPathHooks / sizeof croPathHooks[0]; i++)
    CroHookSet(croPathHooks[i], YES);
}

void
CromaticaPathDeactivate(void)
{
  size_t i;

  for (i = 0; i < sizeof croPathHooks / sizeof croPathHooks[0]; i++)
    CroHookSet(croPathHooks[i], NO);
}
