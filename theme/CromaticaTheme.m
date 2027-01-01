/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaTheme: the Cromatica GSTheme bundle's principal class.
 *
 * MS-1 / MS-2 skeleton (SPEC.md §20):
 *  - identity: principal class, version string, clean deactivation to stock;
 *  - Cromatica Sans registered for this process (TYP-04, OPEN-11) and made
 *    the theme fonts through GSThemeDomain (Info-gnustep.plist);
 *  - the system colour list built from Resources/CromaticaColors.plist,
 *    which tools/gen-tokens.py generates from cromatica-tokens.json.
 * Controls are not drawn yet: everything else is the superclass.
 *
 * Every override here was checked against GSTheme.h of gnustep-cli v0.1.14
 * patched (gui 7892137b). Recheck against the laptop's apt gui
 * (0.32.0-5+csd13) before a review build.
 */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import <GNUstepGUI/GSToolbarView.h>
#include <fontconfig/fontconfig.h>
#import <objc/runtime.h>
BOOL CromaticaIsOnColourLabel(NSColor *c);   /* TOK-07j, below */
#import "CromaticaPainter.h"
#import "CromaticaPerf.h"
#import "CromaticaMotion.h"
#import "CromaticaHook.h"
#import "CromaticaWindow.h"
#import <GNUstepGUI/GSFontInfo.h>
#import <objc/message.h>

extern NSColor *CromaticaColorFromHex(NSString *hex);

/* TOK-12: the appearance. Dark is a proposal the owner hasn't reviewed
 * (OPEN-01), so it ships off: light unless the CromaticaAppearance
 * default says "dark", or "system" and GNOME prefers dark. The
 * CROMATICA_APPEARANCE environment variable overrides both (pack-check's
 * env-hook uses it). Decided once, at first use. */
BOOL
CromaticaIsDark(void)
{
  static int dark = -1;

  if (dark < 0)
    {
      const char *env = getenv("CROMATICA_APPEARANCE");
      NSString *mode = env ? [NSString stringWithUTF8String: env]
        : [[NSUserDefaults standardUserDefaults] stringForKey: @"CromaticaAppearance"];

      dark = 0;
      if ([mode isEqualToString: @"dark"])
        dark = 1;
      else if ([mode isEqualToString: @"system"]
               && [[NSFileManager defaultManager] isExecutableFileAtPath: @"/usr/bin/gsettings"])
        {
          NSTask *task = AUTORELEASE([NSTask new]);
          NSPipe *pipe = [NSPipe pipe];
          NSString *out;

          [task setLaunchPath: @"/usr/bin/gsettings"];
          [task setArguments: [NSArray arrayWithObjects: @"get",
                               @"org.gnome.desktop.interface", @"color-scheme", nil]];
          [task setStandardOutput: pipe];
          [task setStandardError: [NSFileHandle fileHandleWithNullDevice]];
          NS_DURING
            {
              [task launch];
              [task waitUntilExit];
              out = AUTORELEASE([[NSString alloc] initWithData:
                                   [[pipe fileHandleForReading] readDataToEndOfFile]
                                                      encoding: NSUTF8StringEncoding]);
              dark = [out rangeOfString: @"prefer-dark"].location != NSNotFound;
            }
          NS_HANDLER
            dark = 0;
          NS_ENDHANDLER
        }
    }
  return dark == 1;
}

/* TOK-13: high contrast. CROMATICA_CONTRAST, else the CromaticaContrast
 * default: high, normal, or system (GNOME's a11y high-contrast key).
 * Off unless asked for: the details are unreviewed (OPEN-02). */
BOOL
CromaticaIsHighContrast(void)
{
  static int hc = -1;

  if (hc < 0)
    {
      const char *env = getenv("CROMATICA_CONTRAST");
      NSString *mode = env ? [NSString stringWithUTF8String: env]
        : [[NSUserDefaults standardUserDefaults] stringForKey: @"CromaticaContrast"];

      hc = 0;
      if ([mode isEqualToString: @"high"])
        hc = 1;
      else if ([mode isEqualToString: @"system"]
               && [[NSFileManager defaultManager] isExecutableFileAtPath: @"/usr/bin/gsettings"])
        {
          NSTask *task = AUTORELEASE([NSTask new]);
          NSPipe *pipe = [NSPipe pipe];
          NSString *out;

          [task setLaunchPath: @"/usr/bin/gsettings"];
          [task setArguments: [NSArray arrayWithObjects: @"get",
                               @"org.gnome.desktop.a11y.interface", @"high-contrast", nil]];
          [task setStandardOutput: pipe];
          [task setStandardError: [NSFileHandle fileHandleWithNullDevice]];
          NS_DURING
            {
              [task launch];
              [task waitUntilExit];
              out = AUTORELEASE([[NSString alloc] initWithData:
                                   [[pipe fileHandleForReading] readDataToEndOfFile]
                                                      encoding: NSUTF8StringEncoding]);
              hc = [out rangeOfString: @"true"].location != NSNotFound;
            }
          NS_HANDLER
            hc = 0;
          NS_ENDHANDLER
        }
    }
  return hc == 1;
}

/* TOK-11 Accessible labels: ink labels where white ones fall below
 * 4.5:1 (CON-01). Off by default; high contrast covers it already, and
 * dark's states already read (VER-30), so it changes the light look only,
 * plus the CSS label on saffron. Defaults key CromaticaAccessibleLabels
 * (YES/NO), or CROMATICA_ACCESSIBLE_LABELS=1. Decided once, at first use. */
BOOL
CromaticaAccessibleLabels(void)
{
  static int on = -1;

  if (on < 0)
    {
      const char *env = getenv("CROMATICA_ACCESSIBLE_LABELS");

      if (env != NULL)
        on = (env[0] == '1' || env[0] == 'y' || env[0] == 'Y');
      else
        on = [[NSUserDefaults standardUserDefaults] boolForKey: @"CromaticaAccessibleLabels"];
      on = on && !CromaticaIsHighContrast();
    }
  return on == 1;
}

/* INA-01 / ST-02: is v in a window that is neither key nor main? Then
 * coloured planes take their muted TOK-06f tone and hover is not shown.
 * A view with no window (offscreen caching) counts as active. */
static BOOL
croWindowInactive(NSView *v)
{
  static int force = -1;
  NSWindow *w = [v window];

  /* CROMATICA_DEBUG_INACTIVE=1 shows every window as inactive: for
     headless checks, where a window manager can't take focus away */
  if (force < 0)
    force = getenv("CROMATICA_DEBUG_INACTIVE") != NULL && getenv("CROMATICA_DEBUG_INACTIVE")[0] == '1';
  if (force && w != nil)
    return YES;
  return w != nil && ![w isKeyWindow] && ![w isMainWindow];
}

/* The same test for the other theme files (CromaticaToken.m swaps the
 * checked checkbox and radio images for their inactive ones). */
BOOL
CromaticaViewInInactiveWindow(NSView *v)
{
  return croWindowInactive(v);
}

/* The colour state for a coloured (non-ivory) plane in v. */
static CromaticaSurfaceState
croColouredState(NSView *v, CromaticaSurfaceState s)
{
  if ((s == CromaticaNormal || s == CromaticaSelected || s == CromaticaHover)
      && croWindowInactive(v))
    return CromaticaInactive;
  return s;
}

/* A Cromatica palette colour (cro* keys in the active colour list). */
static NSColor *
CRO(NSString *key)
{
  NSColor *c = [[[GSTheme theme] colors] colorWithKey: key];
  return c ? c : [NSColor magentaColor];   /* loud on purpose: a missing key */
}

/* Shadows: warm brown on light; plain black on dark, where brown reads
 * as a glow. */
static NSColor *
CROShadow(CGFloat r, CGFloat g, CGFloat b, CGFloat alpha)
{
  if (CromaticaIsDark())
    return [NSColor colorWithCalibratedWhite: 0.0 alpha: MIN(1.0, alpha * 1.6)];
  return [NSColor colorWithCalibratedRed: r green: g blue: b alpha: alpha];
}

static NSColor *
CROInk(CGFloat alpha)
{
  return [CRO(@"croInk") colorWithAlphaComponent: alpha];
}

/* Trellis hands a button kind's look to the theme with -setGSThemeStyle:
 * where the theme provides it (TRLoader.m, TRRoles.h: -tr-theme-style).
 * Adwaita and WinUITheme define it on NSView; Cromatica does the same.
 * Only one theme is loaded per process, so the category can't clash. */
@interface NSWindow (CromaticaPrivateMenu)
- (void) _setMenu: (NSMenu *)menu;
@end

@interface NSView (CromaticaThemeStyle)
- (void) setGSThemeStyle: (NSString *)style;
- (NSString *) GSThemeStyle;
@end

static char cromaticaStyleKey;

@implementation NSView (CromaticaThemeStyle)
- (void) setGSThemeStyle: (NSString *)style
{
  objc_setAssociatedObject(self, &cromaticaStyleKey, style,
                           OBJC_ASSOCIATION_COPY_NONATOMIC);
  [self setNeedsDisplay: YES];
}
- (NSString *) GSThemeStyle
{
  return objc_getAssociatedObject(self, &cromaticaStyleKey);
}
@end

@interface CromaticaTheme : GSTheme
{
  NSColorList *_cromaticaColors;
  BOOL _cromaticaHCApplied;
  CromaticaPainter *_painter;
}
+ (NSString *) cromaticaVersion;
- (void) cromaticaDrawComboOpenerInFrame: (NSRect)f
                                    view: (NSView *)v
                                 enabled: (BOOL)enabled
                                 pressed: (BOOL)pressed;
@end

static BOOL fontsRegistered = NO;

/* TYP-04: make the bundled TTFs available to this process before any font
 * is looked up by name. Fontconfig's application font set is per process,
 * so nothing is installed for the user. If this fails, the GSThemeDomain
 * font names fall back through fontconfig's own matching (FB-07). */
static void
registerBundledFonts(NSBundle *bundle)
{
  NSString *dir;

  if (fontsRegistered)
    return;
  dir = [[bundle resourcePath] stringByAppendingPathComponent: @"Fonts"];
  /* Fontconfig takes UTF-8 on Windows, where -fileSystemRepresentation is
   * made of wide characters. */
#ifdef _WIN32
  if (FcConfigAppFontAddDir(NULL, (const FcChar8 *)[dir UTF8String]))
#else
  if (FcConfigAppFontAddDir(NULL, (const FcChar8 *)[dir fileSystemRepresentation]))
#endif
    {
      fontsRegistered = YES;
    }
  else
    {
      NSLog(@"Cromatica: could not register fonts in %@ (TYP-04); "
            @"falling back to installed fonts", dir);
    }
}



/* CMP-07 labels: gnustep-gui's segment drawing paints the label in the
 * control text colour, which is unreadable on the petrol selection.
 * While Cromatica is active it owns -[NSSegmentedCell drawSegment:...]:
 * bezel through -drawSegmentedControlSegment:..., then a centred label,
 * #FFFDF6 Medium when selected (Trellis defers to a theme that does
 * this, as it does for Adwaita). Restored on -deactivate. */
/* MNU-03 row anatomy for vertical menus, owned while Cromatica is active
 * (restored on -deactivate): a 24 pt check column with a petrol check
 * (13 pt glyph, stroke 1.8), key equivalents 14/400 in ink 50%, and a
 * 12 pt submenu chevron, stroke 1.8, ink 62%. Horizontal menus keep stock. */
static IMP stockMenuStateImage = NULL, stockMenuKeyEquivalent = NULL, stockMenuStateWidth = NULL;

static BOOL
cromaticaMenuCellIsVertical(NSMenuItemCell *c)
{
  return ![[c menuView] isHorizontal];
}

/* Called from -drawTitleForMenuItemCell:... (every vertical row), because
 * libs-gui skips -drawStateImageWithFrame: when the item has no state image,
 * which is the case for every pop-up list item. */
static void
cromaticaMenuDrawCheck(NSMenuItemCell *c, NSRect frame, NSView *view)
{
  NSMenuItem *item = [c menuItem];
  NSRect r;
  NSBezierPath *p;
  CGFloat cx, cy, s = 13;

  if ([item state] == NSOffState || [item isSeparatorItem])
    return;
  r = [c stateImageRectForBounds: frame];
  cx = NSMidX(r);
  cy = NSMidY(frame);
  p = [NSBezierPath bezierPath];
  [p setLineWidth: 1.8];
  [p setLineCapStyle: NSRoundLineCapStyle];
  [p setLineJoinStyle: NSRoundLineJoinStyle];
  if ([item state] == NSMixedState)
    {
      [p moveToPoint: NSMakePoint(cx - s * 0.32, cy)];
      [p lineToPoint: NSMakePoint(cx + s * 0.32, cy)];
    }
  else
    {
      CGFloat f = [view isFlipped] ? -1 : 1;   /* y grows down when flipped */
      [p moveToPoint: NSMakePoint(cx - s * 0.36, cy - f * s * 0.02)];
      [p lineToPoint: NSMakePoint(cx - s * 0.10, cy - f * s * 0.26)];
      [p lineToPoint: NSMakePoint(cx + s * 0.38, cy + f * s * 0.28)];
    }
  [([c isEnabled] ? CRO(@"croPetrolFace") : CROInk(0.35)) setStroke];
  [p stroke];
}

static void
cromaticaMenuStateImage(id self, SEL _cmd, NSRect frame, NSView *view)
{
  if (!cromaticaMenuCellIsVertical(self))
    ((void (*)(id, SEL, NSRect, NSView *))stockMenuStateImage)(self, _cmd, frame, view);
  /* vertical: the check is drawn with the title (cromaticaMenuDrawCheck) */
}

static void
cromaticaMenuKeyEquivalent(id self, SEL _cmd, NSRect frame, NSView *view)
{
  NSMenuItemCell *c = self;
  NSMenuItem *item = [c menuItem];
  NSRect r;

  if (!cromaticaMenuCellIsVertical(c))
    {
      ((void (*)(id, SEL, NSRect, NSView *))stockMenuKeyEquivalent)(self, _cmd, frame, view);
      return;
    }
  r = [c keyEquivalentRectForBounds: frame];
  if ([item hasSubmenu])
    {
      NSBezierPath *p = [NSBezierPath bezierPath];
      CGFloat x = NSMaxX(r) - 4, y = NSMidY(frame), h = 3.4;

      [p setLineWidth: 1.8];
      [p setLineCapStyle: NSRoundLineCapStyle];
      [p setLineJoinStyle: NSRoundLineJoinStyle];
      [p moveToPoint: NSMakePoint(x - h, y - 2 * h * 0.85)];
      [p lineToPoint: NSMakePoint(x, y)];
      [p lineToPoint: NSMakePoint(x - h, y + 2 * h * 0.85)];
      [CROInk([c isEnabled] ? 0.62 : 0.30) setStroke];
      [p stroke];
      return;
    }
  if ([[item keyEquivalent] length] == 0)
    return;
  {
    NSString *key = [c performSelector: @selector(_keyEquivalentString)];
    NSFont *f = [NSFont fontWithName: @"Cromatica Sans" size: 14] ?: [NSFont menuFontOfSize: 14];
    NSDictionary *a = [NSDictionary dictionaryWithObjectsAndKeys:
      f, NSFontAttributeName, CROInk([c isEnabled] ? 0.50 : 0.28), NSForegroundColorAttributeName, nil];
    NSSize sz = [key sizeWithAttributes: a];

    [key drawAtPoint: NSMakePoint(NSMaxX(r) - sz.width, NSMidY(frame) - sz.height / 2) withAttributes: a];
  }
}

/* MNU-03 key equivalents are 14/400 with padding-left 28. libs-gui sizes
 * the column from the menu font and leaves 2 x 4 pt before it, so a
 * vertical menu's column is our string's width plus the other 20 pt. */
static IMP stockMenuKeyEquivalentWidth = NULL;

static CGFloat
cromaticaMenuKeyEquivalentWidth(id self, SEL _cmd)
{
  CGFloat w = ((CGFloat (*)(id, SEL))stockMenuKeyEquivalentWidth)(self, _cmd);
  NSMenuItemCell *c = self;
  NSMenuItem *item = [c menuItem];
  NSString *key;
  NSFont *f;

  if (!cromaticaMenuCellIsVertical(c) || [item hasSubmenu] || [[item keyEquivalent] length] == 0)
    return w;
  key = [c performSelector: @selector(_keyEquivalentString)];
  f = [NSFont fontWithName: @"Cromatica Sans" size: 14] ?: [NSFont menuFontOfSize: 14];
  return ceil([key sizeWithAttributes: [NSDictionary dictionaryWithObject: f forKey: NSFontAttributeName]].width) + 20;
}

static CGFloat
cromaticaMenuStateWidth(id self, SEL _cmd)
{
  CGFloat w = ((CGFloat (*)(id, SEL))stockMenuStateWidth)(self, _cmd);

  return cromaticaMenuCellIsVertical(self) ? MAX(w, 18) : w;   /* + edge pad 6 = 24 */
}

/* MOT-05d: pop-up lists and context menus fade out over 80 ms. The
 * stock close runs immediately; a snapshot carries the fade. */
static IMP stockMenuClose = NULL, stockMenuCloseTransient = NULL;

static BOOL
cromaticaMenuFadesOnClose(NSMenu *m)
{
  BOOL owned = NO;

  if ([m respondsToSelector: @selector(_ownedByPopUp)])
    owned = ((BOOL (*)(id, SEL))objc_msgSend)(m, @selector(_ownedByPopUp));
  return (owned || [m isTransient]) && ![[m menuRepresentation] isHorizontal];
}

static void
cromaticaMenuClose(id self, SEL _cmd)
{
  if (cromaticaMenuFadesOnClose(self))
    [CromaticaMotion fadeOutSnapshotOfWindow: [[self menuRepresentation] window] duration: 80];
  ((void (*)(id, SEL))stockMenuClose)(self, _cmd);
}

static void
cromaticaMenuCloseTransient(id self, SEL _cmd)
{
  if (cromaticaMenuFadesOnClose(self))
    [CromaticaMotion fadeOutSnapshotOfWindow: [[self menuRepresentation] window] duration: 80];
  ((void (*)(id, SEL))stockMenuCloseTransient)(self, _cmd);
}

static void
cromaticaSwap(Class cls, SEL sel, IMP imp, IMP *stock)
{
  Method m = class_getInstanceMethod(cls, sel);

  if (m != NULL && *stock == NULL)
    *stock = method_setImplementation(m, imp);
}

static void
cromaticaRestore(Class cls, SEL sel, IMP *stock)
{
  if (*stock != NULL)
    {
      method_setImplementation(class_getInstanceMethod(cls, sel), *stock);
      *stock = NULL;
    }
}

static IMP stockDrawSegment = NULL, stockSegStopTracking = NULL, stockTabItemAtPoint = NULL;

/* CMP-08 / HIT-01: top tabs are cut by GEO-03 seams centred on the
   boundaries of the rects libs-gui records, so a point in the tab strip
   belongs to the region drawn under it. */
extern CGFloat CromaticaSeamX(CGFloat m, CGFloat H, CGFloat y);
static id
cromaticaTabItemAtPoint(id self, SEL _cmd, NSPoint p)
{
  NSTabView *tv = self;
  NSArray *items = [tv tabViewItems];
  NSUInteger n = [items count], i;
  id stock = ((id (*)(id, SEL, NSPoint))stockTabItemAtPoint)(self, _cmd, p);

  if ([tv tabViewType] != NSTopTabsBezelBorder || n < 2
      || ![[items objectAtIndex: 0] respondsToSelector: @selector(_tabRect)])
    return stock;
  {
    NSRect f0 = [(id)[items objectAtIndex: 0] _tabRect];
    NSRect fl = [(id)[items objectAtIndex: n - 1] _tabRect];
    CGFloat H = NSHeight(f0) - 2.0;
    CGFloat yd = [tv isFlipped] ? p.y - NSMinY(f0) : NSMaxY(f0) - p.y;

    if (H <= 0 || p.y < NSMinY(f0) || p.y > NSMaxY(f0) || p.x < NSMinX(f0) || p.x > NSMaxX(fl))
      return stock;
    for (i = 0; i + 1 < n; i++)
      if (p.x < CromaticaSeamX(NSMaxX([(id)[items objectAtIndex: i] _tabRect]), H, yd))
        return [items objectAtIndex: i];
    return [items objectAtIndex: n - 1];
  }
}
/* The segment cromaticaDrawSegment is drawing, for
   -drawSegmentedControlSegment:..., which is not told; -1 outside it. */
static NSInteger croDrawingSegment = -1;
static NSString *croSegFamily(NSSegmentedCell *c, NSView *view, NSInteger i);
static BOOL croSegToned(NSView *view, NSInteger i);
static NSRect croSegFocusRect(NSSegmentedControl *sc, NSRect r, BOOL fl);
static void croSegFocusRing(NSSegmentedControl *sc, NSInteger f, NSRect frame, BOOL fl);
extern CGFloat CromaticaSeamX(CGFloat m, CGFloat H, CGFloat y);

/* CMP-07 / HIT-01: segments meet on GEO-03 seams centred on their frame
   boundaries, so a point near a seam belongs to the region drawn under
   it, not to the stock rectangle. -1 when unknown or outside. */
static NSInteger
croSegHit(NSSegmentedCell *c, NSView *view, NSPoint pt)
{
  NSInteger n = [c segmentCount], i;
  id items = nil;
  static Ivar itemsIvar = NULL;
  NSRect f0;
  CGFloat H, yd;

  if (n < 1 || view == nil)
    return -1;
  if (itemsIvar == NULL)
    itemsIvar = class_getInstanceVariable([NSSegmentedCell class], "_items");
  if (itemsIvar != NULL)
    items = object_getIvar(c, itemsIvar);
  if ((NSInteger)[items count] < n || ![[items objectAtIndex: 0] respondsToSelector: @selector(frame)])
    return -1;
  f0 = [(NSView *)[items objectAtIndex: 0] frame];
  H = NSHeight(f0) - 2.0;
  yd = [view isFlipped] ? pt.y - NSMinY(f0) : NSMaxY(f0) - pt.y;
  if (H <= 0 || pt.y < NSMinY(f0) || pt.y > NSMaxY(f0))
    return -1;
  for (i = 0; i < n; i++)
    {
      NSRect f = [(NSView *)[items objectAtIndex: i] frame];
      if (i == n - 1 || pt.x < CromaticaSeamX(NSMaxX(f), H, yd))
        return i;
    }
  return -1;
}

/* ST-04 for segments: libs-gui highlights the whole cell while the mouse
   is down and never says which segment, so the theme keeps the segment
   under the press (by the drawn seams) and draws it pressed while the
   cell is highlighted. */
static char croSegPressedKey;
static IMP stockSegStartTracking = NULL, stockSegContinueTracking = NULL;

static NSInteger
croSegPressed(NSSegmentedCell *c)
{
  NSNumber *n = objc_getAssociatedObject(c, &croSegPressedKey);
  return (n != nil && [c isHighlighted]) ? [n integerValue] : -1;
}

static void
croSegSetPressed(NSSegmentedCell *c, NSView *view, NSInteger seg)
{
  NSNumber *old = objc_getAssociatedObject(c, &croSegPressedKey);
  if ((old == nil && seg < 0) || (old != nil && [old integerValue] == seg))
    return;
  objc_setAssociatedObject(c, &croSegPressedKey,
                           seg >= 0 ? [NSNumber numberWithInteger: seg] : nil,
                           OBJC_ASSOCIATION_RETAIN);
  [view setNeedsDisplay: YES];
}

