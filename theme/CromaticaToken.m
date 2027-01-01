/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaToken.m: CMP-17 for GNUstep's NSTokenField.
 *
 * libs-gui's NSTokenFieldCell is an NSTextFieldCell with token settings
 * and no token model: the field holds plain text and draws it as text.
 * CMP-17 keeps the behaviour inherited and only says how tokens look, so
 * Cromatica draws the field's text, split at its tokenizing characters
 * (a comma by default), as tokens while the field is not being edited:
 * small flat ivory planes, H 22, radius 2/2/8/2 (the large corner
 * bottom-right, elliptical over the full height), 15/400 ink, 4 pt apart,
 * in one line; tokens that don't fit end in "…". Editing shows the plain
 * text, as before. Selecting or deleting a whole token needs a token
 * model in libs-gui, which a theme can't add (spec-map gap).
 *
 * Trellis's <tokens> (TRTokenField) draws its own chips; it isn't touched.
 */

#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#ifndef _WIN32
#include <dlfcn.h>
#else
#import "CromaticaWindowSystem.h"
#define dlsym(handle, name) croFindFunction(name)
#endif
#import <GNUstepGUI/GSTheme.h>
#import "CromaticaWindow.h"
#import "CromaticaHook.h"
extern BOOL CromaticaIsOnToggle(NSCell *cell);   /* CromaticaTheme.m, CMP-05 */
extern BOOL CromaticaIsOnColourLabel(NSColor *c); /* CromaticaTheme.m, TOK-07j */
extern BOOL CromaticaViewInInactiveWindow(NSView *v); /* CromaticaTheme.m, INA-01 */
extern BOOL CromaticaIsDark(void);                     /* CromaticaTheme.m */

static IMP stockTokenDrawInterior = NULL;
static CroHook hTokenInterior;   /* hooks: defined above CromaticaTokenActivate */

static const CGFloat TokH = 22, TokGap = 4, TokPadX = 8, TokInset = 8;

static NSColor *
croKey(NSString *key, NSColor *fallback)
{
  return [[[GSTheme theme] colors] colorWithKey: key] ?: fallback;
}

/* radius 2 at three corners; bottom-right elliptical, rx 8, ry the
 * height less the opposite corner, in a y-up or y-down rect. */
static NSBezierPath *
croTokenPath(NSRect r, BOOL flipped)
{
  CGFloat s = 2, rx = 8, ry = NSHeight(r) - s;
  CGFloat x0 = NSMinX(r), x1 = NSMaxX(r);
  CGFloat top = flipped ? NSMinY(r) : NSMaxY(r), bot = flipped ? NSMaxY(r) : NSMinY(r);
  CGFloat d = flipped ? 1 : -1;               /* +1 goes down the page */
  const CGFloat k = 0.5523;
  NSBezierPath *p = [NSBezierPath bezierPath];

  [p moveToPoint: NSMakePoint(x0 + s, top)];
  [p lineToPoint: NSMakePoint(x1 - s, top)];
  [p curveToPoint: NSMakePoint(x1, top + d * s)
    controlPoint1: NSMakePoint(x1 - s + k * s, top) controlPoint2: NSMakePoint(x1, top + d * (s - k * s))];
  [p lineToPoint: NSMakePoint(x1, bot - d * ry)];
  [p curveToPoint: NSMakePoint(x1 - rx, bot)
    controlPoint1: NSMakePoint(x1, bot - d * ry + d * k * ry) controlPoint2: NSMakePoint(x1 - rx + k * rx, bot)];
  [p lineToPoint: NSMakePoint(x0 + s, bot)];
  [p curveToPoint: NSMakePoint(x0, bot - d * s)
    controlPoint1: NSMakePoint(x0 + s - k * s, bot) controlPoint2: NSMakePoint(x0, bot - d * (s - k * s))];
  [p lineToPoint: NSMakePoint(x0, top + d * s)];
  [p curveToPoint: NSMakePoint(x0 + s, top)
    controlPoint1: NSMakePoint(x0, top + d * (s - k * s)) controlPoint2: NSMakePoint(x0 + s - k * s, top)];
  [p closePath];
  return p;
}

static void
croTokenDrawInterior(id self, SEL _cmd, NSRect frame, NSView *view)
{
  CRO_PASS_VOID(hTokenInterior, void (*)(id, SEL, NSRect, NSView *), frame, view);
  NSTokenFieldCell *cell = self;
  NSCharacterSet *sep;
  NSMutableArray *tokens = [NSMutableArray array];
  NSFont *f;
  NSDictionary *a;
  BOOL fl = [view isFlipped];
  CGFloat x, y, maxX;
  NSUInteger i;

  /* every other text cell, and editing (the field editor shows the plain
     text), draw as before */
  if (![self isKindOfClass: [NSTokenFieldCell class]]
      || ([view isKindOfClass: [NSControl class]] && [(NSControl *)view currentEditor] != nil))
    {
      ((void (*)(id, SEL, NSRect, NSView *))stockTokenDrawInterior)(self, _cmd, frame, view);
      return;
    }
  sep = [cell tokenizingCharacterSet] ?: [NSCharacterSet characterSetWithCharactersInString: @","];
  for (NSString *t in [[cell stringValue] componentsSeparatedByCharactersInSet: sep])
    {
      t = [t stringByTrimmingCharactersInSet: [NSCharacterSet whitespaceAndNewlineCharacterSet]];
      if ([t length])
        [tokens addObject: t];
    }
  if ([tokens count] == 0)
    {
      ((void (*)(id, SEL, NSRect, NSView *))stockTokenDrawInterior)(self, _cmd, frame, view);
      return;
    }

  f = [NSFont fontWithName: @"CromaticaSans-Regular" size: 15] ?: [NSFont systemFontOfSize: 15];
  a = [NSDictionary dictionaryWithObjectsAndKeys: f, NSFontAttributeName,
         [cell isEnabled] ? croKey(@"croInk", [NSColor controlTextColor])
                          : [croKey(@"croInk", [NSColor controlTextColor]) colorWithAlphaComponent: 0.4],
         NSForegroundColorAttributeName, nil];
  x = NSMinX(frame) + TokInset - 4;
  maxX = NSMaxX(frame) - TokInset + 4;
  y = floor(NSMidY(frame) - TokH / 2);

  for (i = 0; i < [tokens count]; i++)
    {
      NSString *t = [tokens objectAtIndex: i];
      CGFloat w = ceil([t sizeWithAttributes: a].width) + 2 * TokPadX;
      BOOL ell = NO;
      CGFloat room = maxX - x;
      NSRect r;
      NSBezierPath *p;

      if (w > room)
        {
          /* the rest doesn't fit: an ellipsis token if there's room */
          NSString *more = @"\u2026";
          w = ceil([more sizeWithAttributes: a].width) + 2 * TokPadX;
          if (w <= room)
            {
              t = more;
              ell = YES;
            }
          else
            break;
        }
      r = NSMakeRect(x, y, w, TokH);
      p = croTokenPath(r, fl);
      [([cell isEnabled] ? croKey(@"croIvoryFace", [NSColor controlColor])
                         : croKey(@"croIvoryMuted", [NSColor controlColor])) setFill];
      [p fill];
      [[croKey(@"croInk", [NSColor blackColor]) colorWithAlphaComponent: 0.14] setStroke];
      /* GEO-08: a 1 pt stroke centres on the pixel, half a point in */
      p = croTokenPath(NSInsetRect(r, 0.5, 0.5), fl);
      [p setLineWidth: 1];
      [p stroke];
      {
        NSSize ts = [t sizeWithAttributes: a];
        [t drawAtPoint: NSMakePoint(NSMinX(r) + TokPadX, floor(NSMidY(r) - ts.height / 2)) withAttributes: a];
      }
      x += w + TokGap;
      if (ell)
        break;
    }
}

/* CMP-15: search glyph 10 pt from the leading edge, text from 34; the
 * clear button mirrors it at the trailing edge. libs-gui splits off
 * fixed 16 pt strips at the very edges. */
static IMP stockSearchBtn, stockSearchText, stockCancelBtn, stockSearchDraw;
static CroHook hSearchBtn, hSearchText, hCancelBtn, hSearchDraw;

@interface NSView (CromaticaTokenStyle)
- (NSString *) GSThemeStyle;
@end
@interface GSTheme (CromaticaTokenHostAPI)
- (NSColor *) cromaticaLabelColorForFamily: (NSString *)family active: (BOOL)active;
@end

@interface NSCell (CromaticaPrivate)
- (void) _drawBorderAndBackgroundWithFrame: (NSRect)f inView: (NSView *)v;
@end
static const CGFloat CroSearchLead = 10, CroSearchIcon = 16, CroSearchText = 32;

static NSRect
croSearchButtonRect(id self, SEL _cmd, NSRect r)
{
  CRO_PASS(hSearchBtn, NSRect (*)(id, SEL, NSRect), r);
  return NSMakeRect(NSMinX(r) + CroSearchLead, NSMinY(r), CroSearchIcon, NSHeight(r));
}

static NSRect
croCancelButtonRect(id self, SEL _cmd, NSRect r)
{
  CRO_PASS(hCancelBtn, NSRect (*)(id, SEL, NSRect), r);
  return NSMakeRect(NSMaxX(r) - CroSearchLead - CroSearchIcon, NSMinY(r), CroSearchIcon, NSHeight(r));
}

/* the text strip, centred on the field's height (GNUstep would pin a
 * line to the top of a 34 pt field) */
static NSRect
croSearchTextRect(id self, SEL _cmd, NSRect r)
{
  CRO_PASS(hSearchText, NSRect (*)(id, SEL, NSRect), r);
  CGFloat x = NSMinX(r) + CroSearchText;
  CGFloat end = NSMaxX(r) - CroSearchLead - CroSearchIcon - 4;
  NSFont *f = [self font];
  /* a typed line is the font's line height, which can be taller than
     ascender - descender (Cromatica Sans 16: 19.2 against 16 at 1.25x);
     a shorter strip clips the field editor and cuts p and g at the foot
     (password-manager, Vault, every scale) */
  CGFloat line = MAX([f defaultLineHeightForFont], [f ascender] - [f descender]);
  CGFloat h = MIN(NSHeight(r), ceil(line) + 6);
  return NSMakeRect(x, floor(NSMidY(r) - h / 2), MAX(0, end - x), h);
}