static BOOL
cromaticaSegStartTracking(id self, SEL _cmd, NSPoint p, NSView *view)
{
  NSInteger hit = croSegHit(self, view, p);
  croSegSetPressed(self, view, (hit >= 0 && [self isEnabledForSegment: hit]) ? hit : -1);
  return ((BOOL (*)(id, SEL, NSPoint, NSView *))stockSegStartTracking)(self, _cmd, p, view);
}

static BOOL
cromaticaSegContinueTracking(id self, SEL _cmd, NSPoint last, NSPoint cur, NSView *view)
{
  NSInteger hit = croSegHit(self, view, cur);
  croSegSetPressed(self, view, (hit >= 0 && [self isEnabledForSegment: hit]) ? hit : -1);
  return ((BOOL (*)(id, SEL, NSPoint, NSPoint, NSView *))stockSegContinueTracking)(self, _cmd, last, cur, view);
}

/* Corrects the stock choice to the drawn seam, for the select-one and
   momentary modes, and ends the press. */
static void
cromaticaSegStopTracking(id self, SEL _cmd, NSPoint last, NSPoint stop, NSView *view, BOOL up)
{
  NSSegmentedCell *c = self;
  NSSegmentSwitchTracking mode = [c trackingMode];
  NSInteger hit;

  croSegSetPressed(c, view, -1);
  ((void (*)(id, SEL, NSPoint, NSPoint, NSView *, BOOL))stockSegStopTracking)(self, _cmd, last, stop, view, up);
  if ([c segmentCount] < 2
      || (mode != NSSegmentSwitchTrackingSelectOne && mode != NSSegmentSwitchTrackingMomentary))
    return;
  hit = croSegHit(c, view, last);
  if (hit >= 0 && hit != [c selectedSegment] && [c isEnabledForSegment: hit])
    [c setSelectedSegment: hit];
}

/* CMP-12 combo box. libs-gui fixes the geometry (NSComboBoxCell.m: a
 * 17 pt button 2 pt in from the trailing edge, used for hit-testing and
 * the field editor's frame too), so the theme keeps it: the stock
 * interior draws the text and records _lastValidFrame for the list
 * window, then the opener region is painted over as a petrol plane
 * inside the CMP-13 field border with a white chevron. Spec gap: the
 * opener is 19 pt, not CMP-10's 38. */
static IMP stockComboInterior = NULL;

static void
cromaticaComboInterior(id self, SEL _cmd, NSRect f, NSView *v)
{
  ((void (*)(id, SEL, NSRect, NSView *))stockComboInterior)(self, _cmd, f, v);
  if ([GSCurrentContext() isDrawingToScreen] && NSHeight(f) >= 12 && NSWidth(f) > 40)
    {
      NSCell *button = nil;
      Ivar iv = class_getInstanceVariable([NSComboBoxCell class], "_buttonCell");
      if (iv != NULL)
        button = *(NSCell **)((char *)self + ivar_getOffset(iv));
      [(id)[GSTheme theme] cromaticaDrawComboOpenerInFrame: f
                                                      view: v
                                                   enabled: [(NSCell *)self isEnabled]
                                                   pressed: [button isHighlighted]];
    }
}


/* ST-07: the default button's marker is the ring, so GNUstep's return
 * arrow, which NSAlert and the save panel set on their default button
 * directly (not through -setKeyEquivalent:forButtonCell:), is dropped
 * while Cromatica is active. */
static IMP stockButtonSetImage = NULL, stockButtonSetAltImage = NULL;

static BOOL
cromaticaIsReturnArrow(NSImage *img)
{
  NSString *n = [img name];
  return n != nil && ([n isEqualToString: @"common_ret"] || [n isEqualToString: @"common_retH"]);
}

static void
cromaticaButtonSetImage(id self, SEL _cmd, NSImage *img)
{
  ((void (*)(id, SEL, NSImage *))stockButtonSetImage)(self, _cmd,
                                                       cromaticaIsReturnArrow(img) ? nil : img);
}

static void
cromaticaButtonSetAltImage(id self, SEL _cmd, NSImage *img)
{
  ((void (*)(id, SEL, NSImage *))stockButtonSetAltImage)(self, _cmd,
                                                          cromaticaIsReturnArrow(img) ? nil : img);
}

/* CMP-35: a split view divider is a 1 pt centre rule at ink .12 in its
 * own (6 pt thick, 1 pt thin) hit area; resizing stays native. */
static IMP stockSplitDivider = NULL;

static void
cromaticaSplitDivider(id self, SEL _cmd, NSRect r)
{
  NSSplitView *sv = self;
  NSRect rule;

  if ([sv dividerStyle] != NSSplitViewDividerStyleThin)
    {
      NSColor *bg = [[sv window] backgroundColor];
      [(bg != nil ? bg : CRO(@"croWindow")) set];
      NSRectFill(r);
    }
  if ([sv isVertical])
    rule = NSMakeRect(floor(NSMidX(r)), NSMinY(r), 1, NSHeight(r));
  else
    rule = NSMakeRect(NSMinX(r), floor(NSMidY(r)), NSWidth(r), 1);
  [CROInk(CromaticaIsHighContrast() ? 1.0 : 0.12) set];
  NSRectFillUsingOperation(rule, NSCompositeSourceOver);
}

/* CMP-24: continuous and discrete capacity levels draw as determinate
 * progress (the recessed track, a family fill): petrol, saffron past the
 * warning value, cinnabar past the critical one. Rating and relevancy
 * keep the stock look. */
static IMP stockLevelInterior = NULL;
@interface NSGradient (CromaticaPrivateDraw)
- (void) _drawInRect: (NSRect)rect angle: (CGFloat)angle;
@end
@interface GSTheme (CromaticaTrack)
- (void) fillTrack: (NSRect)t upTo: (NSRect)fill radius: (CGFloat)radius
            family: (NSString *)family flipped: (BOOL)fl enabled: (BOOL)enabled;
@end
static void drawRecessedTrack(NSRect t, CGFloat radius, BOOL flipped, BOOL enabled);

static void
cromaticaLevelInterior(id self, SEL _cmd, NSRect f, NSView *v)
{
  NSLevelIndicatorCell *c = self;
  NSLevelIndicatorStyle st = [c style];
  double mn = [c minValue], mx = [c maxValue], val = [c doubleValue];
  double warn = [c warningValue], crit = [c criticalValue];
  NSString *fam = @"petrol";
  BOOL fl = [v isFlipped];
  NSRect t;
  CGFloat frac;

  if (st == NSRatingLevelIndicatorStyle && mx > mn)
    {
      /* CMP-42: the stock rating copies its star image without alpha,
         which shows as a black block; draw stars in petrol instead, the
         unlit ones as a quiet outline. One star per unit, 16 pt pitch. */
      NSInteger n = (NSInteger)ceil(mx - mn), i;
      NSInteger lit = (NSInteger)floor(val - mn + 0.5);
      CGFloat r = MIN(7, NSHeight(f) / 2 - 1), cy = NSMidY(f);

      for (i = 0; i < n; i++)
        {
          NSBezierPath *star = [NSBezierPath bezierPath];
          CGFloat cx = NSMinX(f) + 8 + 16 * i;
          NSInteger k;

          if (cx + r > NSMaxX(f))
            break;
          for (k = 0; k < 10; k++)
            {
              CGFloat a = M_PI / 2 + k * M_PI / 5;
              CGFloat rr = (k % 2) ? r * 0.45 : r;
              NSPoint p = NSMakePoint(cx + rr * cos(a), cy + (fl ? -1 : 1) * rr * sin(a));
              if (k == 0) [star moveToPoint: p]; else [star lineToPoint: p];
            }
          [star closePath];
          if (i < lit)
            {
              /* dark: the face reaches only 2.5:1 on the window, the lip 3.9:1 */
              [([c isEnabled] ? CRO(CromaticaIsDark() ? @"croPetrolLip" : @"croPetrolFace")
                              : CROInk(0.35)) setFill];
              [star fill];
            }
          else
            {
              [CROInk(0.32) setStroke];
              [star setLineWidth: 1];
              [star stroke];
            }
        }
      return;
    }
  if ((st != NSContinuousCapacityLevelIndicatorStyle && st != NSDiscreteCapacityLevelIndicatorStyle)
      || [c numberOfTickMarks] != 0 || mx <= mn)
    {
      ((void (*)(id, SEL, NSRect, NSView *))stockLevelInterior)(self, _cmd, f, v);
      return;
    }
  /* AppKit: thresholds count up when critical > warning, down otherwise */
  if (crit > warn ? val >= crit : (crit < warn && val <= crit))
    fam = @"cinnabar";
  else if (crit > warn ? val >= warn : (crit < warn && val <= warn))
    fam = @"saffron";
  frac = MAX(0, MIN(1, (val - mn) / (mx - mn)));
  t = NSMakeRect(NSMinX(f), floor(NSMidY(f) - 4), NSWidth(f), 8);
  drawRecessedTrack(t, 4, fl, [c isEnabled]);
  if (st == NSContinuousCapacityLevelIndicatorStyle)
    {
      NSRect fill = t;
      fill.size.width = NSWidth(t) * frac;
      [(id)[GSTheme theme] fillTrack: t upTo: fill radius: 4 family: fam flipped: fl enabled: [c isEnabled]];
    }
  else
    {
      /* discrete: one segment per unit, 2 pt gaps */
      NSInteger n = (NSInteger)ceil(mx - mn), i;
      CGFloat w = (NSWidth(t) - 2 * (n - 1)) / MAX(1, n);
      NSInteger lit = (NSInteger)floor(frac * n + 0.0001);

      for (i = 0; i < lit && w > 0; i++)
        {
          NSRect seg = NSMakeRect(NSMinX(t) + i * (w + 2), NSMinY(t), w, NSHeight(t));
          [(id)[GSTheme theme] fillTrack: t upTo: seg radius: 4 family: fam flipped: fl
                                 enabled: [c isEnabled]];
        }
    }
}

static void
cromaticaDrawSegment(id self, SEL _cmd, NSInteger seg, NSRect frame, NSView *view)
{
  NSSegmentedCell *c = self;
  NSInteger n = [c segmentCount];
  BOOL sel = [c isSelectedForSegment: seg];
  BOOL enabled = [c isEnabled] && [c isEnabledForSegment: seg];
  NSString *label = [c labelForSegment: seg];
  NSImage *image = [c imageForSegment: seg];
  NSFont *font = [c font] ?: [NSFont systemFontOfSize: 0];
  id items = nil;

  /* The stock method records each segment's frame, and -stopTracking:
     hit-tests against it to choose the clicked segment. Without it no
     click ever changes the selection (found by the Observatory demo,
     2026-12-22). */
  {
    static Ivar itemsIvar = NULL;
    if (itemsIvar == NULL)
      itemsIvar = class_getInstanceVariable([NSSegmentedCell class], "_items");
    if (itemsIvar != NULL)
      items = object_getIvar(c, itemsIvar);
  }
  if (seg >= 0 && seg < (NSInteger)[items count]
      && [[items objectAtIndex: seg] respondsToSelector: @selector(setFrame:)])
    [(NSView *)[items objectAtIndex: seg] setFrame: frame];

  croDrawingSegment = seg;
  [[GSTheme theme] drawSegmentedControlSegment: c
                                     withFrame: frame
                                        inView: view
                                         style: [c segmentStyle]
                                         state: croSegPressed(c) == seg ? GSThemeHighlightedState
                                                : (sel ? GSThemeSelectedState : GSThemeNormalState)
                                   roundedLeft: seg == 0
                                  roundedRight: seg == n - 1];
  croDrawingSegment = -1;
  if ([label length] > 0)
    {
      NSMutableParagraphStyle *ps = AUTORELEASE([[NSParagraphStyle defaultParagraphStyle] mutableCopy]);
      NSColor *colour;
      NSDictionary *attrs;
      NSSize size;
      NSRect r;

      NSString *fam = croSegFamily(c, view, seg);
      if (![fam isEqualToString: @"ivory"])
        {
          NSFont *m = [NSFont fontWithName: @"CromaticaSans-Medium" size: [font pointSize]];
          CromaticaSurfaceState st = !enabled ? CromaticaDisabled
                                   : (croSegPressed(c) == seg || (sel && croSegToned(view, seg))
                                      ? CromaticaPressed : CromaticaNormal);
          if (m != nil)
            font = m;
          st = croColouredState(view, st);
          colour = [(CromaticaPainter *)[[GSTheme theme] performSelector: @selector(painter)] labelColorForFamily: fam state: st];
          if (!enabled)
            colour = [colour colorWithAlphaComponent: 0.78];
        }
      else if (sel)
        {
          NSFont *m = [NSFont fontWithName: @"CromaticaSans-Medium" size: [font pointSize]];
          if (m != nil)
            font = m;
          colour = (!enabled ? [CRO(@"croOnColour") colorWithAlphaComponent: 0.78]
                    : croWindowInactive(view)
                    ? [(CromaticaPainter *)[[GSTheme theme] performSelector: @selector(painter)]
                        labelColorForFamily: @"petrol" state: CromaticaInactive]
                    : CRO(@"croOnColour"));
        }
      else
        colour = (enabled ? CROInk(1.0) : CROInk(0.40));
      [ps setAlignment: NSCenterTextAlignment];
      [ps setLineBreakMode: NSLineBreakByTruncatingTail];
      attrs = [NSDictionary dictionaryWithObjectsAndKeys:
                 font, NSFontAttributeName, colour, NSForegroundColorAttributeName,
                 ps, NSParagraphStyleAttributeName, nil];
      size = [label sizeWithAttributes: attrs];
      r = NSInsetRect(frame, 8, 0);
      /* Optical centre: the satin surface keeps 2 pt below for its shadow. */
      r.origin.y = NSMidY(frame) - size.height / 2 + ([view isFlipped] ? -1 : 1);
      r.size.height = size.height;
      if (enabled && CromaticaIsOnColourLabel(colour))
        {
          /* TOK-07j: the shadow pass (see CromaticaToken's button title) */
          NSMutableDictionary *sa = [[attrs mutableCopy] autorelease];
          NSRect sr = r;
          [sa setObject: [NSColor colorWithCalibratedWhite: 0.0 alpha: 0.22] forKey: NSForegroundColorAttributeName];
          sr.origin.y += [view isFlipped] ? 0.5 : -0.5;
          [label drawInRect: sr withAttributes: sa];
        }
      [label drawInRect: r withAttributes: attrs];
    }
  else if (image != nil)
    {
      NSSize is = [image size];
      NSRect r = NSMakeRect(floor(NSMidX(frame) - is.width / 2), floor(NSMidY(frame) - is.height / 2),
                            is.width, is.height);
      [image drawInRect: r fromRect: NSZeroRect operation: NSCompositeSourceOver
               fraction: enabled ? 1.0 : 0.45];
    }
}


/* INT-03 hover. GNUstep's theme API has no hover state, and NSButtonCell
 * never switches its own mouse tracking on (a FIXME in libs-gui). So the
 * theme installs one tracking rect per bordered button, over its bounds,
 * the first time it draws the button (and again when the bounds change).
 * GNUstep keeps tracking rects in the view itself, so they go with it;
 * the owner is this one immortal object and userData is the button.
 * Hover is a flag on the button, read when the bezel is drawn. */
@interface CromaticaHoverTracker : NSObject
@end

static char cromaticaHoverKey;
static char cromaticaTrackKey;
static CromaticaHoverTracker *hoverTracker = nil;