/* CMP-15 is a CMP-13 field with the glyphs inside it: the border and
 * background take the whole frame, not only the text strip. */
static void
croSearchDraw(id self, SEL _cmd, NSRect frame, NSView *view)
{
  CRO_PASS_VOID(hSearchDraw, void (*)(id, SEL, NSRect, NSView *), frame, view);
  NSRect tr = croSearchTextRect(self, _cmd, frame);

  /* NSActionCell's drawWithFrame:inView: records the control view, and
     -setStringValue: (so -clearSearch:) needs it to reach the field
     editor; this replacement skips that method, so record it here */
  if ([self controlView] != view)
    [self setControlView: view];
  [self _drawBorderAndBackgroundWithFrame: frame inView: view];
  /* a disabled field's glyphs dim with its text */
  [[self searchButtonCell] setEnabled: [self isEnabled]];
  [[self cancelButtonCell] setEnabled: [self isEnabled]];
  [[self searchButtonCell] drawWithFrame: croSearchButtonRect(self, _cmd, frame) inView: view];
  [self drawInteriorWithFrame: tr inView: view];
  if ([[self stringValue] length] > 0)
    [[self cancelButtonCell] drawWithFrame: croCancelButtonRect(self, _cmd, frame) inView: view];
}

/* Editing invalidates only the text strip, so the field's focus border
 * (drawn round the whole frame) would go stale: redraw all of it when
 * editing starts and ends. Added to NSSearchField, calling the inherited
 * method first. */
static IMP inhSearchBecome, inhSearchEnd;
static CroHook hSearchBecome, hSearchEnd;

static BOOL
croSearchBecome(id self, SEL _cmd)
{
  CRO_PASS(hSearchBecome, BOOL (*)(id, SEL));
  BOOL ok = ((BOOL (*)(id, SEL))inhSearchBecome)(self, _cmd);
  [self setNeedsDisplay: YES];
  return ok;
}

static void
croSearchEnd(id self, SEL _cmd, NSNotification *n)
{
  CRO_PASS_VOID(hSearchEnd, void (*)(id, SEL, id), n);
  ((void (*)(id, SEL, id))inhSearchEnd)(self, _cmd, n);
  [self setNeedsDisplay: YES];
}

/* CMP-13: a bezelled field's fill is the theme's (field, read-only or
 * disabled, drawn with the border); libs-gui then painted the default
 * text background over it, so read-only and disabled fields came out
 * white. Skip that when the cell still has the default background. */
static IMP stockFieldBackground, stockTitleRect, stockFormTitleRect;
static CroHook hFieldBackground, hTitleRect, hFormTitleRect;

static void
croFieldBackground(id self, SEL _cmd, NSRect frame, NSView *view)
{
  CRO_PASS_VOID(hFieldBackground, void (*)(id, SEL, NSRect, NSView *), frame, view);
  if ([self isBezeled] && [[self backgroundColor] isEqual: [NSColor textBackgroundColor]])
    return;
  ((void (*)(id, SEL, NSRect, NSView *))stockFieldBackground)(self, _cmd, frame, view);
}

/* CMP-12/13: text inset 10 (8 when the field is under 28 tall). libs-gui
 * puts bezelled text the border plus 3 in, about 5. titleRectForBounds:
 * is NSCell's, so it is added to NSTextFieldCell (once; it can't be
 * removed, so deactivating turns it into a pass-through). The editor
 * frame comes from the same rect, so typing lines up with the text.
 * Search fields lay out their own text rect; token fields keep theirs. */
static BOOL croInsetOn;

static NSRect
croTitleRect(id self, SEL _cmd, NSRect b)
{
  CRO_PASS(hTitleRect, NSRect (*)(id, SEL, NSRect), b);
  NSRect r;
  CGFloat want, d;

  r = ((NSRect (*)(id, SEL, NSRect))CroHookStock(&hTitleRect))(self, _cmd, b);
  if (!croInsetOn || ![self isBezeled]
      || [self isKindOfClass: [NSSearchFieldCell class]]
      || [self isKindOfClass: [NSTokenFieldCell class]])
    return r;
  want = NSMinX(b) + (NSHeight(b) < 28 ? 8 : 10);
  d = want - NSMinX(r);
  if (d > 0 && NSWidth(r) > 2 * d + 8)
    {
      r.origin.x += d;
      r.size.width -= 2 * d;
    }
  /* CMP-13: one line of text sits in the middle of a 32 or 34 pt field;
     libs-gui puts it at the top of the title rect, which left it high
     (found by the Observatory demo, 2026-12-22). A field with room for
     two lines or more keeps the top. */
  if ([self font] != nil)
    {
      CGFloat lh = ceil([[self font] defaultLineHeightForFont]);
      if (NSHeight(r) > lh + 2 && NSHeight(b) < 2 * lh + 4)
        {
          r.origin.y += floor((NSHeight(r) - lh) / 2);
          r.size.height = lh;
        }
    }
  return r;
}

/* CMP-12: the combo list showed GNUstep's vertical scroller, an empty
 * strip down its left side, even when every item fits. Lay the list out
 * as if the cell had no scroller when the items fit (the width then
 * leaves no room for one), and take it away from the scroll view. */
static IMP stockComboLayout;
static CroHook hComboLayout;

static void
croComboLayout(id self, SEL _cmd, NSComboBoxCell *cell)
{
  CRO_PASS_VOID(hComboLayout, void (*)(id, SEL, NSComboBoxCell *), cell);
  BOOL fits = [cell numberOfItems] <= [cell numberOfVisibleItems];
  BOOL had = [cell hasVerticalScroller];
  Ivar iv = class_getInstanceVariable(object_getClass(self), "_tableView");
  NSTableView *tv = iv ? object_getIvar(self, iv) : nil;

  if (fits && had)
    [cell setHasVerticalScroller: NO];
  ((void (*)(id, SEL, NSComboBoxCell *))stockComboLayout)(self, _cmd, cell);
  if (fits && had)
    [cell setHasVerticalScroller: YES];
  if ([tv enclosingScrollView] != nil)
    {
      [[tv enclosingScrollView] setHasVerticalScroller: had && !fits];
      /* items line up with the field's text, 10 in (the cell spacing
         is split either side of the column) */
      [tv setIntercellSpacing: NSMakeSize(16, [tv intercellSpacing].height)];
      [tv sizeLastColumnToFit];
    }
}

/* CMP-42 forms: NSFormCell is not a text-field cell, so its entry text
 * keeps libs-gui's border + 3 inset; move it to the CMP-13 10 pt (8 under
 * 28 pt), measured from the entry's bezel edge. */
static NSRect
croFormTitleRect(id self, SEL _cmd, NSRect b)
{
  CRO_PASS(hFormTitleRect, NSRect (*)(id, SEL, NSRect), b);
  NSRect r;
  CGFloat d;

  r = ((NSRect (*)(id, SEL, NSRect))CroHookStock(&hFormTitleRect))(self, _cmd, b);
  if (!croInsetOn || ![self isBezeled])
    return r;
  d = (NSHeight(b) < 28 ? 8 : 10) - ([[GSTheme theme] sizeForBorderType: NSBezelBorder].width + 3);
  if (d > 0 && NSWidth(r) > 2 * d + 8)
    {
      r.origin.x += d;
      r.size.width -= 2 * d;
    }
  return r;
}

static BOOL
croIsTextPush(NSButtonCell *c)
{
  NSBezelStyle bs = [c bezelStyle];
  return [c isBordered] && [[c title] length] > 0
    && !([c image] != nil && [c imagePosition] != NSNoImage)
    && (bs == NSRoundedBezelStyle || bs == NSRegularSquareBezelStyle
        || bs == NSTexturedRoundedBezelStyle || bs == NSTexturedSquareBezelStyle);
}

/* GEO-05 optical centre for push-button labels. libs-gui centres the
 * whole line box (ascender to descender) in the title rect, which puts
 * the capitals about a point low. The spec centres the cap height on the
 * control's centre moved up and left by
 * |o| = (min(3.2, .09H) - min(1.4, .045H)) / 2: shift the title rect by
 * the difference. Bordered text-only push buttons only; icons, check
 * boxes and radios keep their own layout. */
static IMP stockButtonTitle;
static CroHook hButtonTitle;

/* The label colour of a push button in a coloured style. */
static NSAttributedString *
croFamilyLabel(NSButtonCell *c, NSAttributedString *t, NSView *v)
{
  /* CMP-02/03 and CromaticaSuggested: a plain AppKit button given a
     coloured style by -setGSThemeStyle: (not a Trellis button, whose pack
     colours its label) takes the family's label colour, not ink (found
     by the Files demo's Empty Trash, 2026-12-22). */
  if ([t length] > 0 && [v respondsToSelector: @selector(GSThemeStyle)])
    {
      NSString *st = [v GSThemeStyle];
      NSString *fam = nil;
      if ([st isEqualToString: @"CromaticaPrimary"] || [st isEqualToString: @"CromaticaDestructive"])
        fam = @"cinnabar";
      else if ([st isEqualToString: @"CromaticaSuggested"] || CromaticaIsOnToggle(c))
        fam = @"petrol";               /* CMP-05: an on toggle is petrol */
      if (fam != nil)
        {
          /* INA-01: the muted inactive surface (CromaticaTheme
             -drawButton:) carries an ink label, the active one white */
          /* the same test as the face (CROMATICA_DEBUG_INACTIVE too) */
          BOOL active = !CromaticaViewInInactiveWindow(v);
          /* the face mutes only in its normal state (CromaticaTheme
             -drawButton:): an on toggle or a pressed button keeps its
             colour in an inactive window, so it keeps the white label
             (a checked filter chip read ink on petrol) */
          if (!active && ([c state] == NSOnState || [c isHighlighted]))
            active = YES;
          /* nor does a disabled one (croColouredState): it keeps the
             active label at 0.78, not ink on its dim face (#785 item 5:
             Observatory's Save changes, dark, inactive: 1.8:1) */
          if (!active && ![c isEnabled])
            active = YES;
          NSColor *col = [[GSTheme theme] cromaticaLabelColorForFamily: fam active: active];
          NSMutableAttributedString *m = [[t mutableCopy] autorelease];
          if (![c isEnabled])
            col = [col colorWithAlphaComponent: 0.78];
          [m addAttribute: NSForegroundColorAttributeName value: col range: NSMakeRange(0, [m length])];
          t = m;
        }
    }
  return t;
}