@implementation CromaticaHoverTracker
- (void) mouseEntered: (NSEvent *)event
{
  NSView *v = (NSView *)[event userData];
  objc_setAssociatedObject(v, &cromaticaHoverKey, [NSNumber numberWithBool: YES],
                           OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  [v setNeedsDisplay: YES];
}
- (void) mouseExited: (NSEvent *)event
{
  NSView *v = (NSView *)[event userData];
  objc_setAssociatedObject(v, &cromaticaHoverKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  [v setNeedsDisplay: YES];
}
@end

static BOOL
cromaticaIsHovered(NSView *v)
{
  return [objc_getAssociatedObject(v, &cromaticaHoverKey) boolValue];
}

static void
cromaticaEnsureHoverTracking(NSView *v)
{
  NSRect b = [v bounds];
  NSArray *rec = objc_getAssociatedObject(v, &cromaticaTrackKey);

  if (hoverTracker == nil)
    hoverTracker = [CromaticaHoverTracker new];
  if (rec != nil && NSEqualRects([[rec objectAtIndex: 1] rectValue], b))
    return;
  if (rec != nil)
    [v removeTrackingRect: [[rec objectAtIndex: 0] integerValue]];
  rec = [NSArray arrayWithObjects:
                   [NSNumber numberWithInteger:
                               [v addTrackingRect: b owner: hoverTracker
                                         userData: (void *)v assumeInside: NO]],
                   [NSValue valueWithRect: b], nil];
  objc_setAssociatedObject(v, &cromaticaTrackKey, rec, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

/* A rect clip that the current redraw doesn't reach leaves an empty
 * clip, and the painter's own save then lost it under cairo (curved
 * clips are widened on save): a partial redraw of a pop-up, e.g. when
 * the Cancel button below it redrew, flooded the strip with the petrol
 * opener (Daniel's photo, 2026-12-22). Ask the view whether the rect
 * is being drawn; when it can't say, draw. */
static BOOL
croRectIsDrawn(NSRect r)
{
  NSView *v = [NSView focusView];
  const NSRect *rects = NULL;
  NSInteger n = 0, i;

  if (v == nil || [v window] == nil)
    return YES;
  [v getRectsBeingDrawn: &rects count: &n];
  if (rects == NULL || n == 0)
    return YES;
  for (i = 0; i < n; i++)
    {
      if (NSIsEmptyRect(rects[i]))
        return YES;
      if (NSIntersectsRect(r, rects[i]))
        return YES;
    }
  return NO;
}

/* CMP-25: libs-gui draws a disabled scroller (nothing to scroll: the
 * document fits) with its knob-slot cell only, not -drawScrollerRect:.
 * Cromatica draws no slot, rule or arrows then, as Adwaita and WinUI do
 * (aimanager-next 2026-12-29: an empty track beside a short chat): the
 * scroller is not opaque while disabled and draws nothing, so the
 * surface behind it shows. */
@interface CromaticaEmptySlotCell : NSCell
@end
@implementation CromaticaEmptySlotCell
- (void) drawWithFrame: (NSRect)frame inView: (NSView *)view
{
  /* nothing: the scroller isn't opaque while disabled (below), so what
     is behind it shows */
}
@end

static IMP stockScrollerIsOpaque = NULL;
static IMP stockScrollerSetEnabled = NULL;

/* libs-gui's NSScroller keeps its enabled state in a private flag that
   -isEnabled (NSControl's, from the cell) doesn't report, so the theme
   notes it from -setEnabled:, which every scroller's -initWithFrame:
   calls with NO. Not retained: a reused address is reset by that call. */
static NSHashTable *croDisabledScrollers = nil;

BOOL
CromaticaScrollerDisabled(NSScroller *s)
{
  return croDisabledScrollers != nil && [croDisabledScrollers containsObject: s];
}

static BOOL
croScrollerIsOpaque(id self, SEL _cmd)
{
  if (CromaticaScrollerDisabled(self))
    return NO;
  return ((BOOL (*)(id, SEL))stockScrollerIsOpaque)(self, _cmd);
}

/* The scroll view draws its rule beside the scroller before libs-gui
   enables or disables the scroller (on a knob proportion change), so a
   change redraws the scroller's column of the scroll view, rule included. */
static void
croScrollerSetEnabled(id self, SEL _cmd, BOOL flag)
{
  BOOL was = !CromaticaScrollerDisabled(self);

  if (croDisabledScrollers == nil)
    croDisabledScrollers = [[NSHashTable alloc] initWithOptions: NSPointerFunctionsOpaqueMemory
                                                               | NSPointerFunctionsOpaquePersonality
                                                       capacity: 16];
  if (flag)
    [croDisabledScrollers removeObject: self];
  else
    [croDisabledScrollers addObject: self];
  ((void (*)(id, SEL, BOOL))stockScrollerSetEnabled)(self, _cmd, flag);
  if (was != flag && [[self superview] isKindOfClass: [NSScrollView class]])
    [[self superview] setNeedsDisplayInRect: NSInsetRect([(NSView *)self frame], -1, -1)];
}

@implementation CromaticaTheme

+ (NSString *) cromaticaVersion
{
  return @"0.1.9";
}

- (id) initWithBundle: (NSBundle *)bundle
{
  /* Fonts first: the superclass reads GSThemeDomain, which names them. */
  CRO_PERF_PREPARE();
  CRO_PERF_BEGIN("FontRegister");
  registerBundledFonts(bundle);
  CRO_PERF_END("FontRegister");
  return [super initWithBundle: bundle];
}

/* MNU-01: with Cromatica's own window chrome, the main menu lives behind
 * the identity plane, not in a floating NeXT-style menu window: the menu
 * interface style becomes NSWindows95InterfaceStyle (GSThemeDomain), and
 * -setMenu:forWindow: below keeps the menu without adding a bar. */
- (NSDictionary *) cromaticaBaseInfoDictionary
{
  static NSDictionary *chromeInfo = nil;
  NSDictionary *info = [super infoDictionary];

  if (!CromaticaChromeExpected())
    return info;
  if (chromeInfo == nil)
    {
      NSMutableDictionary *d = [NSMutableDictionary dictionaryWithDictionary: info];
      NSMutableDictionary *dom = [NSMutableDictionary dictionaryWithDictionary:
                                    [info objectForKey: @"GSThemeDomain"]];
      [dom setObject: @"NSWindows95InterfaceStyle" forKey: @"NSMenuInterfaceStyle"];
      [d setObject: dom forKey: @"GSThemeDomain"];
      chromeInfo = RETAIN(d);
    }
  return chromeInfo;
}

/* Dark glyphs: point the checkbox and radio images at their -dark files
 * through the theme's GSThemeImages mapping (NSImage consults it first). */
- (NSDictionary *) infoDictionary
{
  NSDictionary *info = [self cromaticaBaseInfoDictionary];

  if (CromaticaIsDark())
    {
      static NSDictionary *darkInfo = nil;

      if (darkInfo == nil)
        {
          NSMutableDictionary *d = [NSMutableDictionary dictionaryWithDictionary: info];
          NSMutableDictionary *m = [NSMutableDictionary dictionaryWithDictionary:
                                      [info objectForKey: @"GSThemeImages"]];
          NSDictionary *names = [NSDictionary dictionaryWithObjectsAndKeys:
            @"common_SwitchOff-dark", @"common_SwitchOff",
            @"common_SwitchOn-dark", @"common_SwitchOn",
            @"common_RadioOff-dark", @"common_RadioOff",
            @"common_RadioOn-dark", @"common_RadioOn",
            @"common_SwitchOff-dark", @"NSSwitch",
            @"common_SwitchOn-dark", @"NSHighlightedSwitch",
            @"common_RadioOff-dark", @"NSRadioButton",
            @"common_RadioOn-dark", @"NSHighlightedRadioButton",
            /* the names NSImage actually asks the theme for (nsmapping) */
            @"common_SwitchOff-dark", @"GSSwitch",
            @"common_SwitchOn-dark", @"GSSwitchSelected",
            @"common_RadioOff-dark", @"GSRadio",
            @"common_RadioOn-dark", @"GSRadioSelected",
            @"common_ToolbarClippedItemsMark-dark", @"common_ToolbarClippedItemsMark",
            @"common_Home-dark", @"common_Home",
            @"common_Mount-dark", @"common_Mount",
            @"common_Unmount-dark", @"common_Unmount",
            @"GSSearch-dark", @"GSSearch",
            @"GSStop-dark", @"GSStop",
            @"GSStop-dark", @"NSStopProgressTemplate",
            @"GSSortAscending-dark", @"NSAscendingSortIndicator",
            @"GSSortDescending-dark", @"NSDescendingSortIndicator", nil];
          [m addEntriesFromDictionary: names];
          [d setObject: m forKey: @"GSThemeImages"];
          darkInfo = RETAIN(d);
        }
      return darkInfo;
    }
  return info;
}

/* LM-01: the theme's system colour list. Built once from the generated
 * plist; unknown names still resolve through the superclass. */
- (NSColorList *) colors
{
  if (_cromaticaColors == nil)
    {
      CRO_PERF_BEGIN("ColorsLoad");
      NSString *path = [[self bundle] pathForResource:
                                   CromaticaIsDark() ? @"CromaticaColors-dark" : @"CromaticaColors"
                                               ofType: @"plist"];
      NSDictionary *table = path
        ? [NSDictionary dictionaryWithContentsOfFile: path] : nil;
      NSColorList *base = [super colors];
      NSEnumerator *e;
      NSString *key;

      _cromaticaColors = [[NSColorList alloc] initWithName: @"System"];
      /* Start from the stock list so names Cromatica doesn't define keep
       * their stock values. */
      e = [[base allKeys] objectEnumerator];
      while ((key = [e nextObject]) != nil)
        [_cromaticaColors setColor: [base colorWithKey: key] forKey: key];
      if (table == nil)
        NSLog(@"Cromatica: CromaticaColors.plist missing; stock colours in use");
      e = [table keyEnumerator];
      while ((key = [e nextObject]) != nil)
        {
          NSColor *c = CromaticaColorFromHex([table objectForKey: key]);
          if (c != nil)
            [_cromaticaColors setColor: c forKey: key];
          else
            NSLog(@"Cromatica: bad colour %@ = %@", key, [table objectForKey: key]);
        }
      CRO_PERF_END("ColorsLoad");
    }
  if (CromaticaAccessibleLabels() && !_cromaticaHCApplied)
    {
      NSString *aPath = [[self bundle] pathForResource: @"CromaticaColors-a11y" ofType: @"plist"];
      NSDictionary *a11y = aPath ? [NSDictionary dictionaryWithContentsOfFile: aPath] : nil;
      NSEnumerator *e = [a11y keyEnumerator];
      NSString *key;

      _cromaticaHCApplied = YES;
      while ((key = [e nextObject]) != nil)
        {
          NSColor *c = CromaticaColorFromHex([a11y objectForKey: key]);
          if (c != nil)
            [_cromaticaColors setColor: c forKey: key];
        }
    }
  if (CromaticaIsHighContrast() && !_cromaticaHCApplied)
    {
      NSString *hcPath = [[self bundle] pathForResource:
                                     CromaticaIsDark() ? @"CromaticaColors-hc-dark" : @"CromaticaColors-hc"
                                                 ofType: @"plist"];
      NSDictionary *hc = hcPath ? [NSDictionary dictionaryWithContentsOfFile: hcPath] : nil;
      NSEnumerator *e = [hc keyEnumerator];
      NSString *key;

      _cromaticaHCApplied = YES;
      while ((key = [e nextObject]) != nil)
        {
          NSColor *c = CromaticaColorFromHex([hc objectForKey: key]);
          if (c != nil)
            [_cromaticaColors setColor: c forKey: key];
        }
    }
  return _cromaticaColors;
}

- (void) activate
{
  CromaticaHooksLive = YES;   /* CromaticaHook.h: chained hooks act again */
  NSLog(@"Cromatica %@ activating from %@ (fonts %@)",
        [[self class] cromaticaVersion], [[self bundle] bundlePath],
        fontsRegistered ? @"registered" : @"NOT registered");
  CRO_PERF_BEGIN("Activate");
  [CromaticaMotion prefetchSystemSetting];
  CRO_PERF_BEGIN("ActivateFontProbe");
  /* TYP-04: if the backend's font list was built before -initWithBundle:
     registered our fonts (it is in plain AppKit apps), refresh it once.
     Probing first keeps the common case at a single enumeration. */
  if (fontsRegistered && [NSFont fontWithName: @"CromaticaSans-Regular" size: 12] == nil)
    {
      GSFontEnumerator *fonts = [GSFontEnumerator sharedEnumerator];

      /* gnustep-cli's Windows toolchain (0.1.16) has a libs-gui without it.
         Listing the fonts again replaces the old lists, too. */
      if ([fonts respondsToSelector: @selector(refreshFontCache)])
        [fonts performSelector: @selector(refreshFontCache)];
      else
        [fonts enumerateFontsAndFamilies];
      NSDebugLLog(@"Cromatica", @"refreshed the font cache for the bundled fonts");
    }
  CRO_PERF_END("ActivateFontProbe");
  CRO_PERF_BEGIN("ActivateSwaps");
  {
    Method m = class_getInstanceMethod([NSSegmentedCell class],
                                       @selector(drawSegment:inFrame:withView:));
    if (m != NULL && stockDrawSegment == NULL)
      stockDrawSegment = method_setImplementation(m, (IMP)cromaticaDrawSegment);
  }
  cromaticaSwap([NSSegmentedCell class], @selector(stopTracking:at:inView:mouseIsUp:),
                (IMP)cromaticaSegStopTracking, &stockSegStopTracking);
  cromaticaSwap([NSTabView class], @selector(tabViewItemAtPoint:),
                (IMP)cromaticaTabItemAtPoint, &stockTabItemAtPoint);
  cromaticaSwap([NSSegmentedCell class], @selector(startTrackingAt:inView:),
                (IMP)cromaticaSegStartTracking, &stockSegStartTracking);
  cromaticaSwap([NSSegmentedCell class], @selector(continueTracking:at:inView:),
                (IMP)cromaticaSegContinueTracking, &stockSegContinueTracking);
  cromaticaSwap([NSMenuItemCell class], @selector(drawStateImageWithFrame:inView:),
                (IMP)cromaticaMenuStateImage, &stockMenuStateImage);
  cromaticaSwap([NSMenuItemCell class], @selector(drawKeyEquivalentWithFrame:inView:),
                (IMP)cromaticaMenuKeyEquivalent, &stockMenuKeyEquivalent);
  cromaticaSwap([NSMenuItemCell class], @selector(stateImageWidth),
                (IMP)cromaticaMenuStateWidth, &stockMenuStateWidth);
  cromaticaSwap([NSMenuItemCell class], @selector(keyEquivalentWidth),
                (IMP)cromaticaMenuKeyEquivalentWidth, &stockMenuKeyEquivalentWidth);
  cromaticaSwap([NSMenu class], @selector(close), (IMP)cromaticaMenuClose, &stockMenuClose);
  cromaticaSwap([NSComboBoxCell class], @selector(drawInteriorWithFrame:inView:),
                (IMP)cromaticaComboInterior, &stockComboInterior);
  cromaticaSwap([NSMenu class], @selector(closeTransient), (IMP)cromaticaMenuCloseTransient,
                &stockMenuCloseTransient);
  cromaticaSwap([NSSplitView class], @selector(drawDividerInRect:), (IMP)cromaticaSplitDivider,
                &stockSplitDivider);
  cromaticaSwap([NSButtonCell class], @selector(setImage:), (IMP)cromaticaButtonSetImage,
                &stockButtonSetImage);
  cromaticaSwap([NSButtonCell class], @selector(setAlternateImage:), (IMP)cromaticaButtonSetAltImage,
                &stockButtonSetAltImage);
  cromaticaSwap([NSLevelIndicatorCell class], @selector(drawInteriorWithFrame:inView:),
                (IMP)cromaticaLevelInterior, &stockLevelInterior);
  CRO_PERF_END("ActivateSwaps");
  CRO_PERF_BEGIN("ActivateModules");
  CRO_PERF_BEGIN("ActWindow");
  CromaticaWindowActivate();
  CRO_PERF_END("ActWindow");
  CRO_PERF_BEGIN("ActPath");
  CromaticaPathActivate();
  CRO_PERF_END("ActPath");
  CRO_PERF_BEGIN("ActAlert");
  CromaticaAlertActivate();
  CromaticaPlaceholderActivate();
  if (stockScrollerIsOpaque == NULL)
    stockScrollerIsOpaque = method_setImplementation(
      class_getInstanceMethod([NSScroller class], @selector(isOpaque)), (IMP)croScrollerIsOpaque);
  if (stockScrollerSetEnabled == NULL)
    stockScrollerSetEnabled = method_setImplementation(
      class_getInstanceMethod([NSScroller class], @selector(setEnabled:)), (IMP)croScrollerSetEnabled);
  CRO_PERF_END("ActAlert");
  CRO_PERF_BEGIN("ActFilePanel");
  CromaticaFilePanelActivate();
  CRO_PERF_END("ActFilePanel");
  croFocusVisibleActivate(YES);
  CRO_PERF_BEGIN("ActToken");
  CromaticaTokenActivate();
  CRO_PERF_END("ActToken");
  CRO_PERF_BEGIN("ActKinds");
  CromaticaKindsActivate();
  CRO_PERF_END("ActKinds");
  CRO_PERF_BEGIN("ActIdentity");
  CromaticaIdentityActivate();
  CRO_PERF_END("ActIdentity");
  CRO_PERF_END("ActivateModules");
  CRO_PERF_BEGIN("ActivateSuper");
  [super activate];
  CRO_PERF_END("ActivateSuper");
  CRO_PERF_END("Activate");
}

- (void) deactivate
{
  CromaticaHooksLive = NO;    /* CromaticaHook.h: hooks still chained pass through */
  /* LM-19: drop everything we cached so the next theme starts clean. */
  cromaticaRestore([NSMenuItemCell class], @selector(drawStateImageWithFrame:inView:), &stockMenuStateImage);
  cromaticaRestore([NSMenuItemCell class], @selector(drawKeyEquivalentWithFrame:inView:), &stockMenuKeyEquivalent);
  cromaticaRestore([NSMenuItemCell class], @selector(stateImageWidth), &stockMenuStateWidth);
  cromaticaRestore([NSSegmentedCell class], @selector(stopTracking:at:inView:mouseIsUp:), &stockSegStopTracking);
  cromaticaRestore([NSTabView class], @selector(tabViewItemAtPoint:), &stockTabItemAtPoint);
  cromaticaRestore([NSSegmentedCell class], @selector(startTrackingAt:inView:), &stockSegStartTracking);
  cromaticaRestore([NSSegmentedCell class], @selector(continueTracking:at:inView:), &stockSegContinueTracking);
  cromaticaRestore([NSMenuItemCell class], @selector(keyEquivalentWidth), &stockMenuKeyEquivalentWidth);
  cromaticaRestore([NSMenu class], @selector(close), &stockMenuClose);
  cromaticaRestore([NSComboBoxCell class], @selector(drawInteriorWithFrame:inView:), &stockComboInterior);
  cromaticaRestore([NSMenu class], @selector(closeTransient), &stockMenuCloseTransient);
  cromaticaRestore([NSSplitView class], @selector(drawDividerInRect:), &stockSplitDivider);
  cromaticaRestore([NSButtonCell class], @selector(setImage:), &stockButtonSetImage);
  cromaticaRestore([NSButtonCell class], @selector(setAlternateImage:), &stockButtonSetAltImage);
  cromaticaRestore([NSLevelIndicatorCell class], @selector(drawInteriorWithFrame:inView:),
                   &stockLevelInterior);
  /* Hooks come off in the reverse order they went on: the focus-visible
     -sendEvent: wrapper sits over CromaticaWindow's, and the window one
     puts its saved method back unconditionally, which would drop ours. */
  croFocusVisibleActivate(NO);
  CromaticaWindowDeactivate();
  CromaticaPathDeactivate();
  CromaticaAlertDeactivate();
  CromaticaPlaceholderDeactivate();
  if (stockScrollerIsOpaque != NULL)
    {
      method_setImplementation(class_getInstanceMethod([NSScroller class], @selector(isOpaque)),
                               stockScrollerIsOpaque);
      stockScrollerIsOpaque = NULL;
    }
  if (stockScrollerSetEnabled != NULL)
    {
      method_setImplementation(class_getInstanceMethod([NSScroller class], @selector(setEnabled:)),
                               stockScrollerSetEnabled);
      stockScrollerSetEnabled = NULL;
    }
  CromaticaFilePanelDeactivate();
  CromaticaTokenDeactivate();
  CromaticaKindsDeactivate();
  CromaticaIdentityDeactivate();
  if (stockDrawSegment != NULL)
    {
      method_setImplementation(class_getInstanceMethod([NSSegmentedCell class],
                                                       @selector(drawSegment:inFrame:withView:)),
                               stockDrawSegment);
      stockDrawSegment = NULL;
    }
  DESTROY(_cromaticaColors);
  _cromaticaHCApplied = NO;
  DESTROY(_painter);
  [super deactivate];
}

- (void) setMenu: (NSMenu *)menu forWindow: (NSWindow *)window
{
  if (CromaticaUsesOwnDecorations())
    {
      /* keep the menu with the window (key equivalents still go to the
       * main menu through NSApp); no menu bar: the plane opens it */
      if ([window menu] != menu)
        [window _setMenu: menu];
      return;
    }
  [super setMenu: menu forWindow: window];
}

- (float) menuHeightForWindow: (NSWindow *)window
{
  return CromaticaUsesOwnDecorations() ? 0 : [super menuHeightForWindow: window];
}

/* WIN-01..06: Cromatica's own decoration view where GNUstep draws the
 * decorations; the stock choice otherwise (FB-02). */
- (id<GSWindowDecorator>) windowDecorator
{
  if (CromaticaUsesOwnDecorations())
    return (id<GSWindowDecorator>)CromaticaWindowDecoratorClass();
  return [super windowDecorator];
}

/* MNU-03 shortcut column: libs-gui writes modifiers as ^ + / # (Control,
 * Alternate, Shift, Command), which read as "#," and "#q" (mail-client,
 * 2026-12-23). Name the keys instead, from the user's own mapping
 * (GSFirstCommandKey etc., as the X11 backend reads them): "Alt+Q",
 * "Ctrl+Shift+N". */
static NSString *
croKeyName(NSString *defaultsKey, NSString *fallbackSym)
{
  NSString *sym = [[NSUserDefaults standardUserDefaults] stringForKey: defaultsKey] ?: fallbackSym;

  if ([sym hasPrefix: @"Control"])
    return @"Ctrl";
  if ([sym hasPrefix: @"Super"] || [sym hasPrefix: @"Hyper"])
    return @"Super";
  if ([sym hasPrefix: @"Meta"])
    return @"Meta";
  if ([sym hasPrefix: @"ISO_Level3"] || [sym isEqualToString: @"Mode_switch"] || [sym isEqualToString: @"Alt_R"])
    return [sym isEqualToString: @"Alt_R"] ? @"Alt" : @"AltGr";
  if ([sym hasPrefix: @"Alt"])
    return @"Alt";
  if ([sym hasPrefix: @"Shift"])
    return @"Shift";
  return sym;
}

static NSString *
croModString(NSString *defaultsKey, NSString *stock)
{
  return [[NSUserDefaults standardUserDefaults] stringForKey: defaultsKey] ?: stock;
}

- (NSString *) keyForKeyEquivalent: (NSString *)aString
{
  /* the order libs-gui writes them: Control, Alternate, Shift, Command */
  NSArray *mods = @[
    @[croModString(@"GSControlKeyString", @"^"), croKeyName(@"GSFirstControlKey", @"Control_L")],
    @[croModString(@"GSAlternateKeyString", @"+"), croKeyName(@"GSFirstAlternateKey", @"Alt_R")],
    @[croModString(@"GSShiftKeyString", @"/"), @"Shift"],
    @[croModString(@"GSCommandKeyString", @"#"), croKeyName(@"GSFirstCommandKey", @"Alt_L")]];
  NSMutableArray *names = [NSMutableArray array];
  NSString *rest = aString;
  NSUInteger i;

  if ([rest length] < 2)
    return [rest uppercaseString];
  for (i = 0; i < [mods count] && [rest length] > 1; i++)
    {
      NSString *mark = mods[i][0];
      if ([mark length] && [rest hasPrefix: mark])
        {
          if (![names containsObject: mods[i][1]])
            [names addObject: mods[i][1]];
          rest = [rest substringFromIndex: [mark length]];
        }
    }
  if ([names count] == 0)
    return aString;
  /* a capital letter means Shift (Cocoa's convention, which libs-gui
     follows by not writing its Shift mark); letters print in capitals */
  if ([rest length] == 1)
    {
      if (![rest isEqualToString: [rest lowercaseString]]
          && [rest isEqualToString: [rest uppercaseString]] && ![names containsObject: @"Shift"])
        [names addObject: @"Shift"];
      rest = [rest uppercaseString];
    }
  [names addObject: rest];
  return [names componentsJoinedByString: @"+"];
}

- (CromaticaPainter *) painter
{
  if (_painter == nil)
    _painter = [[CromaticaPainter alloc] initWithBundle: [self bundle]];
  return _painter;
}

/* CMP-01..03: which family a push button is painted in. The style comes
 * from the Trellis pack (button kind -> -tr-theme-style) or from code
 * that calls -setGSThemeStyle:. Plain AppKit buttons are ivory. */
static NSString *
familyForStyle(NSString *style)
{
  if ([style isEqualToString: @"CromaticaPrimary"]
      || [style isEqualToString: @"CromaticaDestructive"])
    return @"cinnabar";                       /* CMP-02/03, DEC ask #12925 */
  if ([style isEqualToString: @"CromaticaSuggested"])
    return @"petrol";
  /* CromaticaSecondary (the pack's default and secondary kinds) is ivory
     too, but named, so Trellis's defaults layer lets the bezel show
     instead of the app's own background (aimanager-next, 2026-12-23) */
  return @"ivory";
}

/* TOK-07j label shadow: only for the on-colour (#FFFDF6) label on a
 * coloured plane; ink labels (light or dark appearance) never get it. */
BOOL
CromaticaIsOnColourLabel(NSColor *c)
{
  NSColor *on = [CRO(@"croOnColour") colorUsingColorSpaceName: NSCalibratedRGBColorSpace];

  c = [c colorUsingColorSpaceName: NSCalibratedRGBColorSpace];
  if (c == nil || on == nil || [c alphaComponent] < 0.99 || CromaticaIsHighContrast())
    return NO;
  return fabs([c redComponent] - [on redComponent]) < 0.02
    && fabs([c greenComponent] - [on greenComponent]) < 0.02
    && fabs([c blueComponent] - [on blueComponent]) < 0.02;
}

/* CMP-05: a toggle push button (push on/push off, toggle: libs-gui shows
 * its state by the bezel) that is on. Checkboxes and radios show state by
 * image and never get here. */
BOOL
CromaticaIsOnToggle(NSCell *cell)
{
  return [cell isKindOfClass: [NSButtonCell class]] && [cell state] != NSOffState
    && ([(NSButtonCell *)cell showsStateBy] & (NSChangeBackgroundCellMask | NSChangeGrayCellMask)) != 0;
}

/* LM-02: push buttons. Rounded and regular-square bezels get the
 * Cromatica silhouette and satin surface; every other bezel style is the
 * superclass's (CMP-01 fallback). */
- (void) drawButton: (NSRect)frame
                 in: (NSCell *)cell
               view: (NSView *)view
              style: (int)style
              state: (GSThemeControlState)state
{
  NSString *themeStyle = nil;
  CromaticaSurfaceState s;

  switch (state)
    {
      case GSThemeHighlightedState:
      case GSThemeHighlightedFirstResponderState:
        s = CromaticaPressed; break;
      case GSThemeSelectedState:
      case GSThemeSelectedFirstResponderState:
        s = CromaticaSelected; break;
      case GSThemeDisabledState:
        s = CromaticaDisabled; break;
      default:
        s = CromaticaNormal; break;
    }
  if ([view isKindOfClass: [NSButton class]] && [cell isEnabled])
    {
      cromaticaEnsureHoverTracking(view);
      if (s == CromaticaNormal && cromaticaIsHovered(view) && !croWindowInactive(view))
        s = CromaticaHover;
    }

  if ([cell isKindOfClass: [NSPopUpButtonCell class]])
    {
      [self drawPopUpBezel: frame cell: (NSPopUpButtonCell *)cell view: view state: s];
      return;
    }
  /* style 0 is GNUstep's unset bezel: what code-built and Gorm push
     buttons get, the native NSAlert's included. They are CMP-01 too. */
  if (style != 0 && style != NSRoundedBezelStyle && style != NSRegularSquareBezelStyle
      && style != NSTexturedRoundedBezelStyle)
    {
      [super drawButton: frame in: cell view: view style: style state: state];
      return;
    }
  if ([view respondsToSelector: @selector(GSThemeStyle)])
    themeStyle = [view GSThemeStyle];
  /* INA-01: in an inactive window a coloured button takes its muted,
     flat tone (with an ink label, CromaticaToken); it had kept the full
     colour under an ink label, black on red (Daniel, 2026-12-22) */
  if (s == CromaticaNormal && ![familyForStyle(themeStyle) isEqualToString: @"ivory"]
      && croWindowInactive(view))
    s = CromaticaInactive;
  /* CMP-05: an on toggle without a coloured style is selected (TOK-06d)
     in the control accent, petrol, with an #FFFDF6 label (CromaticaToken);
     pressing it shows pressed on top. It keeps its colour in an inactive
     window, like a pressed button. */
  if ([familyForStyle(themeStyle) isEqualToString: @"ivory"] && CromaticaIsOnToggle(cell))
    {
      [[self painter] paintFamily: @"petrol"
                            state: ![cell isEnabled] ? CromaticaDisabled
                                 : s == CromaticaPressed ? CromaticaPressed : CromaticaSelected
                           inRect: frame
                          flipped: [view isFlipped]
                        pressable: YES];
      return;
    }
  [[self painter] paintFamily: familyForStyle(themeStyle)
                        state: s
                       inRect: frame
                      flipped: [view isFlipped]
                    pressable: YES];

  /* ST-07 (OPEN-04 proposal): the default (Return) button keeps its own
     role colour and carries a 2 pt inset ring in the control accent at
     35% inside the silhouette, while its window is active. */
  if ([cell isKindOfClass: [NSButtonCell class]] && [cell isEnabled]
      && [[(NSButtonCell *)cell keyEquivalent] isEqualToString: @"\r"]
      && [view window] != nil && !croWindowInactive(view)
      && !CromaticaIsHighContrast())
    {
      NSRect r = frame;
      NSBezierPath *ring;

      r.size.height -= 2.0;            /* the painter's shadow room */
      if (![view isFlipped])
        r.origin.y += 2.0;
      ring = [CromaticaPainter silhouetteInRect: r flipped: [view isFlipped]];
      [NSGraphicsContext saveGraphicsState];
      [ring addClip];
      [ring setLineWidth: 4.0];        /* clipped: 2 pt shows inside */
      [[CRO(@"croPetrolFace") colorWithAlphaComponent: 0.35] setStroke];
      [ring stroke];
      [NSGraphicsContext restoreGraphicsState];
    }
}


/* Down chevron, CMP-10 proportions (s = 0.16 H, stroke 1.7, round). */
static void
cromaticaDrawChevron(NSPoint c, CGFloat h, BOOL up, BOOL flipped, CGFloat width, NSColor *colour)
{
  CGFloat sz = round(0.16 * h * 2) / 2;
  CGFloat dir = ((flipped ? 1 : -1) * (up ? -1 : 1));   /* apex toward +y in view coordinates */
  NSBezierPath *p = [NSBezierPath bezierPath];

  [p moveToPoint: NSMakePoint(c.x - sz, c.y - dir * sz / 2)];
  [p lineToPoint: NSMakePoint(c.x, c.y + dir * sz / 2)];
  [p lineToPoint: NSMakePoint(c.x + sz, c.y - dir * sz / 2)];
  [p setLineWidth: width];
  [p setLineCapStyle: NSRoundLineCapStyle];
  [p setLineJoinStyle: NSRoundLineJoinStyle];
  [colour setStroke];
  [p stroke];
}

- (void) cromaticaDrawComboOpenerInFrame: (NSRect)f
                                    view: (NSView *)v
                                 enabled: (BOOL)enabled
                                 pressed: (BOOL)pressed
{
  /* the trailing ButtonWidth + BorderSize (17 + 2) of the cell, inside
     the field's 1 pt border; square where it meets the value, radius 2
     on the outer corners to sit inside the field's radius 3 */
  NSRect r = NSMakeRect(NSMaxX(f) - 20, NSMinY(f) + 1, 19, NSHeight(f) - 2);
  NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: r xRadius: 2 yRadius: 2];
  NSColor *onColour = CRO(@"croOnColour");

  [p appendBezierPathWithRect: NSMakeRect(NSMinX(r), NSMinY(r), 4, NSHeight(r))];
  [p setWindingRule: NSNonZeroWindingRule];
  [[self painter] paintPlaneFamily: @"petrol"
                             state: !enabled ? CromaticaDisabled : (pressed ? CromaticaPressed : CromaticaNormal)
                            inPath: p
                              rect: r
                           flipped: [v isFlipped]];
  cromaticaDrawChevron(NSMakePoint(NSMidX(r), NSMidY(r)), MIN(NSHeight(r), 28), NO, [v isFlipped], 1.7,
                       enabled ? onColour : [onColour colorWithAlphaComponent: 0.78]);
}

/* CMP-22 stepper: two halves stacked in one 18 x 28 silhouette, a 1 pt
 * rule between them, 8 x 4 chevrons at stroke 1.6; a pressed half
 * reverses only its own ramp. libs-gui hit-tests with the same two
 * rects, so drawing and clicking agree. */
static NSRect
cromaticaStepperBox(NSRect frame)
{
  CGFloat w = MIN(18, NSWidth(frame)), h = MIN(28, NSHeight(frame));
  return NSMakeRect(floor(NSMidX(frame) - w / 2), floor(NSMidY(frame) - h / 2), w, h);
}

- (NSRect) stepperUpButtonRectWithFrame: (NSRect)frame
{
  NSRect b = cromaticaStepperBox(frame);
  return NSMakeRect(NSMinX(b), NSMinY(b) + floor(NSHeight(b) / 2), NSWidth(b), NSHeight(b) - floor(NSHeight(b) / 2));
}

- (NSRect) stepperDownButtonRectWithFrame: (NSRect)frame
{
  NSRect b = cromaticaStepperBox(frame);
  return NSMakeRect(NSMinX(b), NSMinY(b), NSWidth(b), floor(NSHeight(b) / 2));
}

- (void) drawStepperCell: (NSCell *)cell
               withFrame: (NSRect)cellFrame
                  inView: (NSView *)controlView
             highlightUp: (BOOL)highlightUp
           highlightDown: (BOOL)highlightDown
{
  NSRect box = cromaticaStepperBox(cellFrame);
  NSRect up = [self stepperUpButtonRectWithFrame: cellFrame];
  NSRect down = [self stepperDownButtonRectWithFrame: cellFrame];
  BOOL fl = [controlView isFlipped];
  BOOL enabled = [cell isEnabled];
  CromaticaSurfaceState base = enabled ? CromaticaNormal : CromaticaDisabled;
  NSBezierPath *shape = [CromaticaPainter silhouetteInRect: box flipped: fl];
  NSColor *ink = [[self painter] labelColorForFamily: @"ivory" state: base] ?: CROInk(0.8);

  [[self painter] paintPlaneFamily: @"ivory" state: base inPath: shape rect: box flipped: fl];
  if (enabled && (highlightUp || highlightDown))
    {
      if (croRectIsDrawn(highlightUp ? up : down))
        {
          [NSGraphicsContext saveGraphicsState];
          NSRectClip(highlightUp ? up : down);
          [[self painter] paintPlaneFamily: @"ivory" state: CromaticaPressed inPath: shape rect: box flipped: fl];
          [NSGraphicsContext restoreGraphicsState];
        }
    }
  [CROInk(0.18) setFill];
  /* GEO-08: the rule fills one whole pixel row at the halves' boundary */
  NSRectFill(NSMakeRect(NSMinX(box) + 2, floor(NSMinY(up) - 0.5), NSWidth(box) - 4, 1));
  [CROInk(0.24) setStroke];
  [shape setLineWidth: 1.0];
  [shape stroke];
  /* 8 x 4 chevrons: s = 4 means h = 25 for the helper's 0.16 h */
  cromaticaDrawChevron(NSMakePoint(NSMidX(up), NSMidY(up)), 25, YES, fl, 1.6,
                       enabled ? ink : [ink colorWithAlphaComponent: 0.45]);
  cromaticaDrawChevron(NSMakePoint(NSMidX(down), NSMidY(down)), 25, NO, fl, 1.6,
                       enabled ? ink : [ink colorWithAlphaComponent: 0.45]);
}


/* CMP-27 outline disclosure: a 10 pt chevron, stroke 1.6, ink 60%,
 * pointing right when collapsed and down when expanded (instant). The
 * layout is libs-gui's (the stock arrow image's width, 5 pt gap,
 * indentationPerLevel), so -frameOfOutlineCellAtRow: hit-testing is
 * unchanged. A delegate that sets its own image in
 * -outlineView:willDisplayOutlineCell:... gets it drawn as before. */
- (NSRect) drawOutlineCell: (NSTableColumn *)tb
               outlineView: (NSOutlineView *)outlineView
                      item: (id)item
               drawingRect: (NSRect)inputRect
                  rowIndex: (NSInteger)rowIndex
{
  NSRect drawingRect = inputRect;
  BOOL expanded = [outlineView isItemExpanded: item];
  BOOL expandable = [outlineView isExpandable: item];
  NSImage *stock = [NSImage imageNamed: expanded ? @"common_ArrowDownH" : @"common_ArrowRightH"];
  NSSize size = stock ? [stock size] : NSMakeSize(14, 14);
  NSImage *placeholder = expandable ? stock : AUTORELEASE([[NSImage alloc] initWithSize: size]);
  CGFloat indent = [outlineView indentationPerLevel] * [outlineView levelForItem: item];
  NSCell *imageCell = AUTORELEASE([[NSCell alloc] initImageCell: placeholder]);
  NSRect imageRect = [outlineView frameOfOutlineCellAtRow: rowIndex];
  id delegate = [outlineView delegate];
  NSCell *dataCell = [tb dataCellForRow: rowIndex];

  /* libs-gui gives selected outline rows no selected-text colour (only
     -drawTableViewRow: does). This hook runs for every row of the
     outline column, before its data cell draws: set the colour each
     time, from the cell's own colour kept aside. TOK-13 needs it (white
     on #0C4752); elsewhere the highlight text is ink. */
  if ([dataCell isKindOfClass: [NSTextFieldCell class]])
    {
      static char croPlainText;
      NSTextFieldCell *tc = (NSTextFieldCell *)dataCell;
      NSColor *plain = objc_getAssociatedObject(tc, &croPlainText);

      if (plain == nil)
        {
          plain = [tc textColor] ? [tc textColor] : [NSColor controlTextColor];
          objc_setAssociatedObject(tc, &croPlainText, plain, OBJC_ASSOCIATION_RETAIN);
        }
      [tc setTextColor: [outlineView isRowSelected: rowIndex]
                         ? [self colorNamed: @"highlightedTableRowTextColor" state: GSThemeNormalState]
                         : plain];
    }

  if ([delegate respondsToSelector: @selector(outlineView:willDisplayOutlineCell:forTableColumn:item:)])
    [delegate outlineView: outlineView willDisplayOutlineCell: imageCell forTableColumn: tb item: item];

  if ([imageCell image] == nil)
    {
      drawingRect.origin.x += indent;
      drawingRect.size.width -= indent;
      return drawingRect;
    }
  imageRect.size.width = size.width;
  imageRect.size.height = size.height + 5;
  if ([imageCell image] != placeholder)
    [imageCell drawWithFrame: imageRect inView: outlineView];
  else if (expandable)
    {
      BOOL fl = [outlineView isFlipped];
      CGFloat cx = NSMidX(imageRect), cy = NSMidY(imageRect);
      CGFloat dy = fl ? 1 : -1;            /* +dy is down on screen */
      NSBezierPath *p = [NSBezierPath bezierPath];

      if (expanded)
        {
          [p moveToPoint: NSMakePoint(cx - 5, cy - dy * 2.5)];
          [p lineToPoint: NSMakePoint(cx, cy + dy * 2.5)];
          [p lineToPoint: NSMakePoint(cx + 5, cy - dy * 2.5)];
        }
      else
        {
          [p moveToPoint: NSMakePoint(cx - 2.5, cy - 5)];
          [p lineToPoint: NSMakePoint(cx + 2.5, cy)];
          [p lineToPoint: NSMakePoint(cx - 2.5, cy + 5)];
        }
      [p setLineWidth: 1.6];
      [p setLineCapStyle: NSRoundLineCapStyle];
      [p setLineJoinStyle: NSRoundLineJoinStyle];
      [CROInk(0.6) setStroke];
      [p stroke];
    }
  drawingRect.origin.x += indent + size.width + 5;
  drawingRect.size.width -= indent + size.width + 5;
  return drawingRect;
}

/* CMP-12: the combo box's list window (libs-gui's GSComboWindow) is an
 * NSBox with NSLineBorder, framed in controlDarkShadowColor. Cromatica
 * redraws that frame as a fine ink-24% edge; other boxes are stock. */
- (void) drawBoxInClipRect: (NSRect)clipRect
                   boxType: (NSBoxType)boxType
                borderType: (NSBorderType)borderType
                    inView: (NSBox *)box
{
  [super drawBoxInClipRect: clipRect boxType: boxType borderType: borderType inView: box];
  if (borderType == NSLineBorder && boxType != NSBoxCustom
      && [[box window] isKindOfClass: NSClassFromString(@"GSComboWindow")])
    {
      NSRect r = [box borderRect];
      [CRO(@"croContent") setFill];
      NSFrameRect(r);
      [CROInk(0.24) setFill];
      NSFrameRectWithWidthUsingOperation(r, 1.0, NSCompositeSourceOver);
    }
}

/* CMP-42 colour well: an ivory face with a 1 pt neutral edge (radius 3),
 * petrol edge while the well is active, and the user's colour inside its
 * own 1 pt neutral edge. The colour itself is never altered. */
- (NSRect) drawColorWellBorder: (NSColorWell *)well
                    withBounds: (NSRect)bounds
                      withClip: (NSRect)clipRect
{
  NSRect r = bounds;

  if ([well isBordered])
    {
      NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(bounds, 0.5, 0.5)
                                                        xRadius: 3 yRadius: 3];
      BOOL on = [[well cell] isHighlighted] || [well isActive];

      [([well isEnabled] ? CRO(@"croIvoryFace") : CRO(@"croFieldDisabled")) setFill];
      [p fill];
      if (on)
        {
          /* 1.5 pt kept inside the frame: 0.75 in */
          p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(bounds, 0.75, 0.75)
                                              xRadius: 3 yRadius: 3];
          [CRO(@"croPetrolFace") setStroke];
          [p setLineWidth: 1.5];
        }
      else
        [CROInk(0.24) setStroke];
      [p stroke];
      r = NSInsetRect(bounds, 6, 6);
    }
  if ([well isEnabled])
    {
      [CROInk(0.24) setFill];
      NSFrameRectWithWidthUsingOperation(r, 1, NSCompositeSourceOver);
      r = NSInsetRect(r, 1, 1);
    }
  return r;
}

/* CMP-42 image well: a recessed neutral edge (the CMP-13 field edge and
 * inset shadow round the content colour) for the grey-bezel and groove
 * styles; photo and button frames stay stock. */
- (void) drawBorderForImageFrameStyle: (NSImageFrameStyle)frameStyle
                                frame: (NSRect)frame
                                 view: (NSView *)view
{
  NSBezierPath *p;
  BOOL fl = [view isFlipped];

  if (frameStyle != NSImageFrameGrayBezel && frameStyle != NSImageFrameGroove)
    {
      [super drawBorderForImageFrameStyle: frameStyle frame: frame view: view];
      return;
    }
  p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(frame, 0.5, 0.5) xRadius: 3 yRadius: 3];
  [CRO(@"croContent") setFill];
  [p fill];
  [NSGraphicsContext saveGraphicsState];
  [p addClip];
  [CROInk(0.10) setFill];
  NSRectFillUsingOperation(NSMakeRect(NSMinX(frame), fl ? NSMinY(frame) + 1 : NSMaxY(frame) - 2,
                                      NSWidth(frame), 1), NSCompositeSourceOver);
  [CROInk(0.04) setFill];
  NSRectFillUsingOperation(NSMakeRect(NSMinX(frame), fl ? NSMinY(frame) + 2 : NSMaxY(frame) - 3,
                                      NSWidth(frame), 1), NSCompositeSourceOver);
  [NSGraphicsContext restoreGraphicsState];
  [CROInk(0.24) setStroke];
  [p setLineWidth: 1];
  [p stroke];
}