static NSRect
croButtonTitle(id self, SEL _cmd, NSAttributedString *t, NSRect f, NSView *v)
{
  CRO_PASS(hButtonTitle, NSRect (*)(id, SEL, NSAttributedString *, NSRect, NSView *), t, f, v);
  NSButtonCell *c = self;
  NSFont *font;
  NSRect b;
  CGFloat H, o, desc, cap, capMidLibs, want, dy;

  if ([t length] == 0 || ![v isKindOfClass: [NSButton class]] || !croIsTextPush(c))
    /* a coloured button that isn't a text push for GEO-05 (the stock
       Save panel's OK has no bezel style set) still takes its family's
       label: controlTextColor read ink on cinnabar (#785 item 7) */
    return ((NSRect (*)(id, SEL, NSAttributedString *, NSRect, NSView *))stockButtonTitle)(self, _cmd,
             [v isKindOfClass: [NSButton class]] && [c isBordered] ? croFamilyLabel(c, t, v) : t, f, v);
  font = [t attribute: NSFontAttributeName atIndex: 0 effectiveRange: NULL] ?: [c font];
  b = [v bounds];
  H = NSHeight(b);
  /* GEO-07 compact tier: a fixed frame under 28 pt keeps its size and
     draws its label at 15 */
  if (H < 28 && [font pointSize] > 15)
    {
      NSMutableAttributedString *m = [[t mutableCopy] autorelease];
      font = [NSFont fontWithName: [font fontName] size: 15] ?: font;
      [m addAttribute: NSFontAttributeName value: font range: NSMakeRange(0, [m length])];
      t = m;
    }
  t = croFamilyLabel(c, t, v);
  o = (MIN(3.2, 0.09 * H) - MIN(1.4, 0.045 * H)) / 2;
  desc = -[font descender]; cap = [font capHeight];
  if (cap <= 0)
    {
      /* GNUstep's backends report no cap height: take the H's bounds */
      NSRect hb = [font boundingRectForGlyph: [font glyphWithName: @"H"]];
      cap = NSMaxY(hb) > 0 ? NSMaxY(hb) : 0.65 * [font pointSize];
    }
  /* distance down from the frame's top edge */
  /* libs-gui centres the line box ([t size].height, which carries the
     font's extra line gap above the baseline) in f; the baseline sits a
     descender above the box's bottom */
  {
    CGFloat lh = [t size].height;
    capMidLibs = (([v isFlipped] ? NSMinY(f) - NSMinY(b) : NSMaxY(b) - NSMaxY(f))
                  + NSHeight(f) / 2 - lh / 2 + lh - desc - cap / 2);
  }
  want = H / 2 - o;
  dy = want - capMidLibs;               /* + moves the label down */
  f.origin.y += [v isFlipped] ? dy : -dy;
  f.origin.x -= o;
  /* TOK-07j: an on-colour label on a coloured plane carries a faint shadow
     (rgba(0,0,0,.22), blur 0.9, y 0.5); never on ink labels, disabled or
     inactive ones (their labels aren't the on-colour) */
  if ([t length] && [c isEnabled]
      && CromaticaIsOnColourLabel([t attribute: NSForegroundColorAttributeName atIndex: 0 effectiveRange: NULL]))
    {
      /* GNUstep's glyph drawing ignores NSShadow, so the shadow is the
         label drawn first, 0.5 pt down, in black at 22% (no blur) */
      NSMutableAttributedString *sh = [[t mutableCopy] autorelease];
      NSRect sf = f;
      [sh addAttribute: NSForegroundColorAttributeName
                 value: [NSColor colorWithCalibratedWhite: 0.0 alpha: 0.22]
                 range: NSMakeRange(0, [sh length])];
      sf.origin.y += [v isFlipped] ? 0.5 : -0.5;
      ((NSRect (*)(id, SEL, NSAttributedString *, NSRect, NSView *))stockButtonTitle)(self, _cmd, sh, sf, v);
    }
  return ((NSRect (*)(id, SEL, NSAttributedString *, NSRect, NSView *))stockButtonTitle)(self, _cmd, t, f, v);
}

/* GEO-04 push-button size (TOK-08c height 34):
 *   W = max(round(2.4 H), ceil(advance) + 2 max(16, .48 H))
 * for the same bordered, text-only push buttons as the GEO-05 label; the
 * size -sizeToFit and layout code ask for. Fixed frames are the app's. */
/* ART-02 symbolic icons: the theme ships them as one-colour shapes
 * (ThemeImages, the -symbolic TIFFs). Trellis tints a symbolic image in its
 * own flat cells, but a bezelled button's image is drawn by NSButtonCell
 * as it is: ink on cinnabar and on dark graphite. Draw it in the label's
 * colour instead. The tinted copy is made once per image, colour and
 * representation, straight from the pixels (no offscreen window). */
static IMP stockButtonImage;
static CroHook hButtonImage;
static NSMapTable *croTintedIcons;   /* image (weak) -> colour key -> image */

static BOOL
croImageIsSymbolic(NSImage *img)
{
  static BOOL (*trIsSymbolic)(NSImage *) = NULL;
  static BOOL looked = NO;
  BOOL bitmap = NO;

  if (img == nil)
    return NO;
  for (NSImageRep *r in [img representations])
    if ([r isKindOfClass: [NSBitmapImageRep class]])
      bitmap = YES;
  if (!bitmap)
    return NO;   /* a vector (Trellis's own icon) draws in the current colour itself */
  if ([[img name] hasSuffix: @"-symbolic"])
    return YES;
  if (!looked)
    {
      trIsSymbolic = (BOOL (*)(NSImage *))dlsym(RTLD_DEFAULT, "TRIconImageIsSymbolic");
      looked = YES;
    }
  return trIsSymbolic != NULL && trIsSymbolic(img);
}

static NSImage *
croTintedIcon(NSImage *img, NSColor *colour)
{
  NSColor *c = [colour colorUsingColorSpaceName: NSCalibratedRGBColorSpace];
  CGFloat tr, tg, tb, ta;
  NSString *key;
  NSMutableDictionary *byKey;
  NSImage *out;

  if (c == nil)
    return nil;
  [c getRed: &tr green: &tg blue: &tb alpha: &ta];
  key = [NSString stringWithFormat: @"%.3f/%.3f/%.3f/%.3f", tr, tg, tb, ta];
  if (croTintedIcons == nil)
    croTintedIcons = RETAIN([NSMapTable weakToStrongObjectsMapTable]);
  byKey = [croTintedIcons objectForKey: img];
  if (byKey == nil)
    {
      byKey = [NSMutableDictionary dictionary];
      [croTintedIcons setObject: byKey forKey: img];
    }
  if ((out = [byKey objectForKey: key]) != nil)
    return out;
  out = AUTORELEASE([[NSImage alloc] initWithSize: [img size]]);
  for (NSImageRep *r in [img representations])
    {
      NSBitmapImageRep *src = (NSBitmapImageRep *)r, *dst;
      NSInteger w, h, x, y;

      if (![r isKindOfClass: [NSBitmapImageRep class]])
        continue;
      w = [src pixelsWide];
      h = [src pixelsHigh];
      dst = AUTORELEASE([[NSBitmapImageRep alloc]
              initWithBitmapDataPlanes: NULL pixelsWide: w pixelsHigh: h
                         bitsPerSample: 8 samplesPerPixel: 4 hasAlpha: YES isPlanar: NO
                        colorSpaceName: NSCalibratedRGBColorSpace
                           bytesPerRow: w * 4 bitsPerPixel: 32]);
      if (dst == nil)
        continue;
      for (y = 0; y < h; y++)
        for (x = 0; x < w; x++)
          {
            NSColor *px = [src colorAtX: x y: y];
            CGFloat a = (px ? [px alphaComponent] : 0) * ta;
            unsigned char *d = [dst bitmapData] + y * w * 4 + x * 4;
            /* premultiplied, as GNUstep's default bitmap format */
            d[0] = (unsigned char)lround(255 * tr * a);
            d[1] = (unsigned char)lround(255 * tg * a);
            d[2] = (unsigned char)lround(255 * tb * a);
            d[3] = (unsigned char)lround(255 * a);
          }
      [dst setSize: [src size]];
      [out addRepresentation: dst];
    }
  if ([[out representations] count] == 0)
    return nil;
  [byKey setObject: out forKey: key];
  return out;
}

/* INA-01: a checked checkbox or radio in an inactive window shows the
 * muted, flat glyph with an ink mark (gen-glyphs.py, -inactive). The
 * images libs-gui hands the cell are matched by name, or by identity
 * with the named images, since a copy may have lost its name. Returns
 * nil for any other image. */