/* CMP-25/26: a bezelled scroll view (tables, lists, text) gets the
 * CMP-13 edge instead of the stock grey bevel: super draws (it places
 * the rule beside the scroller), then the bezel ring is repainted, a
 * 1 pt edge outside and the content colour within. */
- (void) drawScrollViewRect: (NSRect)rect inView: (NSView *)view
{
  NSRect b = [view bounds];
  NSSize ring = [self sizeForBorderType: NSBezelBorder];
  NSInteger i;
  NSBezierPath *keep = nil;

  /* CMP-25: no rule beside a scroller with nothing to scroll (it draws
     nothing, see croScrollerIsOpaque): super's 1 pt inner rule is
     clipped away there, unless it lies on the outer border. */
  if ([view isKindOfClass: [NSScrollView class]]
      && ![[NSUserDefaults standardUserDefaults] boolForKey: @"GSScrollViewNoInnerBorder"])
    {
      NSScrollView *sv = (NSScrollView *)view;
      CGFloat w = [NSScroller scrollerWidth];
      BOOL bordered = [sv borderType] != NSNoBorder;
      NSRect cut[2];
      int n = 0, k;

      if ([sv hasVerticalScroller] && CromaticaScrollerDisabled([sv verticalScroller]))
        {
          NSRect f = [[sv verticalScroller] frame];
          NSInterfaceStyle st = NSInterfaceStyleForKey(@"NSScrollViewInterfaceStyle", nil);
          CGFloat x = (st == NSMacintoshInterfaceStyle || st == NSWindows95InterfaceStyle)
            ? NSMinX(f) - 1.0 : NSMinX(f) + w;

          if (!bordered || (x > NSMinX(b) && x + 1.0 < NSMaxX(b)))
            cut[n++] = NSMakeRect(x, NSMinY(f), 1.0, NSHeight(f));
        }
      if ([sv hasHorizontalScroller] && CromaticaScrollerDisabled([sv horizontalScroller]))
        {
          NSRect f = [[sv horizontalScroller] frame];
          CGFloat y = [sv isFlipped] ? NSMinY(f) - 1.0 : NSMinY(f) + w + 1.0;

          if (!bordered || (y > NSMinY(b) && y + 1.0 < NSMaxY(b)))
            cut[n++] = NSMakeRect(NSMinX(f), y, NSWidth(f), 1.0);
        }
      if (n > 0)
        {
          keep = [NSBezierPath bezierPathWithRect: b];
          for (k = 0; k < n; k++)
            [keep appendBezierPathWithRect: cut[k]];
          [keep setWindingRule: NSEvenOddWindingRule];
        }
    }
  if (keep != nil)
    {
      [NSGraphicsContext saveGraphicsState];
      [keep addClip];
      [super drawScrollViewRect: rect inView: view];
      [NSGraphicsContext restoreGraphicsState];
    }
  else
    [super drawScrollViewRect: rect inView: view];
  if (![view isKindOfClass: [NSScrollView class]]
      || [(NSScrollView *)view borderType] != NSBezelBorder)
    return;
  [CRO(@"croContent") setFill];
  for (i = 1; i < (NSInteger)MAX(ring.width, ring.height); i++)
    NSFrameRect(NSInsetRect(b, i, i));
  [[self colorNamed: @"NSScrollView" state: GSThemeNormalState] setFill];
  NSFrameRect(b);
}

/* CMP-10 pop-up button: a junction of an ivory value region and a
 * 38 pt petrol opener region sharing one silhouette, with a white
 * chevron (s = 0.16 H, stroke 1.7, round). The stock nibble image is
 * replaced by a transparent ThemeImage so the cell keeps its layout. */
- (void) drawPopUpBezel: (NSRect)frame
                   cell: (NSPopUpButtonCell *)cell
                   view: (NSView *)view
                  state: (CromaticaSurfaceState)s
{
  BOOL fl = [view isFlipped];
  NSRect body = frame;
  CGFloat opener = MIN(38, floor(NSWidth(frame) / 3));
  NSRect openerClip;
  CromaticaSurfaceState os = (s == CromaticaDisabled) ? CromaticaDisabled
                           : (s == CromaticaPressed || s == CromaticaHover ? s : CromaticaNormal);

  [[self painter] paintFamily: @"ivory" state: s inRect: frame flipped: fl pressable: YES];
  /* An icon-only pull-down (a header's ⋯, Trellis <button kind="menu"
   * icon=> without a title) is an icon button: no opener, no chevron;
   * the cell draws its icon. */
  if ([cell pullsDown] && [[cell title] length] == 0 && [cell numberOfItems] > 0
      && [[cell itemAtIndex: 0] image] != nil)
    return;

  /* The painter keeps 2 pt below the surface for its shadow. */
  body.size.height -= 2.0;
  if (!fl)
    body.origin.y += 2.0;
  openerClip = NSMakeRect(NSMaxX(body) - opener, NSMinY(frame), opener + 1, NSHeight(frame));

  if (croRectIsDrawn(openerClip))
    {
      [NSGraphicsContext saveGraphicsState];
      NSRectClip(openerClip);
      [[self painter] paintFamily: @"petrol" state: croColouredState(view, os) inRect: body flipped: fl pressable: NO];
      [NSGraphicsContext restoreGraphicsState];
    }

  {
    CGFloat H = NSHeight(body), sz = round(0.16 * H * 2) / 2;
    CGFloat cx = NSMaxX(body) - opener / 2, cy = NSMidY(body);
    CGFloat dir = fl ? 1 : -1;           /* chevron points down on screen */
    NSBezierPath *c = [NSBezierPath bezierPath];

    [c moveToPoint: NSMakePoint(cx - sz, cy - dir * sz / 2)];
    [c lineToPoint: NSMakePoint(cx, cy + dir * sz / 2)];
    [c lineToPoint: NSMakePoint(cx + sz, cy - dir * sz / 2)];
    [c setLineWidth: 1.7];
    [c setLineCapStyle: NSRoundLineCapStyle];
    [c setLineJoinStyle: NSRoundLineJoinStyle];
    [(s == CromaticaDisabled ? [CRO(@"croOnColour") colorWithAlphaComponent: 0.78]
      : croWindowInactive(view) ? [[self painter] labelColorForFamily: @"petrol" state: CromaticaInactive]
      : CRO(@"croOnColour")) setStroke];
    [c stroke];
  }
}

/* CMP-07 segmented control as a junction group (CMP-06): one silhouette
 * over the whole control, cut by GEO-03 seams (a = min(0.40H, 18))
 * centred on the segment boundaries, so each label stays centred in its
 * region. Each segment fills its own region (ivory, or petrol when
 * selected) and strokes the halves of its two seams that fall inside it,
 * so a partial redraw never leaves half a seam. The seams: an ink line
 * between ivory regions (TOK-07m); a light edge on the coloured side
 * plus a darker line where a coloured region meets (TOK-07k/l). Outside
 * -drawSegment:..., where the segment is unknown, columns are clipped
 * straight (FB-05). */
/* A segment's family: its Trellis tone when the control has one (the
 * action bar's per-command colours, -[TRActionBar trellisToneForSegment:]),
 * else petrol when selected and ivory otherwise. Tones map as the pack's
 * tags do. */
/* A view switcher (select-one or select-any) rather than an action bar
   (momentary commands). */
static BOOL
croSegIsSwitcher(NSSegmentedCell *c)
{
  NSSegmentSwitchTracking m = [c trackingMode];
  return m == NSSegmentSwitchTrackingSelectOne || m == NSSegmentSwitchTrackingSelectAny;
}

/* Top-bar prototype (top-bar-1229): a view switcher may show its selected
   segment in a family chosen by what it switches (Daniel #13917, relayed;
   #13922: vanilla Trellis, styling in the pack). Trellis's <view-switcher
   kind="scope"> (which items: Mine | Everyone) and kind="view" (how they
   are shown: Table | List) reach the control as -tr-theme-style from
   Cromatica's pack kinds: CromaticaSwitchScope -> olive, CromaticaSwitchView
   -> aubergine. No app colour hints or label matching. Off by default
   (CMP-07 / TOK-04.control: petrol) until Daniel amends the spec;
   CromaticaSwitcherTones YES turns it on. */
static BOOL
croSwitcherTonesOn(void)
{
  return [[NSUserDefaults standardUserDefaults] boolForKey: @"CromaticaSwitcherTones"];
}

static NSString *
croSwitcherFamily(NSView *view)
{
  NSString *st = nil;

  if (!croSwitcherTonesOn() || ![view respondsToSelector: @selector(GSThemeStyle)])
    return nil;
  st = [(id)view GSThemeStyle];
  if ([st isEqualToString: @"CromaticaSwitchScope"])
    return @"olive";
  if ([st isEqualToString: @"CromaticaSwitchView"])
    return @"aubergine";
  return nil;
}

/* Segment i's command tone (action bars: -trellisToneForSegment:). */
static NSString *
croSegTone(NSView *view, NSInteger i)
{
  SEL toneSel = @selector(trellisToneForSegment:);
  id tone = nil;

  if ([view respondsToSelector: toneSel])
    tone = ((id (*)(id, SEL, NSInteger))[view methodForSelector: toneSel])(view, toneSel, i);
  return [tone isKindOfClass: [NSString class]] ? tone : nil;
}

static NSString *
croSegFamily(NSSegmentedCell *c, NSView *view, NSInteger i)
{
  static NSDictionary *tones = nil;
  NSString *f;

  if (tones == nil)
    tones = RETAIN(([NSDictionary dictionaryWithObjectsAndKeys:
      @"ivory", @"neutral", @"petrol", @"info", @"petrol", @"accent",
      @"olive", @"success", @"saffron", @"warning", @"cinnabar", @"error",
      @"aubergine", @"draft", @"aubergine", @"attention", nil]));
  if (croSegIsSwitcher(c))
    {
      /* A switcher's family colours only its selected segment. */
      if (![c isSelectedForSegment: i])
        return @"ivory";
      f = croSwitcherFamily(view);
      return f != nil ? f : @"petrol";
    }
  f = [tones objectForKey: croSegTone(view, i)];
  if (f != nil)
    return f;
  return [c isSelectedForSegment: i] ? @"petrol" : @"ivory";
}

/* A toned segment (an action-bar command) shows its selection as pressed.
   A view switcher's tone is its selection colour, not a command colour. */
static BOOL
croSegToned(NSView *view, NSInteger i)
{
  SEL toneSel = @selector(trellisToneForSegment:);
  if ([view isKindOfClass: [NSSegmentedControl class]]
      && croSegIsSwitcher([(NSSegmentedControl *)view cell]))
    return NO;
  return [view respondsToSelector: toneSel]
    && ((id (*)(id, SEL, NSInteger))[view methodForSelector: toneSel])(view, toneSel, i) != nil;
}