static NSImage *
croInactiveCheckImage(NSImage *img)
{
  static NSDictionary *byName = nil;
  static NSMutableDictionary *loaded = nil;
  static NSMapTable *byImage = nil;
  NSString *kind, *file, *path;
  NSImage *out;

  if (img == nil)
    return nil;
  if (byName == nil)
    {
      NSEnumerator *e;
      NSString *n;

      byName = [[NSDictionary alloc] initWithObjectsAndKeys:
        @"common_SwitchOn", @"common_SwitchOn", @"common_SwitchOn", @"common_SwitchOn-dark",
        @"common_SwitchOn", @"NSHighlightedSwitch", @"common_SwitchOn", @"GSSwitchSelected",
        @"common_RadioOn", @"common_RadioOn", @"common_RadioOn", @"common_RadioOn-dark",
        @"common_RadioOn", @"NSHighlightedRadioButton", @"common_RadioOn", @"GSRadioSelected", nil];
      loaded = [NSMutableDictionary new];
      byImage = RETAIN([NSMapTable mapTableWithKeyOptions: NSPointerFunctionsOpaqueMemory | NSPointerFunctionsOpaquePersonality
                                             valueOptions: NSPointerFunctionsStrongMemory]);
      e = [byName keyEnumerator];
      while ((n = [e nextObject]) != nil)
        {
          NSImage *named = [NSImage imageNamed: n];
          if (named != nil)
            [byImage setObject: [byName objectForKey: n] forKey: named];
        }
    }
  kind = [img name] ? [byName objectForKey: [img name]] : nil;
  if (kind == nil)
    kind = [byImage objectForKey: img];
  if (kind == nil)
    return nil;
  file = [kind stringByAppendingString: CromaticaIsDark() ? @"-inactive-dark" : @"-inactive"];
  out = [loaded objectForKey: file];
  if (out == nil)
    {
      path = [[[GSTheme theme] bundle] pathForResource: file ofType: @"tiff" inDirectory: @"ThemeImages"];
      out = path ? AUTORELEASE([[NSImage alloc] initWithContentsOfFile: path]) : nil;
      if (out == nil)
        return nil;
      [out setSize: [img size]];
      [loaded setObject: out forKey: file];
    }
  return out;
}

static void
croButtonImage(id self, SEL _cmd, NSImage *img, NSRect f, NSView *v)
{
  CRO_PASS_VOID(hButtonImage, void (*)(id, SEL, NSImage *, NSRect, NSView *), img, f, v);
  NSButtonCell *c = self;

  if ([c state] == NSOnState && CromaticaViewInInactiveWindow(v))
    {
      NSImage *muted = croInactiveCheckImage(img);
      if (muted != nil)
        img = muted;
    }
  if (croImageIsSymbolic(img))
    {
      NSAttributedString *t = [c attributedTitle];
      NSColor *col = [t length] ? [t attribute: NSForegroundColorAttributeName atIndex: 0 effectiveRange: NULL] : nil;
      NSImage *tinted;

      if (col == nil && [v respondsToSelector: @selector(GSThemeStyle)])
        {
          NSString *st = [(id)v GSThemeStyle];
          NSString *fam = [st isEqualToString: @"CromaticaPrimary"] || [st isEqualToString: @"CromaticaDestructive"]
            ? @"cinnabar" : [st isEqualToString: @"CromaticaSuggested"] ? @"petrol" : nil;
          if (fam != nil)
            {
              /* the face's rule (croButtonTitle): an on, pressed or
                 disabled button keeps its colour, so its active label */
              col = [[GSTheme theme] cromaticaLabelColorForFamily: fam
                                                          active: !CromaticaViewInInactiveWindow(v)
                                                                  || [c state] == NSOnState || [c isHighlighted]
                                                                  || ![c isEnabled]];
            }
        }
      if (col == nil)
        col = [NSColor controlTextColor];
      if ((tinted = croTintedIcon(img, col)) != nil)
        img = tinted;
    }
  ((void (*)(id, SEL, NSImage *, NSRect, NSView *))stockButtonImage)(self, _cmd, img, f, v);
}

static IMP stockButtonCellSize;
static CroHook hButtonCellSize;

static NSSize
croButtonCellSize(id self, SEL _cmd)
{
  CRO_PASS(hButtonCellSize, NSSize (*)(id, SEL));
  NSSize s = ((NSSize (*)(id, SEL))stockButtonCellSize)(self, _cmd);
  CGFloat H = 34, adv;

  if (![self isKindOfClass: [NSButtonCell class]] || [self isKindOfClass: [NSPopUpButtonCell class]]
      || !croIsTextPush(self))
    return s;
  adv = [[self attributedTitle] size].width;
  s.height = MAX(s.height, H);
  s.width = ceil(MAX(round(2.4 * s.height), ceil(adv) + 2 * MAX(16, 0.48 * s.height)));
  return s;
}

/* WIN-03/GEO-07: libs-gui's toolbar item layout (GSToolbarBackView
 * -layout) drops any item view taller than 32 pt in the default size
 * mode, so a 34 pt push button or search field (GEO-04, TOK-08) vanished
 * from the header tool zone (found by the Observatory demo, 2026-12-22).
 * Put such a view back, up to 40 pt, and size the item round it. */
static IMP stockToolbarBackLayout;
static CroHook hToolbarBackLayout;