/* Segment i's region: a point at group x, y-down from the painted top. */
#define CROSEG_P(X, Y) NSMakePoint(NSMinX(group) + (X), fl ? top + (Y) : top - (Y))
static NSBezierPath *
croSegRegion(NSRect group, CGFloat top, BOOL fl, CGFloat H, CGFloat a,
             CGFloat left, CGFloat right, BOOL first, BOOL last)
{
  NSBezierPath *p = [NSBezierPath bezierPath];

  if (first)
    [p moveToPoint: CROSEG_P(-8, -6)];
  else
    {
      [p moveToPoint: CROSEG_P(left + a, -6)];
      [p lineToPoint: CROSEG_P(left + a, 0)];
    }
  if (last)
    {
      [p lineToPoint: CROSEG_P(right + 8, -6)];
      [p lineToPoint: CROSEG_P(right + 8, H + 8)];
    }
  else
    {
      [p lineToPoint: CROSEG_P(right + a, -6)];
      [p lineToPoint: CROSEG_P(right + a, 0)];
      [p curveToPoint: CROSEG_P(right - a, H)
        controlPoint1: CROSEG_P(right + a, 0.33 * H) controlPoint2: CROSEG_P(right - a, 0.67 * H)];
      [p lineToPoint: CROSEG_P(round(NSMinX(group) + right - a) - NSMinX(group), H)];
      [p lineToPoint: CROSEG_P(round(NSMinX(group) + right - a) - NSMinX(group), H + 8)];
    }
  if (first)
    [p lineToPoint: CROSEG_P(-8, H + 8)];
  else
    {
      [p lineToPoint: CROSEG_P(round(NSMinX(group) + left - a) - NSMinX(group), H + 8)];
      [p lineToPoint: CROSEG_P(round(NSMinX(group) + left - a) - NSMinX(group), H)];
      [p lineToPoint: CROSEG_P(left - a, H)];
      [p curveToPoint: CROSEG_P(left + a, 0)
        controlPoint1: CROSEG_P(left - a, 0.67 * H) controlPoint2: CROSEG_P(left + a, 0.33 * H)];
    }
  [p closePath];
  return p;
}

static NSBezierPath *
croSegSeam(NSRect group, CGFloat top, BOOL fl, CGFloat H, CGFloat a, CGFloat m, CGFloat dx)
{
  NSBezierPath *p = [NSBezierPath bezierPath];

  [p moveToPoint: CROSEG_P(m + a + dx, 0)];
  [p curveToPoint: CROSEG_P(m - a + dx, H)
    controlPoint1: CROSEG_P(m + a + dx, 0.33 * H) controlPoint2: CROSEG_P(m - a + dx, 0.67 * H)];
  return p;
}
#undef CROSEG_P

- (void) drawSegmentedControlSegment: (NSCell *)cell
                           withFrame: (NSRect)cellFrame
                              inView: (NSView *)controlView
                               style: (NSSegmentStyle)style
                               state: (GSThemeControlState)state
                         roundedLeft: (BOOL)roundedLeft
                        roundedRight: (BOOL)roundedRight
{
  NSRect b = [controlView bounds];
  NSRect group = NSMakeRect(NSMinX(b), NSMinY(cellFrame), NSWidth(b), NSHeight(cellFrame));
  BOOL fl = [controlView isFlipped];
  BOOL selected = (state == GSThemeSelectedState || state == GSThemeSelectedFirstResponderState);
  BOOL enabled = [cell isEnabled];
  CromaticaSurfaceState s = !enabled ? CromaticaDisabled
                          : (state == GSThemeHighlightedState ? CromaticaPressed : CromaticaNormal);
  NSString *family = selected ? @"petrol" : @"ivory";
  NSInteger seg = croDrawingSegment;

  if (selected)
    s = croColouredState(controlView, s);
  NSRect column = cellFrame;

  /* Columns run edge to edge of the group at the ends. */
  if (roundedLeft)
    column = NSMakeRect(NSMinX(group), NSMinY(column), NSMaxX(column) - NSMinX(group), NSHeight(column));
  if (roundedRight)
    column.size.width = NSMaxX(group) - NSMinX(column);

  if (seg >= 0 && [cell isKindOfClass: [NSSegmentedCell class]]
      && [(NSSegmentedCell *)cell segmentCount] > 0)
    {
      NSSegmentedCell *c = (NSSegmentedCell *)cell;
      NSInteger n = [c segmentCount];
      CGFloat sum = 0;
      NSInteger j;

      /* The group is the segments, not the control, when they have set
         widths that stop short of its frame. */
      for (j = 0; j < n && sum >= 0; j++)
        sum = [c widthForSegment: j] > 0 ? sum + [c widthForSegment: j] : -1;
      if (sum > 0 && sum < NSWidth(group))
        group.size.width = sum;
      CGFloat H = NSHeight(group) - 2.0;     /* the painter keeps 2 pt for the shadow */
      CGFloat a = MIN(0.40 * H, 18);
      CGFloat top = fl ? NSMinY(group) : NSMaxY(group);
      CGFloat left = NSMinX(cellFrame) - NSMinX(group), right = NSMaxX(cellFrame) - NSMinX(group);
      BOOL hc = CromaticaIsHighContrast();
      NSBezierPath *region = croSegRegion(group, top, fl, H, a, left, right,
                                          seg == 0, seg == n - 1);
      NSRect painted = group;
      NSInteger k;

      family = croSegFamily(c, controlView, seg);
      if (selected && enabled && croSegToned(controlView, seg))
        s = CromaticaPressed;
      /* INA-01: every coloured region mutes in an inactive window, not
         only the selected one, so a toned (action-bar) command's plane
         matches the inactive ink label -drawSegment:... gives it (Mail,
         2026-12-28: ink labels on dark planes behind another window). */
      if (![family isEqualToString: @"ivory"])
        s = croColouredState(controlView, s);
      if (!croRectIsDrawn(NSInsetRect(cellFrame, -a - 2, -6)))
        return;
      painted.size.height -= 2.0;
      if (!fl)
        painted.origin.y += 2.0;

      [[self painter] paintFamily: family state: s inRect: group flipped: fl pressable: YES
                             clip: region];

      /* both adjacent seams, each only inside this region */
      [NSGraphicsContext saveGraphicsState];
      [[CromaticaPainter silhouetteInRect: painted flipped: fl] addClip];
      [region addClip];
      for (k = 0; k < 2; k++)
        {
          NSInteger l = seg - 1 + k;            /* seam between l and l+1 */
          CGFloat m = k == 0 ? left : right;
          NSString *lf, *rf;
          BOOL coloured;

          if (l < 0 || l + 1 >= n)
            continue;
          lf = croSegFamily(c, controlView, l);
          rf = croSegFamily(c, controlView, l + 1);
          coloured = ![lf isEqualToString: @"ivory"] || ![rf isEqualToString: @"ivory"];
          if (coloured && !hc && enabled)
            {
              BOOL rightColoured = ![rf isEqualToString: @"ivory"];
              NSBezierPath *light = croSegSeam(group, top, fl, H, a, m, rightColoured ? 0.6 : -0.6);
              [light setLineWidth: 1];
              [[NSColor colorWithCalibratedRed: 1.0 green: 246 / 255.0 blue: 226 / 255.0 alpha: 0.35] setStroke];
              [light stroke];
              [CROInk(0.20) setStroke];
            }
          else
            [CROInk(hc ? 1.0 : 0.16) setStroke];
          {
            NSBezierPath *seam = croSegSeam(group, top, fl, H, a, m, 0);
            [seam setLineWidth: 1];
            [seam stroke];
          }
        }
      [NSGraphicsContext restoreGraphicsState];

      /* CMP-06: the marked segment's focus ring, inside its region; only
         while its window is key, as for every other ring (ST-06): an
         inactive window showed the ring around a muted segment (Daniel,
         2026-12-30, #14892) */
      if ([controlView isKindOfClass: [NSSegmentedControl class]]
          && [[controlView window] isKeyWindow]
          && [controlView respondsToSelector: @selector(trellisFocusedSegment)])
        {
          NSInteger f = ((NSInteger (*)(id, SEL))[controlView methodForSelector: @selector(trellisFocusedSegment)])
                          (controlView, @selector(trellisFocusedSegment));
          if (f == seg)
            croSegFocusRing((NSSegmentedControl *)controlView, f,
                            NSMakeRect(NSMinX(b), NSMinY(cellFrame), NSWidth(b), NSHeight(cellFrame)), fl);
        }
      return;
    }

  /* FB-05: straight columns */
  if (croRectIsDrawn(column))
    {
      [NSGraphicsContext saveGraphicsState];
      NSRectClip(column);
      [[self painter] paintFamily: family
                            state: s
                           inRect: group
                          flipped: fl
                        pressable: YES];
      [NSGraphicsContext restoreGraphicsState];
    }

  if (!roundedLeft)
    {
      CGFloat top = fl ? NSMinY(group) + 4 : NSMinY(group) + 6;
      [CROInk(selected ? 0.0 : 0.16) setFill];
      NSRectFillUsingOperation(NSMakeRect(NSMinX(cellFrame), top, 1, NSHeight(group) - 10),
                               NSCompositeSourceOver);
    }
}


/* CMP-28 browser: each column is a CMP-26 list: content-colour rows (not
 * the matrix's control background), the CMP-26 selection (#C9E3DF in the
 * focused column, the inactive #E1E3DD elsewhere), and the outline view's
 * 10 pt chevron (stroke 1.6, ink 60%) in place of the branch image. The
 * stock code still draws the image and title, on a frame that leaves the
 * chevron its room. */
- (void) drawBrowserInteriorWithFrame: (NSRect)cellFrame
                             withCell: (NSBrowserCell *)cell
                               inView: (NSView *)controlView
                            withImage: (NSImage *)theImage
                       alternateImage: (NSImage *)alternateImage
                        isHighlighted: (BOOL)isHighlighted
                                state: (int)state
                               isLeaf: (BOOL)isLeaf
{
  BOOL sel = isHighlighted || state;
  BOOL focused = [[controlView window] firstResponder] == controlView;
  NSRect body = cellFrame;

  if (sel)
    [(focused ? [NSColor selectedControlColor] : [NSColor secondarySelectedControlColor]) setFill];
  else
    [CRO(@"croContent") setFill];
  NSRectFill(cellFrame);

  if (!isLeaf)
    {
      /* points right whichever way the view is flipped */
      CGFloat cx = NSMaxX(cellFrame) - 10, cy = NSMidY(cellFrame);
      NSBezierPath *p = [NSBezierPath bezierPath];

      [p moveToPoint: NSMakePoint(cx - 2.5, cy - 5)];
      [p lineToPoint: NSMakePoint(cx + 2.5, cy)];
      [p lineToPoint: NSMakePoint(cx - 2.5, cy + 5)];
      [p setLineWidth: 1.6];
      [p setLineCapStyle: NSRoundLineCapStyle];
      [p setLineJoinStyle: NSRoundLineJoinStyle];
      [CROInk(sel ? 0.8 : 0.6) setStroke];
      [p stroke];
      body.size.width -= 20;
    }
  /* the stock code without its branch image or highlight fill */
  [super drawBrowserInteriorWithFrame: body
                             withCell: cell
                               inView: controlView
                            withImage: theImage
                       alternateImage: alternateImage
                        isHighlighted: NO
                                state: 0
                               isLeaf: YES];
}

/* CMP-08 tabs (top tabs only; side and bottom stay native): a junction
 * group 32 pt high, each region its label + 2 x 20. Unselected regions are
 * ivory, the selected one petrol (the control accent), with a 1 pt seam
 * between two ivory regions (TOK-07m). The panel below is content colour
 * with the content rule as its border. libs-gui hit-tests the rect each
 * item's -drawLabel:inRect: records, so that still runs, under an empty
 * clip, and the theme draws the label itself (Medium, ink or on-colour). */
static BOOL
cromaticaTopTabs(NSTabViewType t)
{
  return t == NSTopTabsBezelBorder;
}

- (CGFloat) tabHeightForType: (NSTabViewType)type
{
  return cromaticaTopTabs(type) ? 32 : [super tabHeightForType: type];
}

- (void) drawTabViewBezelRect: (NSRect)r
                  tabViewType: (NSTabViewType)type
                       inView: (NSView *)view
{
  if (!cromaticaTopTabs(type))
    {
      [super drawTabViewBezelRect: r tabViewType: type inView: view];
      return;
    }
  [CRO(@"croContent") setFill];
  NSRectFill(r);
  [CRO(@"croRuleStrong") setStroke];
  [NSBezierPath setDefaultLineWidth: 1.0];
  [NSBezierPath strokeRect: NSInsetRect(r, 0.5, 0.5)];
}

- (void) drawTabViewRect: (NSRect)rect
                  inView: (NSView *)view
               withItems: (NSArray *)items
            selectedItem: (NSTabViewItem *)selected
{
  NSTabView *tv = (NSTabView *)view;
  NSTabViewType type = [tv tabViewType];
  NSRect b = [view bounds];
  BOOL fl = [view isFlipped];
  BOOL truncate = [tv allowsTruncatedLabels];
  CGFloat h = [self tabHeightForType: type], x = NSMinX(b), total = 0;
  NSFont *font = [NSFont fontWithName: @"CromaticaSans-Medium" size: 14] ?: [tv font];
  NSUInteger i, n = [items count];
  CGFloat widths[n > 0 ? n : 1];
  NSRect group;
  CGFloat H, a, top;
  NSBezierPath *sil;
  BOOL hc = CromaticaIsHighContrast();

  if (!cromaticaTopTabs(type) || n == 0)
    {
      [super drawTabViewRect: rect inView: view withItems: items selectedItem: selected];
      return;
    }
  [self drawTabViewBezelRect: [self tabViewBackgroundRectForBounds: b tabViewType: type]
                 tabViewType: type
                      inView: view];
  for (i = 0; i < n; i++)
    {
      widths[i] = ceil([[items objectAtIndex: i] sizeOfLabel: truncate].width) + 40;
      total += widths[i];
    }
  group = NSMakeRect(x, fl ? NSMinY(b) : NSMaxY(b) - h, MIN(total, NSWidth(b)), h);
  /* the painted surface: the painter keeps 2 pt below for its shadow */
  H = h - 2.0;
  a = MIN(0.40 * H, 18);
  top = fl ? NSMinY(group) : NSMaxY(group);
  {
    NSRect painted = group;
    painted.size.height -= 2.0;
    if (!fl)
      painted.origin.y += 2.0;
    sil = [CromaticaPainter silhouetteInRect: painted flipped: fl];
  }

  for (i = 0; i < n; i++)
    {
      NSTabViewItem *it = [items objectAtIndex: i];
      BOOL sel = ([it tabState] == NSSelectedTab);
      BOOL prevSel = i > 0 && [[items objectAtIndex: i - 1] tabState] == NSSelectedTab;
      NSRect col = NSMakeRect(x, NSMinY(group), widths[i], h);
      NSString *label = [it label];
      NSDictionary *attr;
      NSSize ls;

      if (n > 1 && croRectIsDrawn(NSInsetRect(col, -a - 2, -6)))
        {
          /* the region between this tab's two GEO-03 seams (as CMP-07) */
          CGFloat left = x - NSMinX(group), right = left + widths[i];
          NSBezierPath *region = croSegRegion(group, top, fl, H, a, left, right, i == 0, i == n - 1);
          int k;

          [[self painter] paintFamily: sel ? @"petrol" : @"ivory"
                                state: sel ? croColouredState([NSView focusView], CromaticaNormal) : CromaticaNormal
                               inRect: group
                              flipped: fl
                            pressable: YES
                                 clip: region];
          [NSGraphicsContext saveGraphicsState];
          [sil addClip];
          [region addClip];
          for (k = 0; k < 2; k++)
            {
              NSUInteger l = i - 1 + k;          /* seam between l and l+1 */
              CGFloat m = k == 0 ? left : right;
              BOOL coloured;
              NSBezierPath *seam;

              if ((k == 0 && i == 0) || (k == 1 && i == n - 1))
                continue;
              coloured = [[items objectAtIndex: l] tabState] == NSSelectedTab
                      || [[items objectAtIndex: l + 1] tabState] == NSSelectedTab;
              if (coloured && !hc)
                {
                  BOOL rightColoured = [[items objectAtIndex: l + 1] tabState] == NSSelectedTab;
                  NSBezierPath *light = croSegSeam(group, top, fl, H, a, m, rightColoured ? 0.6 : -0.6);
                  [light setLineWidth: 1];
                  [[NSColor colorWithCalibratedRed: 1.0 green: 246 / 255.0 blue: 226 / 255.0 alpha: 0.35] setStroke];
                  [light stroke];
                  [CROInk(0.20) setStroke];
                }
              else
                [CROInk(hc ? 1.0 : 0.16) setStroke];
              seam = croSegSeam(group, top, fl, H, a, m, 0);
              [seam setLineWidth: 1];
              [seam stroke];
            }
          [NSGraphicsContext restoreGraphicsState];
        }
      else if (croRectIsDrawn(col))
        {
          [NSGraphicsContext saveGraphicsState];
          NSRectClip(col);
          [[self painter] paintFamily: sel ? @"petrol" : @"ivory"
                                state: sel ? croColouredState([NSView focusView], CromaticaNormal) : CromaticaNormal
                               inRect: group
                              flipped: fl
                            pressable: YES];
          [NSGraphicsContext restoreGraphicsState];
        }
      (void)prevSel;

      /* record the hit rect without libs-gui's own label drawing */
      [NSGraphicsContext saveGraphicsState];
      NSRectClip(NSZeroRect);
      [it drawLabel: truncate inRect: col];
      [NSGraphicsContext restoreGraphicsState];

      attr = [NSDictionary dictionaryWithObjectsAndKeys:
                font, NSFontAttributeName,
                sel ? (croWindowInactive([NSView focusView])
                       ? [[self painter] labelColorForFamily: @"petrol" state: CromaticaInactive]
                       : CRO(@"croOnPetrol"))
                    : CRO(@"croInk"), NSForegroundColorAttributeName, nil];
      ls = [label sizeWithAttributes: attr];
      /* the painter keeps 2 pt below the surface for its shadow */
      [label drawAtPoint: NSMakePoint(NSMidX(col) - ls.width / 2,
                                      NSMidY(col) - ls.height / 2 + (fl ? -1 : 1))
          withAttributes: attr];
      x += widths[i];
    }
}

/* TOK-02.track: the recessed track shared by slider and progress bar,
 * #E4DDCD with an inset top shadow 0 1 2 rgba(60,45,30,.30). */
static void
drawRecessedTrack(NSRect t, CGFloat radius, BOOL flipped, BOOL enabled)
{
  NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: t xRadius: radius yRadius: radius];

  [(enabled ? CRO(@"croTrack") : CRO(@"croTrackDisabled")) setFill];
  [p fill];
  [NSGraphicsContext saveGraphicsState];
  [p addClip];
  [CROShadow(60/255.0, 45/255.0, 30/255.0, enabled ? 0.30 : 0.15) setFill];
  NSRectFillUsingOperation(NSMakeRect(NSMinX(t), flipped ? NSMinY(t) : NSMaxY(t) - 1.5,
                                      NSWidth(t), 1.5), NSCompositeSourceOver);
  [NSGraphicsContext restoreGraphicsState];
}

/* A petrol (or other family) fill inside a rounded track: the plane's
 * ramp, clipped to the track's shape so the leading cap follows it. */
- (void) fillTrack: (NSRect)t upTo: (NSRect)fill radius: (CGFloat)radius
            family: (NSString *)family flipped: (BOOL)fl enabled: (BOOL)enabled
{
  if (NSIsEmptyRect(fill))
    return;
  [NSGraphicsContext saveGraphicsState];
  [[NSBezierPath bezierPathWithRoundedRect: t xRadius: radius yRadius: radius] addClip];
  NSRectClip(fill);
  {
    NSGradient *g = [[self painter] rampForFamily: family
                                            state: enabled ? croColouredState([NSView focusView], CromaticaNormal)
                                                           : CromaticaDisabled];
    /* not -drawInRect:angle:, whose own save would square the rounded
       clip (cairo widens a curved clip when the state is saved) */
    if ([g respondsToSelector: @selector(_drawInRect:angle:)])
      [(id)g _drawInRect: t angle: fl ? 90 : -90];
    else
      [g drawInRect: t angle: fl ? 90 : -90];
  }
  [NSGraphicsContext restoreGraphicsState];
}

/* CMP-21 slider (linear, horizontal or vertical): a 6 pt recessed track,
 * petrol from the minimum to the thumb centre; the thumb is a 16 x 18
 * compact ivory silhouette with a drop shadow. */
- (void) drawSliderBorderAndBackground: (NSBorderType)aType
                                 frame: (NSRect)cellFrame
                                inCell: (NSCell *)cell
                          isHorizontal: (BOOL)horizontal
{
  NSSliderCell *sc = (NSSliderCell *)cell;
  NSView *v = [cell controlView];
  BOOL fl = [v isFlipped];
  NSRect t, k, fill;

  if ([sc sliderType] != NSLinearSlider)
    {
      [super drawSliderBorderAndBackground: aType frame: cellFrame inCell: cell isHorizontal: horizontal];
      return;
    }
  k = [sc knobRectFlipped: fl];
  /* The argument isn't reliable here; the frame's shape is. */
  horizontal = NSWidth(cellFrame) >= NSHeight(cellFrame);
  if (horizontal)
    {
      t = NSMakeRect(NSMinX(cellFrame) + 2, floor(NSMidY(cellFrame) - 3), NSWidth(cellFrame) - 4, 6);
      fill = NSMakeRect(NSMinX(t), NSMinY(t), NSMidX(k) - NSMinX(t), NSHeight(t));
    }
  else
    {
      t = NSMakeRect(floor(NSMidX(cellFrame) - 3), NSMinY(cellFrame) + 2, 6, NSHeight(cellFrame) - 4);
      fill = fl ? NSMakeRect(NSMinX(t), NSMidY(k), NSWidth(t), NSMaxY(t) - NSMidY(k))
                : NSMakeRect(NSMinX(t), NSMinY(t), NSWidth(t), NSMidY(k) - NSMinY(t));
    }
  (void)fill;   /* the knob isn't placed yet: the fill is drawn in -drawBarInside: */
  drawRecessedTrack(t, 3, fl, [cell isEnabled]);
}

- (void) drawBarInside: (NSRect)rect inCell: (NSCell *)cell flipped: (BOOL)flipped
{
  NSSliderCell *sc = (NSSliderCell *)cell;
  NSRect cf, t, k, fill;
  BOOL horizontal;

  if ([sc sliderType] != NSLinearSlider)
    {
      [super drawBarInside: rect inCell: cell flipped: flipped];
      return;
    }
  /* The track itself was drawn with the border and background; here,
     once libs-gui has placed the knob, the petrol fill up to its centre. */
  cf = [[cell controlView] bounds];
  horizontal = NSWidth(cf) >= NSHeight(cf);
  k = [sc knobRectFlipped: flipped];
  if (horizontal)
    {
      t = NSMakeRect(NSMinX(cf) + 2, floor(NSMidY(cf) - 3), NSWidth(cf) - 4, 6);
      fill = NSMakeRect(NSMinX(t), NSMinY(t), NSMidX(k) - NSMinX(t), NSHeight(t));
    }
  else
    {
      t = NSMakeRect(floor(NSMidX(cf) - 3), NSMinY(cf) + 2, 6, NSHeight(cf) - 4);
      fill = flipped ? NSMakeRect(NSMinX(t), NSMidY(k), NSWidth(t), NSMaxY(t) - NSMidY(k))
                     : NSMakeRect(NSMinX(t), NSMinY(t), NSWidth(t), NSMidY(k) - NSMinY(t));
    }
  if (NSWidth(fill) > 0 && NSHeight(fill) > 0)
    [self fillTrack: t upTo: fill radius: 3 family: @"petrol" flipped: flipped enabled: [cell isEnabled]];
}

static void cromaticaDarkThumbRim(NSRect k, BOOL flipped);

- (void) drawKnobInCell: (NSCell *)cell
{
  NSSliderCell *sc = (NSSliderCell *)cell;
  NSView *v = [cell controlView];
  BOOL fl = [v isFlipped];
  NSRect k = [sc knobRectFlipped: fl];
  BOOL horizontal = NSWidth([v bounds]) >= NSHeight([v bounds]);
  NSRect r;
  NSShadow *sh = AUTORELEASE([NSShadow new]);
  CromaticaSurfaceState s = ![cell isEnabled] ? CromaticaDisabled
                          : ([cell isHighlighted] ? CromaticaPressed : CromaticaNormal);

  if ([sc sliderType] != NSLinearSlider)
    {
      [super drawKnobInCell: cell];
      return;
    }
  r = horizontal ? NSMakeRect(floor(NSMidX(k) - 8), floor(NSMidY(k) - 9), 16, 18)
                 : NSMakeRect(floor(NSMidX(k) - 9), floor(NSMidY(k) - 8), 18, 16);
  [NSGraphicsContext saveGraphicsState];
  [sh setShadowColor: CROShadow(59/255.0, 48/255.0, 36/255.0, s == CromaticaDisabled ? 0.14 : 0.32)];
  [sh setShadowBlurRadius: 2.0];
  [sh setShadowOffset: NSMakeSize(0, fl ? 1.0 : -1.0)];
  [sh set];
  [[NSColor whiteColor] setFill];
  [[CromaticaPainter silhouetteInRect: r flipped: fl] fill];
  [NSGraphicsContext restoreGraphicsState];
  [[self painter] paintFamily: @"ivory" state: s inRect: r flipped: fl pressable: NO];
  cromaticaDarkThumbRim(r, fl);
}

/* VER-30: in dark a graphite thumb on the recessed track measures about
 * 1.2:1, below the 3:1 non-text minimum. A 1 pt rim of dark ink at 45%
 * keeps the graphite face ("ivory never appears on dark") and lifts the
 * edge to 3.8:1 against the track. High contrast draws its own border. */
static void
cromaticaDarkThumbRim(NSRect k, BOOL flipped)
{
  if (!CromaticaIsDark() || CromaticaIsHighContrast())
    return;
  NSBezierPath *p = [CromaticaPainter silhouetteInRect: NSInsetRect(k, 0.5, 0.5) flipped: flipped];
  [p setLineWidth: 1.0];
  [[CRO(@"croInk") blendedColorWithFraction: 0.55 ofColor: CRO(@"croTrack")] setStroke];
  [p stroke];
}

/* The resize bar GNUstep draws when it decorates windows itself (no
 * window manager decoration). The spec has no bar: WIN-01a gives the frame
 * a plain outline. The 9 pt grab area stays (libs-gui hit-tests it) but is
 * painted as window surface: a hairline top rule (ink 12%, as the header's
 * bottom rule), the WIN-01a outline (ink 32%) at the bottom edge, and the
 * corner grips as two short ink-18% marks at the notch positions. */
- (void) drawResizeBarRect: (NSRect)r
{
  CGFloat h = [self resizebarHeight], notch = [self resizebarNotchWidth];
  NSColor *ink = CRO(@"croInk");

  [CRO(@"croWindow") setFill];
  NSRectFill(NSMakeRect(0, 0, NSWidth(r), h));
  [[ink colorWithAlphaComponent: 0.12] setFill];
  NSRectFillUsingOperation(NSMakeRect(0, h - 1, NSWidth(r), 1), NSCompositeSourceOver);
  [[ink colorWithAlphaComponent: 0.32] setFill];
  NSRectFillUsingOperation(NSMakeRect(0, 0, NSWidth(r), 1), NSCompositeSourceOver);
  if (NSWidth(r) >= notch * 2)
    {
      [[ink colorWithAlphaComponent: 0.18] setFill];
      NSRectFillUsingOperation(NSMakeRect(notch - 3, 2, 1, h - 4), NSCompositeSourceOver);
      NSRectFillUsingOperation(NSMakeRect(NSWidth(r) - notch + 2, 2, 1, h - 4), NSCompositeSourceOver);
    }
}

/* CMP-23 determinate bar: an 8 pt recessed track (radius 4) with a petrol
 * fill of width t·W; at t = 0 no fill. The spinner and the horizontal
 * indeterminate bar follow libs-gui's own animation count (the theme adds
 * no timer of its own). */
- (void) drawProgressIndicator: (NSProgressIndicator *)progress
                    withBounds: (NSRect)bounds
                      withClip: (NSRect)rect
                       atCount: (int)count
                      forValue: (double)val
{
  BOOL fl = [progress isFlipped];
  NSRect t, fill;

  if ([progress style] == NSProgressIndicatorSpinningStyle)
    {
      /* CMP-23 spinner: 12 radial ink strokes, 1.5 pt, from r 4 to r 7
         (for a 16 pt spinner; scaled to the bounds), opacity ramping
         .15 to 1 behind the leading stroke. libs-gui's animation tick
         (1/12 s) advances one stroke, a turn a second. Reduced motion
         holds the ramp still. */
      CGFloat sc = MIN(NSWidth(bounds), NSHeight(bounds)) / 16.0;
      NSPoint c = NSMakePoint(NSMidX(bounds), NSMidY(bounds));
      int lead = [CromaticaMotion reduceMotion] ? 0 : ((count % 12) + 12) % 12;
      int i;

      for (i = 0; i < 12; i++)
        {
          /* stroke i sits at 12 o'clock + i·30° clockwise; the leading
             stroke is fully opaque, the one after it the faintest. */
          int age = ((lead - i) % 12 + 12) % 12;
          CGFloat a = 1.0 - age * (0.85 / 11.0);
          CGFloat ang = M_PI / 2 - i * (M_PI / 6) * (fl ? -1 : 1);
          NSBezierPath *p = [NSBezierPath bezierPath];

          [p moveToPoint: NSMakePoint(c.x + 4 * sc * cos(ang), c.y + (fl ? -1 : 1) * 4 * sc * sin(ang))];
          [p lineToPoint: NSMakePoint(c.x + 7 * sc * cos(ang), c.y + (fl ? -1 : 1) * 7 * sc * sin(ang))];
          [p setLineWidth: 1.5 * sc];
          [p setLineCapStyle: NSRoundLineCapStyle];
          [[CRO(@"croInk") colorWithAlphaComponent: a] setStroke];
          [p stroke];
        }
      return;
    }
  if ([progress isIndeterminate] && ![progress isVertical])
    {
      /* CMP-23 / MOT-06 indeterminate bar: a 0.28·W petrol segment
         travelling from -0.28·W to W in 1.2 s (14 ticks of 1/12 s),
         clipped to the track. Reduced motion: static alternating 8 pt
         marks. */
      NSRect tr = NSMakeRect(NSMinX(bounds), floor(NSMidY(bounds) - 4), NSWidth(bounds), 8);
      CGFloat W = NSWidth(tr), seg = 0.28 * W;

      drawRecessedTrack(tr, 4, fl, YES);
      [NSGraphicsContext saveGraphicsState];
      [[NSBezierPath bezierPathWithRoundedRect: tr xRadius: 4 yRadius: 4] addClip];
      if ([CromaticaMotion reduceMotion])
        {
          CGFloat x;
          [CRO(@"croPetrolMuted") setFill];
          for (x = NSMinX(tr); x < NSMaxX(tr); x += 16)
            NSRectFillUsingOperation(NSMakeRect(x, NSMinY(tr), 8, 8), NSCompositeSourceOver);
        }
      else
        {
          CGFloat ph = (((count % 14) + 14) % 14) / 14.0;
          NSRect sr = NSMakeRect(NSMinX(tr) - seg + ph * (W + seg), NSMinY(tr), seg, 8);
          [self fillTrack: tr upTo: NSIntersectionRect(sr, tr) radius: 4 family: @"petrol"
                  flipped: fl enabled: YES];
        }
      [NSGraphicsContext restoreGraphicsState];
      return;
    }
  if ([progress isIndeterminate])
    {
      [super drawProgressIndicator: progress withBounds: bounds withClip: rect atCount: count forValue: val];
      return;
    }
  if ([progress isVertical])
    {
      t = NSMakeRect(floor(NSMidX(bounds) - 4), NSMinY(bounds), 8, NSHeight(bounds));
      fill = t;
      fill.size.height = NSHeight(t) * MAX(0, MIN(1, val));
      if (fl)
        fill.origin.y = NSMaxY(t) - NSHeight(fill);
    }
  else
    {
      t = NSMakeRect(NSMinX(bounds), floor(NSMidY(bounds) - 4), NSWidth(bounds), 8);
      fill = t;
      fill.size.width = NSWidth(t) * MAX(0, MIN(1, val));
    }
  drawRecessedTrack(t, 4, fl, YES);
  if (val > 0)
    [self fillTrack: t upTo: fill radius: 4 family: @"petrol" flipped: fl enabled: YES];
}


/* ST-07: the default button's marker is the ring drawn in -drawButton:,
 * not GNUstep's return-arrow image; one left from before is removed. */
- (void) setKeyEquivalent: (NSString *)key
            forButtonCell: (NSButtonCell *)cell
{
  if ([cell image] == [NSImage imageNamed: @"common_ret"])
    {
      [cell setImage: nil];
      [cell setAlternateImage: nil];
    }
}

/* CMP-36: a toolbar that the header can't host (utility windows, the
 * stock chrome) gets its own row: TOK-02.toolbar2 and a bottom rule. */
- (void) drawToolbarRect: (NSRect)aRect
                   frame: (NSRect)viewFrame
              borderMask: (unsigned int)borderMask
{
  NSRect b = NSMakeRect(0, 0, NSWidth(viewFrame), NSHeight(viewFrame));
  NSGradient *g = AUTORELEASE([[NSGradient alloc] initWithStartingColor: CRO(@"croToolbarTop")
                                                            endingColor: CRO(@"croToolbarBottom")]);

  [g drawInRect: b angle: -90];
  [CROInk(CromaticaIsHighContrast() ? 1.0 : 0.12) set];
  /* the row always ends in its rule; GNUstep's border mask may omit it */
  NSRectFillUsingOperation(NSMakeRect(0, 0, NSWidth(b), 1), NSCompositeSourceOver);
  if (borderMask & GSToolbarViewTopBorder)
    NSRectFillUsingOperation(NSMakeRect(0, NSMaxY(b) - 1, NSWidth(b), 1), NSCompositeSourceOver);
}

/* ST-06 focus ring, normal or TOK-13 item 4. The ring's shape is the
 * silhouette in `r` (bordered buttons) or a radius-4 rect around `r`;
 * `inset` is where the normal 2 pt ring's centre line sits. High
 * contrast: a 3 pt ring in croFocus (black on light, white on dark)
 * with a 1.5 pt separator in the opposite colour just inside it. */
static void
cromaticaStrokeFocus(NSRect r, BOOL silhouette, BOOL flipped, CGFloat inset)
{
  NSBezierPath *(^shape)(CGFloat) = ^NSBezierPath *(CGFloat d) {
    return silhouette ? [CromaticaPainter silhouetteInRect: NSInsetRect(r, d, d) flipped: flipped offset: d]
                      : [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(r, d, d)
                                                        xRadius: 4 yRadius: 4];
  };
  NSBezierPath *p;

  if (!CromaticaIsHighContrast())
    {
      /* TOK-08k inset variant (GNUstep clips outside the frame): a 1.4 pt
         ring at the silhouette's edge with a 1.6 pt light separator just
         inside it (dark in the dark appearance, where the ring is light).
         `inset` is where the old 2 pt ring's centre sat, 1 pt in. */
      p = shape(inset - 0.3);
      [CRO(@"croFocus") setStroke];
      [p setLineWidth: 1.4];
      [p stroke];
      p = shape(inset + 1.2);
      [(CromaticaIsDark() ? CRO(@"croContent") : CRO(@"croOnColour")) setStroke];
      [p setLineWidth: 1.6];
      [p stroke];
      return;
    }
  p = shape(inset + 0.5);              /* 3 pt ring, outer edge where the 2 pt one's was */
  [CRO(@"croFocus") setStroke];
  [p setLineWidth: 3.0];
  [p stroke];
  p = shape(inset + 2.75);             /* 1.5 pt separator just inside */
  [(CromaticaIsDark() ? [NSColor blackColor] : [NSColor whiteColor]) setStroke];
  [p setLineWidth: 1.5];
  [p stroke];
}

/* Trellis focus-ring hook (Trellis d487dfa6): Trellis asks the theme to
 * draw the ring it lays over a focused control. Cromatica draws ST-06 on
 * the silhouette for bordered push buttons and popups (just inside the
 * ring view, which has the control's frame); a radius-4 ring otherwise. */
/* CMP-06 per-region focus: the ST-06 ring around one segment's region
 * of the group silhouette, drawn by the control itself; `frame` is the
 * control's group in its own coordinates. Each ring of cromaticaStrokeFocus is drawn in
 * two parts at the same inset d: the silhouette edge, clipped to the
 * region narrowed by d at each seam, and the seams themselves moved d
 * into the region, clipped to the silhouette inset by d. */
static void
croSegFocusRing(NSSegmentedControl *sc, NSInteger f, NSRect frame, BOOL fl)
{
  NSSegmentedCell *c = [sc cell];
  NSInteger n = [c segmentCount], j;
  NSRect g = croSegFocusRect(sc, frame, fl);
  CGFloat H = NSHeight(g), a = MIN(0.40 * H, 18);
  CGFloat top = fl ? NSMinY(g) : NSMaxY(g);
  CGFloat left = 0, right, w;
  BOOL hc = CromaticaIsHighContrast();
  CGFloat ds[2], widths[2];
  NSColor *cols[2];
  int k;

  /* Trellis's rect for the marked segment (bounds coordinates; auto
     widths share what is left equally, as libs-gui lays them out);
     else the set widths. */
  if ([sc respondsToSelector: @selector(trellisFocusRingRect)])
    {
      NSRect r = ((NSRect (*)(id, SEL))[sc methodForSelector: @selector(trellisFocusRingRect)])
                   (sc, @selector(trellisFocusRingRect));
      left = NSMinX(frame) + (NSMinX(r) - NSMinX([sc bounds])) - NSMinX(g);
      w = NSWidth(r);
    }
  else
    {
      for (j = 0; j < f; j++)
        left += [c widthForSegment: j];
      w = [c widthForSegment: f];
    }
  if (w <= 0 || w >= NSWidth(g) + 0.5)
    {
      cromaticaStrokeFocus(g, YES, fl, 1.0);
      return;
    }
  right = left + w;
  if (!hc)
    {
      ds[0] = 0.7; widths[0] = 1.4; cols[0] = CRO(@"croFocus");
      ds[1] = 2.2; widths[1] = 1.6;
      cols[1] = CromaticaIsDark() ? CRO(@"croContent") : CRO(@"croOnColour");
    }
  else
    {
      ds[0] = 1.5; widths[0] = 3.0; cols[0] = CRO(@"croFocus");
      ds[1] = 3.75; widths[1] = 1.5;
      cols[1] = CromaticaIsDark() ? [NSColor blackColor] : [NSColor whiteColor];
    }
  for (k = 0; k < 2; k++)
    {
      CGFloat d = ds[k];
      NSBezierPath *edge = [CromaticaPainter silhouetteInRect: NSInsetRect(g, d, d) flipped: fl offset: d];

      [cols[k] setStroke];
      [NSGraphicsContext saveGraphicsState];
      [croSegRegion(g, top, fl, H, a, f > 0 ? left + d : left, f < n - 1 ? right - d : right,
                    f == 0, f == n - 1) addClip];
      [edge setLineWidth: widths[k]];
      [edge stroke];
      [NSGraphicsContext restoreGraphicsState];

      [NSGraphicsContext saveGraphicsState];
      [[CromaticaPainter silhouetteInRect: NSInsetRect(g, d - widths[k] / 2, d - widths[k] / 2)
                                  flipped: fl offset: d - widths[k] / 2] addClip];
      if (f > 0)
        {
          NSBezierPath *p = croSegSeam(g, top, fl, H, a, left, d);
          [p setLineWidth: widths[k]];
          [p stroke];
        }
      if (f < n - 1)
        {
          NSBezierPath *p = croSegSeam(g, top, fl, H, a, right, -d);
          [p setLineWidth: widths[k]];
          [p stroke];
        }
      [NSGraphicsContext restoreGraphicsState];
    }
}

- (BOOL) drawTrellisFocusRingForView: (NSView *)target
                             inFrame: (NSRect)frame
                                view: (NSView *)ringView
{
  BOOL fl = [ringView isFlipped];

  if ([target isKindOfClass: [NSSegmentedControl class]]
      && [target respondsToSelector: @selector(trellisFocusedSegment)])
    {
      NSInteger f = ((NSInteger (*)(id, SEL))[target methodForSelector: @selector(trellisFocusedSegment)])
                      (target, @selector(trellisFocusedSegment));
      /* The control draws its own segment's ring (in
         -drawSegmentedControlSegment:...): Trellis frames its ring view
         on the marked segment's rect, which would clip the seams. */
      if (f >= 0 && f < [(NSSegmentedControl *)target segmentCount])
        return YES;
    }

  if ([target isKindOfClass: [NSButton class]] && [[(NSButton *)target cell] isBordered])
    {
      NSRect b = frame;
      b.size.height -= 2.0;               /* the painter's shadow room */
      if (!fl)
        b.origin.y += 2.0;
      cromaticaStrokeFocus(b, YES, fl, 1.0);
    }
  else if ([target isKindOfClass: [NSSegmentedControl class]])
    cromaticaStrokeFocus(croSegFocusRect((NSSegmentedControl *)target, frame, fl), YES, fl, 1.0);
  else
    cromaticaStrokeFocus(frame, NO, fl, 1.0);
  return YES;
}


/* MOT-05a: popup lists and pull-downs fade in, 120 ms ease-out. Alpha
 * goes to 0 before super orders the window front, so no frame shows
 * at full strength first. */
- (void) displayPopUpMenu: (NSMenuView *)mr
            withCellFrame: (NSRect)cellFrame
        controlViewWindow: (NSWindow *)cvWin
            preferredEdge: (NSRectEdge)edge
             selectedItem: (int)selectedItem
{
  NSWindow *w = [mr window];

  if (![CromaticaMotion reduceMotion])
    [w setAlphaValue: 0.0];
  [super displayPopUpMenu: mr withCellFrame: cellFrame controlViewWindow: cvWin
            preferredEdge: edge selectedItem: selectedItem];
  /* MOT-05a settle: the list starts 4 pt toward its opener and eases into
     place (screen y grows upward: an opener above means +4). */
  {
    CGFloat dy = (NSMidY([w frame]) < NSMidY([cvWin convertRectToScreen: cellFrame])) ? 4 : -4;
    [CromaticaMotion fadeInWindow: w duration: 120 settle: NSMakeSize(0, dy)];
  }
}

/* A mouse event moved into window w's coordinates (the same press,
 * addressed to w). */
static NSEvent *
croCtxRetarget(NSEvent *e, NSWindow *w)
{
  NSPoint p = [e locationInWindow];

  if ([e window] != nil && [e window] != w)
    p = [w convertScreenToBase: [[e window] convertBaseToScreen: p]];
  return [NSEvent mouseEventWithType: [e type] location: p
                       modifierFlags: [e modifierFlags] timestamp: [e timestamp]
                        windowNumber: [w windowNumber] context: [e context]
                         eventNumber: [e eventNumber] clickCount: [e clickCount]
                            pressure: [e pressure]];
}

static NSPoint
croCtxScreenPoint(NSEvent *e)
{
  return [e window] ? [[e window] convertBaseToScreen: [e locationInWindow]]
                    : [e locationInWindow];
}

/* A screen point in view v's coordinates (points, also when scaled). */
static NSPoint
croCtxViewPoint(NSView *v, NSPoint screen)
{
  return [v convertPoint: [[v window] convertScreenToBase: screen] fromView: nil];
}

/* MOT-05b: context menus fade in, 100 ms ease-out, started before any
 * tracking.
 *
 * MNU-04 context menus stay open after a click (mail-client, 2026-12-28).
 * GSTheme's own steps go straight into -[NSMenuView mouseDown:], whose
 * loop in the gnustep-cli libs-gui ends on any mouse-up, so the opening
 * click's release closed the menu at once (only the first menu after a
 * launch survived, when the release came before tracking started). Here
 * the opening press is followed first:
 *   - a drag of 4 pt or more hands over to the stock tracking: press,
 *     drag to an item, release chooses it, as before;
 *   - a release without a drag leaves the menu open; the next press
 *     inside it is tracked by the stock loop (its release chooses the
 *     item under it), a press outside closes the menu and is used up;
 *   - keys while open: Escape closes, Up and Down move the highlight,
 *     Return, Enter or Space chooses the highlighted item;
 *   - hover while open: the row under the pointer lights (not separators
 *     or disabled rows; none outside the menu). The pointer takes the
 *     highlight only once it has moved 1 pt or more, in points, from where
 *     it was last accepted, so small moves add up and a keyboard highlight
 *     stays until the pointer really moves (a key resets the reference).
 *     The window's earlier mouse-moved setting comes back on every exit. */