static void
croToolbarBackLayout(id self, SEL _cmd)
{
  CRO_PASS_VOID(hToolbarBackLayout, void (*)(id, SEL));
  NSToolbarItem *it;
  NSView *view;
  NSSize s;
  CGFloat w, h;

  ((void (*)(id, SEL))stockToolbarBackLayout)(self, _cmd);
  if (![self respondsToSelector: @selector(toolbarItem)])
    return;
  it = [self performSelector: @selector(toolbarItem)];
  view = [it view];
  if (view == nil || [view superview] != nil || NSHeight([view frame]) > 40
      || [[it toolbar] displayMode] != NSToolbarDisplayModeIconOnly)
    return;
  [(NSView *)self addSubview: view];
  s = [(NSView *)self frame].size;
  w = MAX(s.width, NSWidth([view frame]) + 20);
  h = MAX(s.height, NSHeight([view frame]) + 2);
  [(NSView *)self setFrameSize: NSMakeSize(w, h)];
  [view setFrameOrigin: NSMakePoint(floor((w - NSWidth([view frame])) / 2),
                                    floor((h - NSHeight([view frame])) / 2))];
}

/* Chain-safe hooks (CromaticaHook.h). Each class has its own method
   except titleRectForBounds:, which NSTextFieldCell and NSFormCell inherit
   from NSCell: ours is added to them and calls the superclass's method as
   it is at each call. NSTokenFieldCell inherits drawInteriorWithFrame:
   and adding its own copy doesn't take under this runtime, so
   NSTextFieldCell's is hooked and passes every other cell through. */
static CroHook hTokenInterior = { "NSTextFieldCell", "drawInteriorWithFrame:inView:",
                                  (IMP)croTokenDrawInterior, &stockTokenDrawInterior, YES };
static CroHook hSearchBtn = { "NSSearchFieldCell", "searchButtonRectForBounds:", (IMP)croSearchButtonRect,
                              &stockSearchBtn };
static CroHook hCancelBtn = { "NSSearchFieldCell", "cancelButtonRectForBounds:", (IMP)croCancelButtonRect,
                              &stockCancelBtn };
static CroHook hSearchText = { "NSSearchFieldCell", "searchTextRectForBounds:", (IMP)croSearchTextRect,
                               &stockSearchText };
static CroHook hSearchDraw = { "NSSearchFieldCell", "drawWithFrame:inView:", (IMP)croSearchDraw, &stockSearchDraw };
static CroHook hTitleRect = { "NSTextFieldCell", "titleRectForBounds:", (IMP)croTitleRect, &stockTitleRect, YES };
static CroHook hFormTitleRect = { "NSFormCell", "titleRectForBounds:", (IMP)croFormTitleRect,
                                  &stockFormTitleRect, YES };
static CroHook hButtonTitle = { "NSButtonCell", "drawTitle:withFrame:inView:", (IMP)croButtonTitle,
                                &stockButtonTitle };
static CroHook hButtonCellSize = { "NSButtonCell", "cellSize", (IMP)croButtonCellSize, &stockButtonCellSize };
static CroHook hButtonImage = { "NSButtonCell", "drawImage:withFrame:inView:", (IMP)croButtonImage,
                                &stockButtonImage };
static CroHook hComboLayout = { "GSComboWindow", "layoutWithComboBoxCell:", (IMP)croComboLayout,
                                &stockComboLayout };
static CroHook hFieldBackground = { "NSTextFieldCell", "_drawBackgroundWithFrame:inView:",
                                    (IMP)croFieldBackground, &stockFieldBackground };
/* every text field (search fields and combo boxes included): the field
   editor covers only the text, so the CMP-13 focus border round the whole
   field went stale when focus moved by a click */
static CroHook hSearchBecome = { "NSTextField", "becomeFirstResponder", (IMP)croSearchBecome, &inhSearchBecome };
static CroHook hSearchEnd = { "NSTextField", "textDidEndEditing:", (IMP)croSearchEnd, &inhSearchEnd };
static CroHook hToolbarBackLayout = { "GSToolbarBackView", "layout", (IMP)croToolbarBackLayout,
                                      &stockToolbarBackLayout };
static CroHook *croTokenHooks[] = {
  &hTokenInterior, &hSearchBtn, &hCancelBtn, &hSearchText, &hSearchDraw, &hTitleRect, &hFormTitleRect,
  &hButtonTitle, &hButtonCellSize, &hButtonImage, &hComboLayout, &hFieldBackground, &hSearchBecome,
  &hSearchEnd, &hToolbarBackLayout };

void
CromaticaTokenActivate(void)
{
  size_t i;

  for (i = 0; i < sizeof croTokenHooks / sizeof croTokenHooks[0]; i++)
    CroHookSet(croTokenHooks[i], YES);
  croInsetOn = YES;
}

void
CromaticaTokenDeactivate(void)
{
  size_t i;

  croInsetOn = NO;
  for (i = 0; i < sizeof croTokenHooks / sizeof croTokenHooks[0]; i++)
    CroHookSet(croTokenHooks[i], NO);
  [croTintedIcons removeAllObjects];
}