- (void) rightMouseDisplay: (NSMenu *)menu forEvent: (NSEvent *)theEvent
{
  NSMenuView *mv = [menu menuRepresentation];
  NSWindow *mw;
  NSPoint start = croCtxScreenPoint(theEvent);
  NSUInteger openMask = NSRightMouseUpMask | NSLeftMouseUpMask
    | NSRightMouseDraggedMask | NSLeftMouseDraggedMask
    | NSLeftMouseDownMask | NSRightMouseDownMask | NSKeyDownMask | NSAppKitDefinedMask
    | NSMouseMovedMask;
  NSEvent *e;
  NSInteger chosen = -1;
  BOOL hadMoved;
  NSPoint ref;

  if ([mv isHorizontal])
    return;
  [menu displayTransient];
  mw = [mv window];
  [CromaticaMotion fadeInWindow: mw duration: 100];

  hadMoved = [mw acceptsMouseMovedEvents];
  [mw setAcceptsMouseMovedEvents: YES];

  NS_DURING
  /* the opening press: a drag hands over, a release leaves it open */
  while (YES)
    {
      e = [NSApp nextEventMatchingMask: openMask untilDate: [NSDate distantFuture]
                                inMode: NSEventTrackingRunLoopMode dequeue: YES];
      if ([e type] == NSAppKitDefined)
        {
          [[e window] sendEvent: e];
          continue;
        }
      if ([e type] == NSRightMouseUp || [e type] == NSLeftMouseUp)
        break;
      if ([e type] == NSRightMouseDragged || [e type] == NSLeftMouseDragged)
        {
          NSPoint p = croCtxScreenPoint(e);

          if (fabs(p.x - start.x) + fabs(p.y - start.y) < 4)
            continue;
          [NSApp postEvent: e atStart: YES];
          [mw setAcceptsMouseMovedEvents: hadMoved];
          [mv mouseDown: theEvent];
          if ([menu isTransient])
            [menu closeTransient];
          NS_VOIDRETURN;
        }
      /* a pointer moving with no button down: the release came before the
         menu did (a web view takes a while to build one). An older move is
         from before the press. A pointer that stays still keeps this waiting,
         which does no harm: there's no row to light. */
      if ([e type] == NSMouseMoved && [e timestamp] < [theEvent timestamp])
        continue;
      /* a press or a key with no release first: the release went
         missing, so the menu is open and this is the next action */
      [NSApp postEvent: e atStart: YES];
      break;
    }

  /* open: wait for the next press or key; the pointer moves the highlight */
  ref = [mv convertPoint: [mw mouseLocationOutsideOfEventStream] fromView: nil];
  while ([menu isTransient] && [mw isVisible])
    {
      e = [NSApp nextEventMatchingMask: NSLeftMouseDownMask | NSRightMouseDownMask
                                        | NSKeyDownMask | NSAppKitDefinedMask
                                        | NSMouseMovedMask
                             untilDate: [NSDate distantFuture]
                                inMode: NSEventTrackingRunLoopMode dequeue: YES];
      if ([e type] == NSAppKitDefined)
        {
          [[e window] sendEvent: e];
          continue;
        }
      if ([e type] == NSMouseMoved)
        {
          NSPoint q = croCtxViewPoint(mv, croCtxScreenPoint(e));
          NSInteger i = -1;

          if (fabs(q.x - ref.x) < 1 && fabs(q.y - ref.y) < 1)
            continue;
          ref = q;
          if (NSPointInRect(q, [mv bounds]))
            i = [mv indexOfItemAtPoint: q];
          if (i >= 0 && ([[menu itemAtIndex: i] isSeparatorItem]
                         || ![[menu itemAtIndex: i] isEnabled]))
            i = -1;
          if (i != [mv highlightedItemIndex])
            [mv setHighlightedItemIndex: i];
          continue;
        }
      if ([e type] == NSKeyDown)
        {
          NSString *ch = [e charactersIgnoringModifiers];
          unichar c = [ch length] ? [ch characterAtIndex: 0] : 0;
          NSInteger n = [menu numberOfItems], i = [mv highlightedItemIndex], k;

          ref = [mv convertPoint: [mw mouseLocationOutsideOfEventStream] fromView: nil];
          if (c == 0x1b)
            break;
          if (c == NSUpArrowFunctionKey || c == NSDownArrowFunctionKey)
            {
              NSInteger step = (c == NSUpArrowFunctionKey) ? -1 : 1;
              for (k = 0; k < n; k++)
                {
                  i = (i < 0) ? (step > 0 ? 0 : n - 1) : (i + step + n) % n;
                  if (![[menu itemAtIndex: i] isSeparatorItem]
                      && [[menu itemAtIndex: i] isEnabled])
                    break;
                }
              [mv setHighlightedItemIndex: i];
              continue;
            }
          if ((c == '\r' || c == 3 || c == ' ') && i >= 0
              && [[menu itemAtIndex: i] isEnabled])
            {
              chosen = i;
              break;
            }
          continue;
        }
      /* inside test in points: a scaled window's base coordinates are
         device pixels, its content view's bounds are points */
      if (NSPointInRect([[mw contentView] convertPoint:
                           [mw convertScreenToBase: croCtxScreenPoint(e)] fromView: nil],
                        [[mw contentView] bounds]))
        {
          [mv mouseDown: croCtxRetarget(e, mw)];
          break;
        }
      break;   /* a press outside closes the menu, and is used up */
    }
  NS_HANDLER
    {
      [mw setAcceptsMouseMovedEvents: hadMoved];
      [localException raise];
    }
  NS_ENDHANDLER
  [mw setAcceptsMouseMovedEvents: hadMoved];
  [mv setHighlightedItemIndex: -1];
  if ([menu isTransient])
    [menu closeTransient];
  if (chosen >= 0)
    [menu performActionForItemAtIndex: chosen];
}


/* MNU-02/03 menus: TOK-02.menu surface (#FBF8F1), a 1 pt ink-16% border,
 * 30 pt rows, the #D3E7E3 hot row (selectedMenuItemColor in the colour
 * list), 9 pt separator rows with a 1 pt ink-12% rule. Corners: see
 * CromaticaMenuShape. Horizontal menus stay stock. */
- (NSColor *) menuBackgroundColor     { return CRO(@"croMenu"); }
- (NSColor *) menuItemBackgroundColor { return CRO(@"croMenu"); }
- (NSColor *) menuBorderColor
{
  return CROInk(0.16);
}
- (CGFloat) menuItemHeight      { return 30; }
- (CGFloat) menuSeparatorHeight { return 9; }

- (BOOL) drawsBorderForMenuItemCell: (NSMenuItemCell *)cell
                              state: (GSThemeControlState)state
                       isHorizontal: (BOOL)horizontal
{
  return horizontal ? [super drawsBorderForMenuItemCell: cell state: state isHorizontal: horizontal] : NO;
}

- (void) drawBackgroundForMenuView: (NSMenuView *)menuView
                         withFrame: (NSRect)bounds
                         dirtyRect: (NSRect)dirtyRect
                        horizontal: (BOOL)horizontal
{
  if (horizontal)
    {
      [super drawBackgroundForMenuView: menuView withFrame: bounds dirtyRect: dirtyRect horizontal: horizontal];
      return;
    }
  [[self menuBackgroundColor] setFill];
  NSRectFill(NSIntersectionRect(bounds, dirtyRect));
}

/* The border goes on last: the item cells fill the full width. */
- (void) drawMenuRect: (NSRect)rect
               inView: (NSView *)view
         isHorizontal: (BOOL)horizontal
            itemCells: (NSArray *)itemCells
{
  [super drawMenuRect: rect inView: view isHorizontal: horizontal itemCells: itemCells];
  if (!horizontal)
    {
      /* MNU-02: radius-3 corners; a list attached to a control (pop-up,
         pull-down) has a square top-left corner */
      NSMenu *m = [view respondsToSelector: @selector(menu)] ? [(NSMenuView *)view menu] : nil;
      BOOL attached = NO;

      if ([m respondsToSelector: @selector(_ownedByPopUp)])
        attached = ((BOOL (*)(id, SEL))objc_msgSend)(m, @selector(_ownedByPopUp));
      CromaticaMenuShape(view, attached, [self menuBorderColor], NO);
    }
}

- (void) drawBorderAndBackgroundForMenuItemCell: (NSMenuItemCell *)cell
                                      withFrame: (NSRect)cellFrame
                                         inView: (NSView *)controlView
                                          state: (GSThemeControlState)state
                                   isHorizontal: (BOOL)isHorizontal
{
  BOOL hot;

  if (isHorizontal)
    {
      [super drawBorderAndBackgroundForMenuItemCell: cell withFrame: cellFrame inView: controlView
                                              state: state isHorizontal: isHorizontal];
      return;
    }
  hot = [cell isHighlighted];
  if (hot && ![cell isEnabled])
    [CROInk(0.05) setFill];
  else if (hot)
    [CRO(@"croMenuHot") setFill];
  else
    [[self menuItemBackgroundColor] setFill];
  NSRectFill(cellFrame);
}

- (void) drawTitleForMenuItemCell: (NSMenuItemCell *)cell
                        withFrame: (NSRect)cellFrame
                           inView: (NSView *)controlView
                            state: (GSThemeControlState)state
                     isHorizontal: (BOOL)isHorizontal
{
  /* the state check belongs in the open menu, not on the closed pop-up
     button (whose selected item is on) */
  if (!isHorizontal && ![controlView isKindOfClass: [NSPopUpButton class]])
    cromaticaMenuDrawCheck(cell, cellFrame, controlView);
  if ([controlView isKindOfClass: [NSPopUpButton class]] && [[cell title] length] > 0)
    {
      /* CMP-10 value text at 12 pt from the leading edge; GEO-05 cap
         height on the frame centre moved up by |o| (the value is
         left-aligned, so no horizontal shift). libs-gui centres the
         line box, which carries the extra line gap above the baseline. */
      NSRect b = [controlView bounds], tr = [cell titleRectForBounds: cellFrame];
      NSFont *font = [cell font];
      NSRect hb = [font boundingRectForGlyph: [font glyphWithName: @"H"]];
      CGFloat H = NSHeight(b), o = (MIN(3.2, 0.09 * H) - MIN(1.4, 0.045 * H)) / 2;
      CGFloat cap = [font capHeight] > 0 ? [font capHeight]
        : (NSMaxY(hb) > 0 ? NSMaxY(hb) : 0.65 * [font pointSize]);
      CGFloat lh = [font defaultLineHeightForFont], desc = -[font descender];
      CGFloat top = [controlView isFlipped] ? NSMinY(tr) - NSMinY(b) : NSMaxY(b) - NSMaxY(tr);
      CGFloat capMid = top + NSHeight(tr) / 2 + lh / 2 - desc - cap / 2;
      CGFloat dy = (H / 2 - o) - capMid;

      cellFrame.origin.y += [controlView isFlipped] ? dy : -dy;
      cellFrame.origin.x += 12 - (NSMinX(tr) - NSMinX(b));
    }
  [super drawTitleForMenuItemCell: cell withFrame: cellFrame inView: controlView
                            state: state isHorizontal: isHorizontal];
}

/* CMP-25 scroller: 14 pt; flat slot (ink 4% over the content, 1 pt
 * leading rule at ink 10%); knob a compact silhouette, radius 3, inset 3
 * across, in mix(ivory face, ivory shade, .6), petrol while dragged.
 * Arrows stay where the toolkit puts them (inherited), drawn as plain
 * 8 pt chevrons at ink 45% with no button chrome. */
- (float) defaultScrollerWidth { return 14; }

/* Returned owned, as GSTheme's is: NSScroller keeps it in a static
   without retaining it. */
- (NSCell *) cellForScrollerKnobSlot: (BOOL)horizontal
{
  return [CromaticaEmptySlotCell new];
}

- (void) drawScrollerRect: (NSRect)rect
                   inView: (NSView *)view
                  hitPart: (NSScrollerPart)hitPart
             isHorizontal: (BOOL)isHorizontal
{
  NSScroller *s = (NSScroller *)view;
  NSRect b = [s bounds];
  NSRect knob = [s rectForPart: NSScrollerKnob];
  NSScrollerPart arrows[2] = { NSScrollerDecrementLine, NSScrollerIncrementLine };
  int i;

  [CRO(@"croContent") setFill];
  NSRectFill(b);
  [CROInk(0.04) setFill];
  NSRectFillUsingOperation(b, NSCompositeSourceOver);
  [CROInk(0.10) setFill];
  NSRectFillUsingOperation(isHorizontal ? NSMakeRect(NSMinX(b), [s isFlipped] ? NSMinY(b) : NSMaxY(b) - 1, NSWidth(b), 1)
                                        : NSMakeRect(NSMinX(b), NSMinY(b), 1, NSHeight(b)),
                           NSCompositeSourceOver);

  if ([s isEnabled] && !NSIsEmptyRect(knob))
    {
      NSRect k = isHorizontal ? NSInsetRect(knob, 1, 3) : NSInsetRect(knob, 3, 1);
      NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: k xRadius: 3 yRadius: 3];
      NSColor *c = (hitPart == NSScrollerKnob)
        ? CRO(@"croPetrolFace")
        : [CRO(@"croIvoryFace") blendedColorWithFraction: 0.6 ofColor: CRO(@"croIvoryShade")];

      [c setFill];
      [p fill];
    }

  for (i = 0; i < 2; i++)
    {
      NSRect a = [s rectForPart: arrows[i]];
      NSBezierPath *p;
      CGFloat cx, cy, h = 2.6;
      BOOL towardMax;

      if (NSIsEmptyRect(a))
        continue;
      cx = NSMidX(a);
      cy = NSMidY(a);
      /* decrement points left/up, increment right/down (flipped: y down) */
      towardMax = (arrows[i] == NSScrollerIncrementLine);
      p = [NSBezierPath bezierPath];
      [p setLineWidth: 1.4];
      [p setLineCapStyle: NSRoundLineCapStyle];
      [p setLineJoinStyle: NSRoundLineJoinStyle];
      if (isHorizontal)
        {
          CGFloat d = towardMax ? h : -h;
          [p moveToPoint: NSMakePoint(cx - d / 2, cy - h)];
          [p lineToPoint: NSMakePoint(cx + d / 2, cy)];
          [p lineToPoint: NSMakePoint(cx - d / 2, cy + h)];
        }
      else
        {
          CGFloat d = (towardMax == [s isFlipped]) ? h : -h;   /* +: pointing toward larger y */
          [p moveToPoint: NSMakePoint(cx - h, cy - d / 2)];
          [p lineToPoint: NSMakePoint(cx, cy + d / 2)];
          [p lineToPoint: NSMakePoint(cx + h, cy - d / 2)];
        }
      [CROInk((hitPart == arrows[i]) ? 0.75 : 0.45) setStroke];
      [p stroke];
    }
}

/* CMP-26 tables: selection #C9E3DF (TOK-04.selActive) with ink text;
 * header cells on TOK-02.tableHead (#F4F1EA) with a 1 pt rule under and
 * between columns, ink labels. */
/* CMP-26: a table or outline in an inactive window shows its selection
 * in TOK-04.selInactive (#E1E3DD light), like the browser does. Set only
 * while libs-gui fills the selection, for colorNamed: below. */
static BOOL croTableSelectionInactive = NO;

- (void) highlightTableViewSelectionInClipRect: (NSRect)clipRect
                                        inView: (NSView *)view
                              selectingColumns: (BOOL)selectingColumns
{
  croTableSelectionInactive = croWindowInactive(view);
  [super highlightTableViewSelectionInClipRect: clipRect inView: view selectingColumns: selectingColumns];
  croTableSelectionInactive = NO;
}

- (NSColor *) colorNamed: (NSString *)aName state: (GSThemeControlState)elementState
{
  if ([aName isEqualToString: @"highlightedTableRowBackgroundColor"])
    return [[self colors] colorWithKey: croTableSelectionInactive ? @"secondarySelectedControlColor"
                                                                  : @"selectedControlColor"];
  if ([aName isEqualToString: @"highlightedTableRowTextColor"])
    return CRO(@"croHighlightText");   /* croInk, except white on TOK-13's #0C4752 */
  if ([aName isEqualToString: @"tableHeaderTextColor"])
    return CRO(@"croInk");
  /* CMP-25: libs-gui frames scroll views and rules the scroller edge in
     this colour (stock: controlDarkShadowColor, near black). Cromatica
     uses the CMP-13 field edge, ink 24% over the window colour, made opaque. */
  if ([aName isEqualToString: @"NSScrollView"])
    return [CRO(@"croWindow") blendedColorWithFraction: 0.24 ofColor: CRO(@"croInk")];
  return [super colorNamed: aName state: elementState];
}

- (void) drawTableHeaderCell: (NSTableHeaderCell *)cell
                   withFrame: (NSRect)cellFrame
                      inView: (NSView *)controlView
                       state: (GSThemeControlState)state
{
  BOOL flipped = [controlView isFlipped];

  [[[self colors] colorWithKey: @"headerColor"] setFill];
  NSRectFill(cellFrame);
  if (state == GSThemeHighlightedState)
    {
      [CROInk(0.05) setFill];
      NSRectFillUsingOperation(cellFrame, NSCompositeSourceOver);
    }
  [CRO(@"croRuleStrong") setFill];
  NSRectFill(NSMakeRect(NSMinX(cellFrame), flipped ? NSMaxY(cellFrame) - 1 : NSMinY(cellFrame),
                        NSWidth(cellFrame), 1));
  [CRO(@"croRule") setFill];
  NSRectFill(NSMakeRect(NSMaxX(cellFrame) - 1, NSMinY(cellFrame) + 6, 1, NSHeight(cellFrame) - 12));

  /* CMP-26 sort chevron: libs-gui never draws a sort indicator, so the
     theme draws the 12 pt chevron at the trailing edge of the column the
     table's first sort descriptor names (by its prototype's key) */
  if ([controlView isKindOfClass: [NSTableHeaderView class]])
    {
      NSTableView *tv = [(NSTableHeaderView *)controlView tableView];
      NSSortDescriptor *first = [[tv sortDescriptors] count] ? [[tv sortDescriptors] objectAtIndex: 0] : nil;
      NSEnumerator *e = first ? [[tv tableColumns] objectEnumerator] : nil;
      NSTableColumn *col;

      while ((col = [e nextObject]) != nil)
        if ([col headerCell] == cell)
          break;
      if (col != nil && [[[col sortDescriptorPrototype] key] isEqualToString: [first key]])
        {
          NSImage *img = [NSImage imageNamed: [first ascending] ? @"NSAscendingSortIndicator"
                                                                : @"NSDescendingSortIndicator"];
          NSRect r = NSMakeRect(NSMaxX(cellFrame) - 10 - 12, floor(NSMidY(cellFrame) - 6), 12, 12);

          [img drawInRect: r fromRect: NSZeroRect operation: NSCompositeSourceOver
                 fraction: 1.0 respectFlipped: YES hints: nil];
        }
    }
}

/* NSBrowser column titles (the file panels' path columns): the CMP-26
 * table header, flat headerColor with a rule, ink text; not the stock
 * tan bezel. */
- (void) drawBrowserHeaderCell: (NSTableHeaderCell *)cell
                     withFrame: (NSRect)rect
                        inView: (NSView *)view
{
  [self drawTableHeaderCell: cell withFrame: rect inView: view state: GSThemeNormalState];
}

- (NSRect) browserHeaderDrawingRectForCell: (NSTableHeaderCell *)cell
                                 withFrame: (NSRect)rect
{
  return NSInsetRect(rect, 8, 1);
}

- (NSColor *) browserHeaderTextColor
{
  return CRO(@"croInk");
}

- (void) drawTableCornerView: (NSView *)cornerView withClip: (NSRect)aRect
{
  NSRect b = [cornerView bounds];

  [[[self colors] colorWithKey: @"headerColor"] setFill];
  NSRectFill(NSIntersectionRect(b, aRect));
  [CRO(@"croRuleStrong") setFill];
  NSRectFill(NSMakeRect(NSMinX(b), [cornerView isFlipped] ? NSMaxY(b) - 1 : NSMinY(b), NSWidth(b), 1));
}

- (void) drawSeparatorItemForMenuItemCell: (NSMenuItemCell *)cell
                                withFrame: (NSRect)cellFrame
                                   inView: (NSView *)controlView
                             isHorizontal: (BOOL)isHorizontal
{
  if (isHorizontal)
    {
      [super drawSeparatorItemForMenuItemCell: cell withFrame: cellFrame inView: controlView
                                 isHorizontal: isHorizontal];
      return;
    }
  [[self menuItemBackgroundColor] setFill];
  NSRectFill(cellFrame);
  [CROInk(0.12) setFill];
  NSRectFill(NSMakeRect(NSMinX(cellFrame) + 6, floor(NSMidY(cellFrame)), NSWidth(cellFrame) - 12, 1));
}

/* A CSS colour as a pack or an app writes it: "#rgb", "#rgba",
 * "#rrggbb", "#rrggbbaa", "rgb(r, g, b)", "rgba(r, g, b, a)" (any case;
 * a as 0-1 or a per cent), or "-tr-system(key[, fallback])", read as
 * Trellis's TRColorFromCSS reads it: the System colour list's colour for
 * that key (the theme's, so it follows light, dark and high contrast),
 * else the fallback. nil for anything else (a name, an unresolved var()). */
static NSColor *
croCSSColour(NSString *s)
{
  unsigned v = 0;
  float c[4] = { 0, 0, 0, 1 };

  s = [s stringByTrimmingCharactersInSet: [NSCharacterSet whitespaceCharacterSet]];
  if ([[s lowercaseString] hasPrefix: @"-tr-system("] && [s hasSuffix: @")"])
    {
      NSCharacterSet *ws = [NSCharacterSet whitespaceCharacterSet];
      NSString *inner = [s substringWithRange: NSMakeRange(11, [s length] - 12)];
      NSRange comma = [inner rangeOfString: @","];
      NSString *key = [(comma.location == NSNotFound ? inner : [inner substringToIndex: comma.location])
                        stringByTrimmingCharactersInSet: ws];
      NSString *fallback = comma.location == NSNotFound ? nil
        : [inner substringFromIndex: NSMaxRange(comma)];
      NSColor *col = [key length] ? [[NSColorList colorListNamed: @"System"] colorWithKey: key] : nil;

      if (col != nil)
        return col;
      return [fallback length] ? croCSSColour(fallback) : nil;
    }
  if ([s hasPrefix: @"#"])
    {
      NSString *h = [s substringFromIndex: 1];
      NSScanner *sc = [NSScanner scannerWithString: h];

      if (![sc scanHexInt: &v] || ![sc isAtEnd])
        return nil;
      if ([h length] == 3 || [h length] == 4)
        {
          if ([h length] == 4)
            {
              c[3] = (v & 0xF) / 15.0;
              v >>= 4;
            }
          c[0] = ((v >> 8) & 0xF) / 15.0; c[1] = ((v >> 4) & 0xF) / 15.0; c[2] = (v & 0xF) / 15.0;
        }
      else if ([h length] == 6 || [h length] == 8)
        {
          if ([h length] == 8)
            {
              c[3] = (v & 0xFF) / 255.0;
              v >>= 8;
            }
          c[0] = ((v >> 16) & 0xFF) / 255.0; c[1] = ((v >> 8) & 0xFF) / 255.0; c[2] = (v & 0xFF) / 255.0;
        }
      else
        return nil;
    }
  else if ([[s lowercaseString] hasPrefix: @"rgb("] || [[s lowercaseString] hasPrefix: @"rgba("])
    {
      NSScanner *sc = [NSScanner scannerWithString: s];
      int i, n = [[s lowercaseString] hasPrefix: @"rgba("] ? 4 : 3;

      [sc scanUpToString: @"(" intoString: NULL];
      [sc scanString: @"(" intoString: NULL];
      for (i = 0; i < n; i++)
        {
          if (![sc scanFloat: &c[i]])
            return nil;
          if (i < 3)
            c[i] /= 255.0;
          else if ([sc scanString: @"%" intoString: NULL])
            c[i] /= 100.0;
          [sc scanString: @"," intoString: NULL];
        }
      if (![sc scanString: @")" intoString: NULL])
        return nil;
    }
  else
    return nil;
  return [NSColor colorWithCalibratedRed: c[0] green: c[1] blue: c[2] alpha: c[3]];
}

/* A box's own background-color, as Trellis keeps it (TRNode.style
 * otherDeclarations, public from 0.14), with var()s already put in; nil
 * when it isn't a colour croCSSColour reads: the caller then leaves it to
 * Trellis. */
static NSColor *
croBoxBackground(NSView *view)
{
  id node, style;

  if (![view respondsToSelector: @selector(node)] || (node = [view performSelector: @selector(node)]) == nil
      || ![node respondsToSelector: @selector(style)] || (style = [node performSelector: @selector(style)]) == nil
      || ![style respondsToSelector: @selector(otherDeclarations)])
    return nil;
  return croCSSColour([[style performSelector: @selector(otherDeclarations)] objectForKey: @"background-color"]);
}

/* SUR-02 for a colour that is none of Cromatica's families (an app's own,
 * such as an agent's colour): the same material, a lighter top, a deeper
 * bottom and a 1 pt top light, never a flat fill. */
static BOOL
croPaintSatin(NSColor *colour, NSBezierPath *path, NSRect r, BOOL flipped)
{
  /* NO, and nothing painted, when the colour has no RGB form or is fully
     clear: Trellis then paints the box as it would without the hook. The
     colour's own alpha is kept through the ramp and the top light. */
  NSColor *t = [colour colorUsingColorSpaceName: NSCalibratedRGBColorSpace];
  CGFloat a = t ? [t alphaComponent] : 0;
  NSGradient *g;

  if (a <= 0)
    return NO;
  t = [t colorWithAlphaComponent: 1.0];
  g = [[NSGradient alloc] initWithStartingColor:
         [[t blendedColorWithFraction: 0.14 ofColor: [NSColor whiteColor]] colorWithAlphaComponent: a]
                                    endingColor:
         [[t blendedColorWithFraction: 0.18 ofColor: [NSColor blackColor]] colorWithAlphaComponent: a]];
  [g drawInBezierPath: path angle: flipped ? 90 : -90];
  RELEASE(g);
  [NSGraphicsContext saveGraphicsState];
  [path addClip];
  [[[NSColor whiteColor] colorWithAlphaComponent: 0.22 * a] setFill];
  NSRectFill(NSMakeRect(NSMinX(r), flipped ? NSMinY(r) : NSMaxY(r) - 1, NSWidth(r), 1));
  [NSGraphicsContext restoreGraphicsState];
  return YES;
}

/* Trellis surface hook (Trellis 28c3f8d0, "A theme's surface on a box"):
 * `-tr-theme-style: CromaticaPlane-<family>` on any box paints a
 * non-pressable family plane (SUR-02: ramp, top light, bottom shade) in
 * Cromatica's own silhouette, ignoring CSS's circular-corner path.
 * `CromaticaPlaneShaped-<family>` paints the same plane in the box's CSS
 * path, for planes whose shape the spec fixes (CMP-32 nav selection:
 * flush left, bottom-right sweep). The family "content" is the LAY-03
 * content family (CromaticaContentFamily). `CromaticaSatinShaped` paints
 * the box's own background-color as satin in its CSS path, for an app's
 * colour that is none of the families (AIManager Next's agent name tab,
 * through the pack's --tr-title-tab-style). Unknown styles, and a colour
 * that can't be read, return NO so the rule's background-color applies. */
- (BOOL) drawTrellisSurfaceStyle: (NSString *)style
                          inPath: (NSBezierPath *)path
                           frame: (NSRect)frame
                            view: (NSView *)view
{
  static NSString *const prefix = @"CromaticaPlane-";
  static NSString *const shapedPrefix = @"CromaticaPlaneShaped-";
  static NSString *const pressedSuffix = @"-pressed";
  BOOL shaped = [style hasPrefix: shapedPrefix];
  BOOL recessed = NO;
  NSString *family;

  if ([style isEqualToString: @"CromaticaSatinShaped"])
    {
      NSColor *c = croBoxBackground(view);

      if (c == nil || path == nil)
        return NO;
      return croPaintSatin(c, path, frame, [view isFlipped]);
    }
  if (shaped)
    family = [style substringFromIndex: [shapedPrefix length]];
  else if ([style hasPrefix: prefix])
    family = [style substringFromIndex: [prefix length]];
  else
    return NO;
  /* INT-03b: "...-<family>-pressed" is the same plane sunk in, for a
     Trellis box in its pressed (:active) state, such as a list row
     between press and release. */
  if ([family hasSuffix: pressedSuffix])
    {
      family = [family substringToIndex: [family length] - [pressedSuffix length]];
      recessed = YES;
    }
  /* "content": the LAY-03 content family (card-heading title plane) */
  if ([family isEqualToString: @"content"])
    family = CromaticaContentFamily();
  if ([[self painter] rampForFamily: family state: CromaticaNormal] == nil)
    return NO;
  if (recessed)
    [[self painter] paintRecessedPlaneFamily: family
                                      inPath: (shaped && path != nil) ? path
                                        : [CromaticaPainter silhouetteInRect: frame flipped: [view isFlipped]]
                                        rect: frame
                                     flipped: [view isFlipped]];
  else if (shaped && path != nil)
    [[self painter] paintPlaneFamily: family
                               state: CromaticaNormal
                              inPath: path
                                rect: frame
                             flipped: [view isFlipped]];
  else
    [[self painter] paintFamily: family
                          state: CromaticaNormal
                         inRect: frame
                        flipped: [view isFlipped]
                      pressable: NO];
  return YES;
}

static BOOL inTrellisWindow(NSView *v);

/* A field has the keyboard focus when its window is key and the first
 * responder is its field editor (NSTextField) or its text view (a text
 * area in a scroll view, or TRTextArea itself). */
static BOOL
croFieldHasFocus(NSView *view)
{
  NSWindow *w = [view window];
  id fr = [w firstResponder];

  if (w == nil || ![w isKeyWindow] || fr == nil)
    return NO;
  if ([view isKindOfClass: [NSTextField class]])
    return [(NSTextField *)view currentEditor] != nil && fr == [(NSTextField *)view currentEditor];
  if ([view isKindOfClass: [NSScrollView class]])
    return fr == [(NSScrollView *)view documentView];
  return fr == view;
}

/* DLG-04: inspector panels (utility or floating NSPanels, as the color
 * and font panels are) sit on TOK-02.inspector, a step quieter than the
 * window surface. Alerts and file panels keep their own surfaces, and a
 * background colour the app set itself is kept. */
/* OPEN-06 / DLG-03: the Cromatica Open and Save panels (concept A,
 * CromaticaFilePanel.m). -CromaticaStockFilePanels YES keeps the stock
 * panels (with the v1.0 styling of CromaticaAlert.m). */
- (Class) openPanelClass
{
  if ([[NSUserDefaults standardUserDefaults] boolForKey: @"CromaticaStockFilePanels"])
    return [super openPanelClass];
  return CromaticaOpenPanelClass();
}

- (Class) savePanelClass
{
  if ([[NSUserDefaults standardUserDefaults] boolForKey: @"CromaticaStockFilePanels"])
    return [super savePanelClass];
  return CromaticaSavePanelClass();
}

- (void) drawWindowBackground: (NSRect)frame view: (NSView *)view
{
  NSWindow *w = [view window];

  if ([w isKindOfClass: [NSPanel class]]
      && (([w styleMask] & NSUtilityWindowMask) || [(NSPanel *)w isFloatingPanel])
      && ![w isKindOfClass: [NSSavePanel class]]
      && ![w isKindOfClass: NSClassFromString(@"GSAlertPanel")]
      && [[w backgroundColor] isEqual: [NSColor windowBackgroundColor]])
    {
      NSColor *c = [[self colors] colorWithKey: @"croInspector"];
      if (c != nil)
        {
          [c set];
          NSRectFill(frame);
          return;
        }
    }
  [super drawWindowBackground: frame view: view];
}

/* CMP-13: editable fields are plain rectangles (radius 3), never the
 * Cromatica silhouette (INT-02b). White interior, a 1 pt ink-24% border
 * and a 1 pt inset top shadow; read-only and disabled get quieter fills. */
- (void) drawBorderType: (NSBorderType)aType
                  frame: (NSRect)frame
                   view: (NSView *)view
{
  /* CMP-16 text areas get the CMP-13 field: an NSScrollView around an
     NSTextView, or Trellis's TRTextArea (a text view that bezels itself
     with an NSTextFieldCell drawn in its own bounds). */
  BOOL textArea = [view isKindOfClass: NSClassFromString(@"TRTextArea")]
    || ([view isKindOfClass: [NSScrollView class]]
        && [[(NSScrollView *)view documentView] isKindOfClass: [NSTextView class]]);

  /* CMP-42: an NSForm's entries (NSFormCell, bezelled) are fields too;
     the matrix is the control view, so take enabled and editable from
     the cell under the frame. */
  BOOL formCell = [view isKindOfClass: [NSForm class]];

  if (aType == NSBezelBorder && ([view isKindOfClass: [NSTextField class]] || textArea || formCell))
    {
      NSCell *fc = nil;
      BOOL enabled, editable;

      if (formCell)
        {
          NSInteger row, col;
          if ([(NSMatrix *)view getRow: &row column: &col
                              forPoint: NSMakePoint(NSMidX(frame), NSMidY(frame))])
            fc = [(NSMatrix *)view cellAtRow: row column: col];
        }
      enabled = textArea ? YES : formCell ? (fc ? [fc isEnabled] : YES) : [(NSTextField *)view isEnabled];
      editable = textArea ? YES : formCell ? (fc ? [fc isEditable] : YES) : [(NSTextField *)view isEditable];
      NSRect r = NSInsetRect(frame, 0.5, 0.5);
      NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: r xRadius: 3 yRadius: 3];
      NSColor *fill;
      CGFloat borderAlpha = 0.24;

      if (!enabled)
        fill = CRO(@"croFieldDisabled"), borderAlpha = 0.12;
      else if (!editable)
        fill = CRO(@"croFieldReadOnly"), borderAlpha = 0.12;
      else
        fill = CRO(@"croField");
      [fill setFill];
      [p fill];

      /* inset top shadow, 0 1 2 rgba(23,44,48,.10) approximated as two lines */
      [NSGraphicsContext saveGraphicsState];
      [p addClip];
      {
        BOOL fl = [view isFlipped];
        CGFloat y0 = fl ? NSMinY(frame) + 1 : NSMaxY(frame) - 2;
        CGFloat y1 = fl ? NSMinY(frame) + 2 : NSMaxY(frame) - 3;
        [CROInk(0.10) setFill];
        NSRectFillUsingOperation(NSMakeRect(NSMinX(frame), y0, NSWidth(frame), 1), NSCompositeSourceOver);
        [CROInk(0.04) setFill];
        NSRectFillUsingOperation(NSMakeRect(NSMinX(frame), y1, NSWidth(frame), 1), NSCompositeSourceOver);
      }
      [NSGraphicsContext restoreGraphicsState];

      /* CMP-13 invalid: a 1.5 pt cinnabar border and, when the host marks
         the field (Trellis sets GSThemeStyle "invalid" from an entry-row's
         invalid prop; AppKit code can set "CromaticaInvalid"), a 14 pt "!"
         at the trailing edge. Focus keeps the invalid colour and thickens
         the border to 2 pt (VER-60: focus + invalid). */
      NSString *gs = [view respondsToSelector: @selector(GSThemeStyle)] ? [view GSThemeStyle] : nil;
      BOOL invalid = enabled && ([gs isEqualToString: @"invalid"] || [gs isEqualToString: @"CromaticaInvalid"]);

      if (invalid)
        {
          BOOL focused = editable && croFieldHasFocus(view);
          CGFloat lw = focused ? 2.0 : 1.5;
          NSBezierPath *ib = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(frame, lw / 2, lw / 2)
                                                             xRadius: 3 yRadius: 3];
          NSFont *bf = [NSFont fontWithName: @"CromaticaSans-Bold" size: 14]
                       ?: [NSFont boldSystemFontOfSize: 14];
          NSDictionary *ga = [NSDictionary dictionaryWithObjectsAndKeys:
                                bf, NSFontAttributeName, CRO(@"croErrorText"), NSForegroundColorAttributeName, nil];
          NSSize gsz = [@"!" sizeWithAttributes: ga];

          [CRO(@"croErrorBorder") setStroke];
          [ib setLineWidth: lw];
          [ib stroke];
          if (NSWidth(frame) > 60)
            [@"!" drawAtPoint: NSMakePoint(NSMaxX(frame) - 10 - gsz.width,
                                           floor(NSMidY(frame) - gsz.height / 2))
               withAttributes: ga];
          return;
        }

      [CROInk(borderAlpha) setStroke];
      [p setLineWidth: 1.0];
      [p stroke];

      /* CMP-13 focus: border #163E45 plus a 1 pt ring, 2 pt in all, kept
         inside the frame (outside is clipped). High contrast: TOK-13 item
         4. Inside Trellis, Trellis lays the ring itself. */
      /* Trellis draws rings for buttons, segments and rows, not for fields. */
      if (enabled && editable && croFieldHasFocus(view))
        {
          if (CromaticaIsHighContrast())
            cromaticaStrokeFocus(frame, NO, [view isFlipped], 1.0);
          else
            {
              NSBezierPath *f = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(frame, 1, 1)
                                                                xRadius: 3 yRadius: 3];
              [CRO(@"croFocus") setStroke];
              [f setLineWidth: 2.0];
              [f stroke];
            }
        }
      return;
    }
  [super drawBorderType: aType frame: frame view: view];
}

/* ST-06 focus: a 2 pt #163E45 ring. On controls Cromatica gives a
 * silhouette (push buttons, popups) it follows the silhouette, just
 * inside its edge (outside would be clipped); elsewhere a radius-4 rectangle round the frame.
 * Inside a Trellis window Trellis lays its own ring over bordered
 * controls, so Cromatica stands back there (interim, until Trellis asks
 * the theme for the ring). */
static BOOL
inTrellisWindow(NSView *v)
{
  static Class boxClass = Nil;
  if (boxClass == Nil)
    boxClass = NSClassFromString(@"TRBoxView");
  for (v = [v superview]; boxClass != Nil && v != nil; v = [v superview])
    if ([v isKindOfClass: boxClass])
      return YES;
  return NO;
}

/* The painted group of a segmented control inside rect r: its segments'
   width when they stop short, less the painter's 2 pt shadow room. */
static NSRect
croSegFocusRect(NSSegmentedControl *sc, NSRect r, BOOL fl)
{
  NSSegmentedCell *c = [sc cell];
  NSInteger n = [c segmentCount], j;
  CGFloat sum = 0;

  for (j = 0; j < n && sum >= 0; j++)
    sum = [c widthForSegment: j] > 0 ? sum + [c widthForSegment: j] : -1;
  if (sum > 0 && sum < NSWidth(r))
    r.size.width = sum;
  r.size.height -= 2.0;
  if (!fl)
    r.origin.y += 2.0;
  return r;
}

/* ST-06 (:focus-visible): a control's ring hides only when focus came
 * from the mouse (a press, drag or release), and shows otherwise, and only
 * while its window is key. The window remembers, per first-responder
 * change, whether that change came from the mouse; any key press into the
 * window clears that and redraws the focused control. Text fields and text
 * views keep their ring on click, as browsers do for text inputs.
 *
 * Two NSWindow methods are wrapped. Another part (Trellis does this for
 * makeFirstResponder:) may wrap the same method after us and keep ours as
 * its original, so: the saved original is never cleared, the stock method
 * goes back only while ours is still the one installed, and otherwise ours
 * stays in the chain and only passes the call on while the theme is off.
 * If another part later puts back the very original we saved, ours has
 * left the chain: it is installed again the next time the theme turns on
 * (aimanager-hub-2's LOW: `installed` went stale and it never was). */
static char croFocusByMouseKey;
static BOOL croFocusHooksOn = NO;

typedef struct
{
  SEL sel;
  IMP mine;
  IMP stock;       /* never cleared once set */
  BOOL installed;  /* ours is somewhere in the chain */
} CroWindowHook;

static void
croWindowHookSet(CroWindowHook *h, BOOL on)
{
  Method m = class_getInstanceMethod([NSWindow class], h->sel);

  if (m == NULL)
    return;
  if (h->installed && h->stock != NULL && method_getImplementation(m) == h->stock)
    h->installed = NO;   /* put back by someone else: ours is out of the chain */
  if (on && !h->installed)
    {
      IMP prev = method_setImplementation(m, h->mine);

      if (prev != h->mine)
        h->stock = prev;
      h->installed = YES;
    }
  else if (!on && h->installed && method_getImplementation(m) == h->mine)
    {
      method_setImplementation(m, h->stock);
      h->installed = NO;
    }
}

static BOOL
croIsMouseEvent(NSEvent *e)
{
  switch ([e type])
    {
      case NSLeftMouseDown: case NSLeftMouseUp: case NSLeftMouseDragged:
      case NSRightMouseDown: case NSRightMouseUp: case NSRightMouseDragged:
      case NSOtherMouseDown: case NSOtherMouseUp: case NSOtherMouseDragged:
        return YES;
      default:
        return NO;
    }
}

static void
croRedrawFocused(NSWindow *w)
{
  NSResponder *r = [w firstResponder];

  if ([r isKindOfClass: [NSView class]])
    [(NSView *)r setKeyboardFocusRingNeedsDisplayInRect: [(NSView *)r bounds]];
}

static void
croSetFocusByMouse(NSWindow *w, BOOL byMouse)
{
  NSNumber *old = objc_getAssociatedObject(w, &croFocusByMouseKey);

  if (old != nil && [old boolValue] == byMouse)
    return;
  objc_setAssociatedObject(w, &croFocusByMouseKey,
                           [NSNumber numberWithBool: byMouse],
                           OBJC_ASSOCIATION_RETAIN);
  /* the same control can stay focused while its mark changes */
  if (old != nil)
    croRedrawFocused(w);
}

static BOOL croMakeFirstResponder(id self, SEL _cmd, NSResponder *r);
static void croSendEvent(id self, SEL _cmd, NSEvent *e);

static CroWindowHook croMFRHook = { NULL, (IMP)croMakeFirstResponder, NULL, NO };
static CroWindowHook croSendHook = { NULL, (IMP)croSendEvent, NULL, NO };

static BOOL
croMakeFirstResponder(id self, SEL _cmd, NSResponder *r)
{
  BOOL ok = ((BOOL (*)(id, SEL, NSResponder *))croMFRHook.stock)(self, _cmd, r);

  if (ok && croFocusHooksOn)
    {
      NSEvent *e = [NSApp currentEvent];

      croSetFocusByMouse(self, e != nil && croIsMouseEvent(e));
    }
  return ok;
}

static void
croSendEvent(id self, SEL _cmd, NSEvent *e)
{
  if (croFocusHooksOn && [e type] == NSKeyDown)
    croSetFocusByMouse(self, NO);
  ((void (*)(id, SEL, NSEvent *))croSendHook.stock)(self, _cmd, e);
}

static void
croFocusVisibleActivate(BOOL on)
{
  croMFRHook.sel = @selector(makeFirstResponder:);
  croSendHook.sel = @selector(sendEvent:);
  croFocusHooksOn = on;
  croWindowHookSet(&croMFRHook, on);
  croWindowHookSet(&croSendHook, on);
}

static BOOL
croFocusVisible(NSView *view)
{
  NSWindow *w = [view window];
  NSNumber *byMouse = w ? objc_getAssociatedObject(w, &croFocusByMouseKey) : nil;

  if (getenv("CROMATICA_DEBUG_FOCUS_ALWAYS") != NULL)
    return YES;
  /* no record (focus set before the theme loaded): keep the old behaviour */
  return byMouse == nil || (![byMouse boolValue] && ([w isKeyWindow] || [w isMainWindow]));
}

- (void) drawFocusFrame: (NSRect)frame view: (NSView *)view
{
  if (![view isKindOfClass: [NSTextField class]] && ![view isKindOfClass: [NSText class]]
      && !croFocusVisible(view))
    return;
  if ([view isKindOfClass: [NSSegmentedControl class]])
    {
      if (inTrellisWindow(view))
        return;
      cromaticaStrokeFocus(croSegFocusRect((NSSegmentedControl *)view, [view bounds], [view isFlipped]),
                           YES, [view isFlipped], 1.0);
    }
  else if ([view isKindOfClass: [NSButton class]]
      && [[(NSButton *)view cell] isBordered])
    {
      NSRect b = [view bounds];
      BOOL fl = [view isFlipped];

      if (inTrellisWindow(view))
        return;
      /* the painted surface: the bezel minus the 2 pt kept for its shadow */
      b.size.height -= 2.0;
      if (!fl)
        b.origin.y += 2.0;
      cromaticaStrokeFocus(b, YES, fl, 1.0);
    }
  else
    cromaticaStrokeFocus(frame, NO, [view isFlipped], -1.0);
}

/* CMP-20 switch: 40 x 22 track centred in the control; off is the
 * recessed track (TOK-02.track), on is a petrol plane. The thumb is an
 * 18 x 18 ivory satin silhouette inset 2. Disabled keeps its position. */
static NSRect
switchTrackRect(NSRect frame)
{
  CGFloat w = MIN(NSWidth(frame), 40), h = MIN(NSHeight(frame), 22);
  return NSMakeRect(floor(NSMidX(frame) - w / 2), floor(NSMidY(frame) - h / 2), w, h);
}

- (void) drawSwitchBezel: (NSRect)frame
                forState: (NSControlStateValue)v
                 enabled: (BOOL)enabled
{
  NSRect t = switchTrackRect(frame);
  BOOL fl = [[NSView focusView] isFlipped];

  if (v == NSControlStateValueOn)
    {
      [[self painter] paintFamily: @"petrol"
                            state: enabled ? croColouredState([NSView focusView], CromaticaNormal) : CromaticaDisabled
                           inRect: t
                          flipped: fl
                        pressable: NO];
      return;
    }
  {
    NSBezierPath *p = [CromaticaPainter silhouetteInRect: t flipped: fl];
    [(enabled ? CRO(@"croTrack") : CRO(@"croTrackDisabled")) setFill];
    [p fill];
    /* inset top shadow 0 1 2 rgba(60,45,30,.30) */
    [NSGraphicsContext saveGraphicsState];
    [p addClip];
    [CROShadow(60/255.0, 45/255.0, 30/255.0, enabled ? 0.30 : 0.15) setFill];
    NSRectFillUsingOperation(NSMakeRect(NSMinX(t), fl ? NSMinY(t) : NSMaxY(t) - 1.5,
                                        NSWidth(t), 1.5), NSCompositeSourceOver);
    [NSGraphicsContext restoreGraphicsState];
  }
}

- (void) drawSwitchKnob: (NSRect)frame
               forState: (NSControlStateValue)v
                enabled: (BOOL)enabled
{
  NSRect t = switchTrackRect(frame);
  CGFloat d = NSHeight(t) - 4;
  CGFloat x = (v == NSControlStateValueOn) ? NSMaxX(t) - 2 - d : NSMinX(t) + 2;
  NSRect k = NSMakeRect(x, NSMinY(t) + 2, d, d);
  BOOL fl = [[NSView focusView] isFlipped];
  NSShadow *sh = AUTORELEASE([NSShadow new]);

  [NSGraphicsContext saveGraphicsState];
  [sh setShadowColor: CROShadow(59/255.0, 48/255.0, 36/255.0, enabled ? 0.32 : 0.16)];
  [sh setShadowBlurRadius: 1.5];
  [sh setShadowOffset: NSMakeSize(0, -0.8)];
  [sh set];
  [[NSColor whiteColor] setFill];
  [[CromaticaPainter silhouetteInRect: k flipped: fl] fill];
  [NSGraphicsContext restoreGraphicsState];
  [[self painter] paintFamily: @"ivory"
                        state: enabled ? CromaticaNormal : CromaticaDisabled
                       inRect: k
                      flipped: fl
                    pressable: NO];
  cromaticaDarkThumbRim(k, fl);
}

- (void) dealloc
{
  DESTROY(_painter);
  DESTROY(_cromaticaColors);
  [super dealloc];
}

@end

/* Host API for app-owned components (CMP-30 pills, CMP-31 tiles, CMP-32
 * sidebar items, CMP-33 card planes, CMP-24 storage bar): an app that
 * draws one of these asks the running theme to paint the SUR-02 family
 * plane in the app's own shape, so the satin ramps, inactive muting and
 * high contrast stay the theme's. Apps call these through
 * -respondsToSelector: and fall back to a flat fill under other themes
 * (demos/Kit). Colours are read with [[GSTheme theme] colors]
 * colorWithKey: @"cro..."]. Added 2026-12-22 for the Observatory and
 * Files demos. */
@implementation CromaticaTheme (CromaticaHostAPI)

- (void) cromaticaPaintPlane: (NSString *)family
                      active: (BOOL)active
                      inPath: (NSBezierPath *)path
                        rect: (NSRect)r
                     flipped: (BOOL)flipped
{
  [[self painter] paintPlaneFamily: family
                             state: active ? CromaticaNormal : CromaticaInactive
                            inPath: path
                              rect: r
                           flipped: flipped];
}

- (NSColor *) cromaticaLabelColorForFamily: (NSString *)family active: (BOOL)active
{
  return [[self painter] labelColorForFamily: family
                                       state: active ? CromaticaNormal : CromaticaInactive];
}

- (BOOL) cromaticaIsDark
{
  return CromaticaIsDark();
}

@end
