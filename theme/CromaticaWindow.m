/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaWindow: the Cromatica window chrome (WIN-01..06).
 *
 * Where GNUstep draws its own decorations (the backend's
 * handlesWindowDecorations is NO: GSX11HandlesWindowDecorations NO, or
 * GSBackHandlesWindowDecorations NO, which the theme's GSThemeDomain sets
 * through gnustep-cli's GSThemeInstallBackendDefaults), the theme returns
 * its own decoration view. It draws:
 *   - the 60 pt header (WIN-01b) with the TOK-02 header gradient and its
 *     bottom rule, and the 1 pt frame outline (WIN-01a);
 *   - the identity plane (WIN-02): a full-height plane in the app family
 *     whose trailing edge is one S-curve, with the app name, a chevron and
 *     the window title as subtitle; it is the application-menu button;
 *   - the junction triad (WIN-04): minimise, maximise, close as one GEO-01
 *     silhouette cut by GEO-03 seams; clicks follow the drawn seams;
 *   - inactive windows (WIN-05) and utility / panel windows (WIN-06).
 * Moving and resizing ask the window manager (_NET_WM_MOVERESIZE), as the
 * Adwaita theme does, and fall back to GNUstep's own loops. Where the
 * window manager decorates, everything here stays out of the way (FB-02).
 */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import <GNUstepGUI/GSWindowDecorationView.h>
#import <GNUstepGUI/GSDisplayServer.h>
#import <GNUstepGUI/GSToolbarView.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <GNUstepBase/GNUstep.h>
#import "CromaticaPainter.h"
#import "CromaticaWindow.h"
#import "CromaticaHook.h"
#import "CromaticaWindowSystem.h"
#import "CromaticaMotion.h"
#include <math.h>

#ifndef _WIN32
#include <X11/Xlib.h>
#include <X11/Xatom.h>
#endif
#include <string.h>

extern BOOL CromaticaIsDark(void);

/* APP-01: identity-family colour names, e.g. CROID(@"Face") ->
   croOliveFace, CROON() -> croOnOlive */
#define CROID(tone) [NSString stringWithFormat: @"cro%@%@", CromaticaAppFamilyKey(), (tone)]
#define CROON() [@"croOn" stringByAppendingString: CromaticaAppFamilyKey()]
extern BOOL CromaticaIsHighContrast(void);

@interface GSStandardWindowDecorationView (CromaticaPrivate)
- (void) moveWindowStartingWithEvent: (NSEvent *)event;
- (void) resizeWindowStartingWithEvent: (NSEvent *)event;
@end

@interface NSToolbar (CromaticaPrivate)
- (GSToolbarView *) _toolbarView;
@end

@interface GSWindowDecorationView (CromaticaToolbar)
- (void) adjustToolbarView: (GSToolbarView *)tv;
- (void) addToolbarView: (GSToolbarView *)tv;
- (void) removeToolbarView: (GSToolbarView *)tv;
@end

@interface GSToolbarView (CromaticaPrivate)
- (void) _reload;
- (CGFloat) _heightFromLayout;
@end

@interface GSTheme (CromaticaWindowPainter)
- (CromaticaPainter *) painter;
@end

static NSColor *
WCOL(NSString *key)
{
  NSColor *c = [[[GSTheme theme] colors] colorWithKey: key];
  return c ? c : [NSColor magentaColor];
}

static NSColor *
WINK(CGFloat alpha)
{
  return [WCOL(@"croInk") colorWithAlphaComponent: alpha];
}

extern BOOL CromaticaIsHighContrast(void);

/* Disabled ink: 36% (TOK-03.disabledText); 70% in high contrast, about
 * 5.5:1, so disabled items stay readable (TOK-13 item 3). */
#define WDISABLED (CromaticaIsHighContrast() ? WINK(0.70) : WINK(0.36))

/* ---- window manager (EWMH), X11 backend only ------------------------- */
/* CromaticaWindowWin.m has the same functions for Windows. */

enum { CroMoveResizeSizeTopLeft = 0, CroMoveResizeSizeTop, CroMoveResizeSizeTopRight,
       CroMoveResizeSizeRight, CroMoveResizeSizeBottomRight, CroMoveResizeSizeBottom,
       CroMoveResizeSizeBottomLeft, CroMoveResizeSizeLeft, CroMoveResizeMove };

#ifndef _WIN32
static Display *
croDisplay(void)
{
  GSDisplayServer *server = GSCurrentServer();
  Class x11 = NSClassFromString(@"XGServer");

  if (server == nil || x11 == Nil || ![server isKindOfClass: x11])
    return NULL;
  return (Display *)[server serverDevice];
}

static Window
croXWindow(NSWindow *w)
{
  if ([w windowNumber] <= 0)
    return None;
  return (Window)[GSCurrentServer() windowDevice: [w windowNumber]];
}
#endif

/* The rounded menu body in r: radius rad, the top-left square when asked. */
static NSBezierPath *
croMenuOutline(NSRect r, CGFloat rad, BOOL squareTopLeft, BOOL flipped)
{
  NSBezierPath *p = [NSBezierPath bezierPath];
  CGFloat x0 = NSMinX(r), x1 = NSMaxX(r);
  /* in view coordinates: the screen top is minY when flipped */
  CGFloat top = flipped ? NSMinY(r) : NSMaxY(r), bot = flipped ? NSMaxY(r) : NSMinY(r);
  CGFloat s = flipped ? 1 : -1;   /* +s moves down on screen */
  CGFloat k = 0.4477 * rad;       /* (1 - kappa) * rad */

  if (squareTopLeft)
    [p moveToPoint: NSMakePoint(x0, top)];
  else
    {
      [p moveToPoint: NSMakePoint(x0, top + s * rad)];
      [p curveToPoint: NSMakePoint(x0 + rad, top) controlPoint1: NSMakePoint(x0, top + s * k)
        controlPoint2: NSMakePoint(x0 + k, top)];
    }
  [p lineToPoint: NSMakePoint(x1 - rad, top)];
  [p curveToPoint: NSMakePoint(x1, top + s * rad) controlPoint1: NSMakePoint(x1 - k, top)
    controlPoint2: NSMakePoint(x1, top + s * k)];
  [p lineToPoint: NSMakePoint(x1, bot - s * rad)];
  [p curveToPoint: NSMakePoint(x1 - rad, bot) controlPoint1: NSMakePoint(x1, bot - s * k)
    controlPoint2: NSMakePoint(x1 - k, bot)];
  [p lineToPoint: NSMakePoint(x0 + rad, bot)];
  [p curveToPoint: NSMakePoint(x0, bot - s * rad) controlPoint1: NSMakePoint(x0 + k, bot)
    controlPoint2: NSMakePoint(x0, bot - s * k)];
  [p closePath];
  return p;
}

/* MNU-01/02: menus are popovers with radius-3 corners, except that a
 * list attached to a control or to the identity plane has a square
 * top-left corner. The backend rounds every popover corner alike, so it
 * leaves them square (GSBackPopoverCornerRadius 0) and the theme cuts
 * the corners here. Only when they can show: a compositing manager owns
 * _NET_WM_CM_Sn and the menu window has an alpha channel (depth 32);
 * otherwise a cleared corner would show black, and the menu stays
 * square with a square border (FB: as before). */
#ifndef _WIN32
static char croAlphaKey;

BOOL
croMenuCanCutCorners(NSWindow *w)
{
  Display *d = croDisplay();
  Window xw;
  NSNumber *alpha;
  char name[32];

  if (d == NULL || w == nil || (xw = croXWindow(w)) == None)
    return NO;
  alpha = objc_getAssociatedObject(w, &croAlphaKey);
  if (alpha == nil)
    {
      XWindowAttributes at;

      if (!XGetWindowAttributes(d, xw, &at))
        return NO;
      alpha = [NSNumber numberWithBool: at.depth == 32];
      objc_setAssociatedObject(w, &croAlphaKey, alpha, OBJC_ASSOCIATION_RETAIN);
    }
  if (![alpha boolValue])
    return NO;
  snprintf(name, sizeof name, "_NET_WM_CM_S%d", DefaultScreen(d));
  return XGetSelectionOwner(d, XInternAtom(d, name, False)) != None;
}
#endif

void
CromaticaMenuShape(NSView *v, BOOL squareTopLeft, NSColor *border, BOOL openTop)
{
  NSRect b = [v bounds];
  CGFloat r = 3;
  BOOL fl = [v isFlipped];
  NSBezierPath *shape, *outside;
  NSGraphicsContext *ctx = [NSGraphicsContext currentContext];

  if (!croMenuCanCutCorners([v window]))
    {
      /* square: a 1 pt border (none along an attached top) */
      [border set];
      NSRectFillUsingOperation(NSMakeRect(NSMinX(b), NSMinY(b), 1, NSHeight(b)), NSCompositeSourceOver);
      NSRectFillUsingOperation(NSMakeRect(NSMaxX(b) - 1, NSMinY(b), 1, NSHeight(b)), NSCompositeSourceOver);
      /* top and bottom between the sides: a translucent ink drawn
         twice made the corners darker */
      NSRectFillUsingOperation(NSMakeRect(NSMinX(b) + 1, fl ? NSMaxY(b) - 1 : NSMinY(b), NSWidth(b) - 2, 1),
                               NSCompositeSourceOver);
      if (!openTop)
        NSRectFillUsingOperation(NSMakeRect(NSMinX(b) + 1, fl ? NSMinY(b) : NSMaxY(b) - 1, NSWidth(b) - 2, 1),
                                 NSCompositeSourceOver);
      return;
    }
  shape = croMenuOutline(NSInsetRect(b, 0.5, 0.5), r, squareTopLeft, fl);
  /* clear everything outside the rounded body */
  outside = croMenuOutline(b, r, squareTopLeft, fl);
  [outside appendBezierPathWithRect: NSInsetRect(b, -1, -1)];
  [outside setWindingRule: NSEvenOddWindingRule];
  /* a path fill ignores the compositing operation here; a rect fill
     honours it, so clip to the outside and clear the bounds */
  [ctx saveGraphicsState];
  [outside addClip];
  NSRectFillUsingOperation(b, NSCompositeClear);
  [ctx restoreGraphicsState];
  [border setStroke];
  [shape setLineWidth: 1.0];
  [shape stroke];
  if (openTop)
    {
      /* attached to the plane: no border along the top */
      NSRect top = NSMakeRect(NSMinX(b) + 1, fl ? NSMinY(b) : NSMaxY(b) - 1, NSWidth(b) - 1 - r, 1);
      [[(id)[GSTheme theme] menuBackgroundColor] set];
      NSRectFill(top);
    }
}

#ifndef _WIN32
static BOOL
croSupports(Display *d, const char *name)
{
  static Display *cachedFor = NULL;
  static Atom *atoms = NULL;
  static unsigned long count = 0;
  static NSTimeInterval at = 0;
  NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
  Atom want = XInternAtom(d, name, False);
  unsigned long i;

  if (d != cachedFor || now - at > 5.0 || now < at)
    {
      Atom type;
      int format;
      unsigned long n = 0, rest;
      unsigned char *data = NULL;

      free(atoms);
      atoms = NULL;
      count = 0;
      if (XGetWindowProperty(d, DefaultRootWindow(d), XInternAtom(d, "_NET_SUPPORTED", False),
                             0, 4096, False, XA_ATOM, &type, &format, &n, &rest, &data) == Success
          && data != NULL)
        {
          atoms = malloc(n * sizeof(Atom));
          if (atoms != NULL)
            {
              memcpy(atoms, data, n * sizeof(Atom));
              count = n;
            }
          XFree(data);
        }
      cachedFor = d;
      at = now;
    }
  for (i = 0; i < count; i++)
    if (atoms[i] == want)
      return YES;
  return NO;
}

static void
croSendToRoot(Display *d, Window w, const char *type, long l0, long l1, long l2, long l3, long l4)
{
  XEvent e;

  memset(&e, 0, sizeof(e));
  e.xclient.type = ClientMessage;
  e.xclient.window = w;
  e.xclient.message_type = XInternAtom(d, type, False);
  e.xclient.format = 32;
  e.xclient.data.l[0] = l0;
  e.xclient.data.l[1] = l1;
  e.xclient.data.l[2] = l2;
  e.xclient.data.l[3] = l3;
  e.xclient.data.l[4] = l4;
  XSendEvent(d, DefaultRootWindow(d), False, SubstructureRedirectMask | SubstructureNotifyMask, &e);
  XFlush(d);
}

/* Hand a move or resize to the window manager. It follows the pointer
 * only while the button it is told about is down, so ask the X server
 * which one that is. */
BOOL
croWMMoveResize(NSWindow *w, int direction)
{
  Display *d = croDisplay();
  Window xw = d ? croXWindow(w) : None;
  Window root, child;
  int x, y, wx, wy, button = 0;
  unsigned int mask;

  if (xw == None || !croSupports(d, "_NET_WM_MOVERESIZE")
      || !XQueryPointer(d, DefaultRootWindow(d), &root, &child, &x, &y, &wx, &wy, &mask))
    return NO;
  if (mask & Button1Mask) button = 1;
  else if (mask & Button2Mask) button = 2;
  else if (mask & Button3Mask) button = 3;
  if (button == 0)
    return NO;
  XUngrabPointer(d, CurrentTime);
  croSendToRoot(d, xw, "_NET_WM_MOVERESIZE", x, y, direction, button, 1);
  return YES;
}

/* 1 if the left button is down, 0 if not, -1 if X can't say. */
int
croButtonDown(void)
{
  Display *d = croDisplay();
  Window root, child;
  int x, y, wx, wy;
  unsigned int mask;

  if (d == NULL || !XQueryPointer(d, DefaultRootWindow(d), &root, &child, &x, &y, &wx, &wy, &mask))
    return -1;
  return (mask & Button1Mask) ? 1 : 0;
}

/* The menu loop blocks in -nextEventMatchingMask:; push our requests to
 * the X server first, or the panel shows late or stale. */
void
croXFlush(void)
{
  Display *d = croDisplay();
  if (d != NULL)
    XFlush(d);
}

BOOL
croWMIsMaximized(NSWindow *w)
{
  Display *d = croDisplay();
  Window xw = d ? croXWindow(w) : None;
  Atom type, v, h;
  int format;
  unsigned long n, rest, i;
  unsigned char *data = NULL;
  BOOL hv = NO, hh = NO;

  if (xw == None)
    return NO;
  v = XInternAtom(d, "_NET_WM_STATE_MAXIMIZED_VERT", False);
  h = XInternAtom(d, "_NET_WM_STATE_MAXIMIZED_HORZ", False);
  if (XGetWindowProperty(d, xw, XInternAtom(d, "_NET_WM_STATE", False), 0, 64, False, XA_ATOM,
                         &type, &format, &n, &rest, &data) == Success && data != NULL)
    {
      for (i = 0; i < n; i++)
        {
          hv = hv || ((Atom *)data)[i] == v;
          hh = hh || ((Atom *)data)[i] == h;
        }
      XFree(data);
    }
  return hv && hh;
}

BOOL
croWMToggleMaximized(NSWindow *w)
{
  Display *d = croDisplay();
  Window xw = d ? croXWindow(w) : None;

  if (xw == None || !croSupports(d, "_NET_WM_STATE_MAXIMIZED_VERT")
      || !croSupports(d, "_NET_WM_STATE_MAXIMIZED_HORZ"))
    return NO;
  croSendToRoot(d, xw, "_NET_WM_STATE", 2 /* toggle */,
                XInternAtom(d, "_NET_WM_STATE_MAXIMIZED_VERT", False),
                XInternAtom(d, "_NET_WM_STATE_MAXIMIZED_HORZ", False), 1, 0);
  return YES;
}

/* The backend's CSD margin (adwaita's series): _GTK_FRAME_EXTENTS on
 * the X window, present (zero) while maximised or tiled. */
BOOL
croWMShadow(NSWindow *w, unsigned long extents[4])
{
  Display *d = croDisplay();
  Window xw = (d != NULL && w != nil) ? croXWindow(w) : None;
  Atom type;
  int format;
  unsigned long count = 0, remaining;
  unsigned char *data = NULL;
  BOOL there = NO;

  if (xw == None)
    return NO;
  if (XGetWindowProperty(d, xw, XInternAtom(d, "_GTK_FRAME_EXTENTS", False), 0, 4, False,
                         XA_CARDINAL, &type, &format, &count, &remaining, &data) == Success
      && data != NULL)
    {
      there = (type == XA_CARDINAL);
      for (int i = 0; there && i < 4 && (unsigned long)i < count; i++)
        extents[i] = ((unsigned long *)data)[i];
      XFree(data);
    }
  return there;
}
#endif /* not Windows */

static BOOL
croDebugMenu(void)
{
  static int on = -1;
  if (on < 0)
    on = getenv("CROMATICA_DEBUG_MENU") != NULL;
  return on == 1;
}

/* ---- geometry ---------------------------------------------------------- */

static const CGFloat CroHeaderH = 60, CroUtilityHeaderH = 44;
static const CGFloat CroTriadH = 30, CroTriadInset = 14, CroTriadTop = 15;
static const CGFloat CroRegionW[3] = { 42, 42, 50 };
/* Resize grips inside each edge: 8 pt at the sides and bottom, 5 at the
 * top (the header drags there), and corners that reach 20 pt along both
 * edges. Over a scroller the band stays 3 pt so the trailing scroller
 * (CMP-25) keeps its clicks. Was 6 / 3, which Daniel found too narrow
 * on his laptop (2026-12-22). */
static const CGFloat CroEdgeBand = 8, CroEdgeTop = 5, CroEdgeCorner = 20, CroEdgeOverScroller = 3;
/* with the backend's shadow margin: the band outside the frame (GNOME's) */
static const CGFloat CroEdgeOutside = 12;

static BOOL
croIsUtility(NSUInteger style)
{
  /* WIN-06: panels and alerts get the 44 pt header: utility windows and
   * any window that can't be miniaturised (alerts; the open and save
   * panels, which are titled and resizable only). */
  /* The Cromatica file panels mark themselves with the unified-title bit
   * (unused by libs-back): their header is the full 60 pt one. */
  if (style & NSUnifiedTitleAndToolbarWindowMask)
    return NO;
  return (style & NSUtilityWindowMask) || !(style & NSMiniaturizableWindowMask);
}

static BOOL
croHasHeader(NSUInteger style)
{
  return (style & (NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask)) != 0;
}

/* GEO-03 seam centred at m in a group of height H, in y-down group
 * coordinates: P0 (m+a, 0), P1 (m+a, .33H), P2 (m-a, .67H), P3 (m-a, H). */
static CGFloat
croSeamA(CGFloat H)
{
  return MIN(0.40 * H, 18);
}

static CGFloat
croCubic(CGFloat p0, CGFloat p1, CGFloat p2, CGFloat p3, CGFloat t)
{
  CGFloat u = 1 - t;
  return u * u * u * p0 + 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t * p3;
}

/* The seam's x at height y (bisection on the monotonic y(t), 1e-3 pt). */
static CGFloat
croSeamX(CGFloat m, CGFloat H, CGFloat y)
{
  CGFloat a = croSeamA(H), lo = 0, hi = 1, t = 0.5;
  int i;

  if (y <= 0) return m + a;
  if (y >= H) return m - a;
  for (i = 0; i < 40 && hi - lo > 1e-6; i++)
    {
      t = (lo + hi) / 2;
      if (croCubic(0, 0.33 * H, 0.67 * H, H, t) < y)
        lo = t;
      else
        hi = t;
    }
  return croCubic(m + a, m + a, m - a, m - a, t);
}

/* For the other junction groups (CromaticaPath.m). */
CGFloat
CromaticaSeamX(CGFloat m, CGFloat H, CGFloat y)
{
  return croSeamX(m, H, y);
}

/* MNU-01, below: runs the two-column application menu attached to the
 * identity plane at view point `anchor` (its bottom-left). */
static void CromaticaRunAppMenu(NSView *owner, NSPoint anchor, BOOL keyboard);

/* ---- the decoration view ------------------------------------------------ */

enum { CroPartNone = 0, CroPartPlane, CroPartMin, CroPartMax, CroPartClose };

@interface CromaticaWindowDecorationView : GSStandardWindowDecorationView
{
  int _hover, _pressed;
  BOOL _menuOpen;
  NSTrackingRectTag _headerTag;
  NSRect _trackedHeader;
  NSTimer *_hoverTimer;
  CGFloat _band[4];        /* resize band outside each edge: l, r, t, b */
  BOOL _csd;               /* the backend's shadow margin is there */
  NSString *_pwTitle, *_pwSub;   /* planeWidth cache: its inputs ... */
  CGFloat _pwFrameW, _pwTools, _pwCompact, _pwKeep, _pwVal;   /* ... and result */
  BOOL _idFocus;           /* WIN-02: the identity plane has keyboard focus */
  NSView *_headerBar;      /* a Trellis header bar in the tool zone (not retained: Trellis owns it) */
  NSView *_titleItem;      /* its slot="title" item, hidden: the plane shows it */
}
- (void) openAppMenuWithKeyboard: (BOOL)keyboard;
- (BOOL) identityFocusable;
- (BOOL) identityFocused;
- (void) setIdentityFocused: (BOOL)f;
- (BOOL) isFilePanel;
- (NSString *) appName;
- (BOOL) dragFromHeaderControl: (NSEvent *)event;
- (BOOL) hostsToolbar;
- (void) hoverFromEvent;
- (void) addPartToolTips;
- (BOOL) takeHeaderBar: (NSView *)bar;
- (void) placeHeaderBar;
@end

/* ---- accessibility (informal NSAccessibility protocol) ---------------
 * The header's controls and the app menu are drawn, not views, so each
 * is answered for by a small element object. libs-gui has no screen
 * reader bridge yet; these are what one would read, and what the demo
 * self-tests check. They cost nothing until asked: the header tooltips
 * that once named the controls were turned off for repaint speed. */
@interface CroA11yElement : NSObject
{
@public
  id _parent;              /* retained: the view that answers for it */
  NSString *_role, *_label, *_help;
  NSRect _frame;           /* in the parent's coordinates */
  BOOL _enabled, _focused, _selected;
  int _part;               /* decoration: CroPart*; menu: rail index */
  int _kind;               /* 0 header part, 1 menu, 2 command, 3 list item */
}
@end

@implementation CroA11yElement
- (void) dealloc
{
  RELEASE(_parent); RELEASE(_role); RELEASE(_label); RELEASE(_help);
  [super dealloc];
}
- (BOOL) isAccessibilityElement { return YES; }
- (NSString *) accessibilityRole { return _role; }
- (NSString *) accessibilityLabel { return _label; }
- (NSString *) accessibilityHelp { return _help; }
- (id) accessibilityParent { return _parent; }
- (BOOL) isAccessibilityEnabled { return _enabled; }
- (BOOL) isAccessibilityFocused { return _focused; }
- (BOOL) isAccessibilitySelected { return _selected; }
- (NSRect) accessibilityFrame
{
  NSView *v = _parent;
  NSRect r = [v convertRect: _frame toView: nil];
  return [v window] ? [[v window] convertRectToScreen: r] : r;
}
- (BOOL) accessibilityPerformPress
{
  if (!_enabled || ![_parent respondsToSelector: @selector(croA11yPress:)])
    return NO;
  return ((BOOL (*)(id, SEL, id))objc_msgSend)(_parent, @selector(croA11yPress:), self);
}
- (NSString *) description
{
  return [NSString stringWithFormat: @"<%@ \"%@\"%s%s%s>", _role, _label,
                   _enabled ? "" : " disabled", _focused ? " focused" : "", _selected ? " selected" : ""];
}
@end

static CroA11yElement *
croA11y(id parent, NSString *role, NSString *label, NSRect frame, BOOL enabled)
{
  CroA11yElement *e = AUTORELEASE([CroA11yElement new]);

  e->_parent = RETAIN(parent);
  e->_role = RETAIN(role);
  e->_label = RETAIN(label);
  e->_frame = frame;
  e->_enabled = enabled;
  return e;
}

/* A Trellis header bar's title item (slot="title": AIManager Next's agent
 * menu) is drawn by the plane: its text is the plane's title, and a click
 * on the plane opens its menu. The item is a wrapper around a button or a
 * pop-up button. */
static NSButton *
croTitleItemButton(NSView *item)
{
  if ([item isKindOfClass: [NSButton class]])
    return (NSButton *)item;
  for (NSView *v in [item subviews])
    {
      NSButton *b = croTitleItemButton(v);
      if (b != nil)
        return b;
    }
  return nil;
}

static NSString *
croTitleItemText(NSView *item)
{
  NSButton *b = croTitleItemButton(item);

  /* a pull-down's face is its first item; a pop-up's, its choice */
  if ([b isKindOfClass: [NSPopUpButton class]] && ![(NSPopUpButton *)b pullsDown])
    return [(NSPopUpButton *)b titleOfSelectedItem] ?: [b title];
  return [b title];
}

/* The bar's items and slots, asked by selector: TRHeaderBarView is
 * Trellis's class, and an older Trellis has no -itemSlots. */
static NSView *
croHeaderTitleItem(NSView *bar)
{
  NSArray *items, *slots;
  NSUInteger i;

  if (![bar respondsToSelector: @selector(items)] || ![bar respondsToSelector: @selector(itemSlots)])
    return nil;
  items = [bar performSelector: @selector(items)];
  slots = [bar performSelector: @selector(itemSlots)];
  for (i = 0; i < [items count] && i < [slots count]; i++)
    if ([[slots objectAtIndex: i] isEqualToString: @"title"])
      return [items objectAtIndex: i];
  return nil;
}

@implementation CromaticaWindowDecorationView

+ (void) offsets: (float *)l : (float *)r : (float *)t : (float *)b
    forStyleMask: (NSUInteger)style
{
  *l = *r = *t = *b = 0.0;
  if (style & (NSTitledWindowMask | NSClosableWindowMask
               | NSMiniaturizableWindowMask | NSResizableWindowMask))
    *l = *r = *t = *b = 1.0;    /* WIN-01a outline */
  if (croHasHeader(style))
    *t = [[NSScreen mainScreen] userSpaceScaleFactor]
      * (croIsUtility(style) ? CroUtilityHeaderH : CroHeaderH);
}

+ (CGFloat) minFrameWidthWithTitle: (NSString *)aTitle styleMask: (NSUInteger)aStyle
{
  /* plane (130 minimum) + gap + triad + insets */
  return croIsUtility(aStyle) ? 160 : 130 + 46 + 134 + 2 * CroTriadInset;
}

- (CGFloat) headerHeight
{
  return [self isUtility] ? CroUtilityHeaderH : CroHeaderH;
}

/* OPEN-06 (Daniel, #12900/#13767): the Cromatica Open and Save panels
 * get a full 60 pt header whose identity plane names the action ("Open",
 * "Save") with "in <app>" under it, in the calling app's family, and
 * host their tools (history, path) in the header's tool zone. They keep
 * the stock panel's style mask, so there is no triad (Escape cancels). */
- (BOOL) isFilePanel
{
  return [window respondsToSelector: @selector(cromaticaFilePanelVerb)];
}

- (BOOL) isUtility
{
  return croIsUtility([window styleMask]);
}

- (BOOL) isActive
{
  return inputState == GSTitleBarKey;
}

- (NSRect) headerRect
{
  NSRect b = [self bounds];
  CGFloat H = [self headerHeight];
  return NSMakeRect(0, NSMaxY(b) - H, NSWidth(b), H);
}

/* Header coordinates: origin at the header's top-left, y down. */
- (NSPoint) h2v: (CGFloat)x : (CGFloat)y
{
  return NSMakePoint(x, NSMaxY([self bounds]) - y);
}

- (NSPoint) v2h: (NSPoint)p
{
  return NSMakePoint(p.x, NSMaxY([self bounds]) - p.y);
}

- (int) regionCount
{
  if ([self isUtility] || [self isFilePanel])
    return ([window styleMask] & NSClosableWindowMask) ? 1 : 0;
  return 3;
}

/* The triad's rect in header coordinates (x, y-down top, w, h). */
- (NSRect) triadHeaderRect
{
  int n = [self regionCount];
  CGFloat w = n == 1 ? CroRegionW[2] : (n == 3 ? CroRegionW[0] + CroRegionW[1] + CroRegionW[2] : 0);
  CGFloat top = [self isUtility] ? floor(([self headerHeight] - CroTriadH) / 2) : CroTriadTop;

  return NSMakeRect(NSWidth([self bounds]) - CroTriadInset - w, top, w, CroTriadH);
}

/* Region rects in view coordinates (unflipped), for the silhouette. */
- (NSRect) triadViewRect
{
  NSRect t = [self triadHeaderRect];
  NSPoint p = [self h2v: NSMinX(t) : NSMaxY(t)];
  return NSMakeRect(p.x, p.y, NSWidth(t), NSHeight(t));
}

- (NSString *) appTitle
{
  if ([self isFilePanel])
    return [window performSelector: @selector(cromaticaFilePanelVerb)];
  if (_titleItem != nil)
    {
      NSString *t = croTitleItemText(_titleItem);
      if ([t length])
        return t;
    }
  return [self appName];
}

- (NSString *) appName
{
  NSDictionary *info = [[NSBundle mainBundle] infoDictionary];
  NSString *name = [info objectForKey: @"ApplicationName"];

  if ([name length] == 0)
    name = [info objectForKey: @"CFBundleDisplayName"];
  if ([name length] == 0)
    name = [info objectForKey: @"CFBundleName"];
  if ([name length] == 0)
    name = [[NSApp mainMenu] title];
  if ([name length] == 0)
    name = [[NSProcessInfo processInfo] processName];
  return name;
}

- (NSString *) subtitle
{
  NSString *t = [window title];

  if ([self isFilePanel])
    return [NSString stringWithFormat: @"in %@", [self appName]];

  if ([t length] == 0 || [t isEqualToString: [self appTitle]])
    t = nil;
  if (documentEdited)
    t = t ? [@"Edited, " stringByAppendingString: t] : @"Edited";   /* WIN-06 */
  return t;
}

- (NSFont *) titleFont
{
  return [NSFont fontWithName: @"CromaticaSans-Medium" size: 26]
    ?: [NSFont boldSystemFontOfSize: 26];
}

- (NSFont *) subtitleFont
{
  return [NSFont fontWithName: @"CromaticaSans-Regular" size: 15]
    ?: [NSFont systemFontOfSize: 15];
}

/* WIN-02 width rule: idW = max(130, ceil(title) + 6 + 14 + 20 + 30),
 * widened (Daniel, 2026-12-23, mail-client #12556: WIN-02 option (a))
 * until the subtitle's line fits left of the curve, but never past
 * CroPlaneMaxW nor 40% of the window, so the tool zone keeps its room.
 * The subtitle still ends in an ellipsis beyond that (TYP-02b). Cached
 * on its inputs: the header draws and hit-tests call it often. */
static const CGFloat CroPlaneMaxW = 320;
static const CGFloat CroPlaneMinWHeader = 160;   /* 90 pt of title + 70 */
static const CGFloat CroHeaderBarGap = 30;       /* plane edge to a header bar */

/* What the header toolbar needs with every item at its minimum width, as
 * GSToolbarView counts it (an item with a view: minSize + 2 x 10 inset;
 * otherwise its back view's width). 0 without a hosted toolbar. */
- (CGFloat) toolbarMinWidth
{
  NSToolbar *tb = [window toolbar];
  NSEnumerator *e;
  NSToolbarItem *it;
  CGFloat sum = 0;

  /* A Trellis header bar at its natural width: the subtitle gives way
     before the bar folds its search into a button */
  if (_headerBar != nil && [_headerBar respondsToSelector: @selector(naturalSize)])
    {
      NSSize (*ns)(id, SEL) = (NSSize (*)(id, SEL))[_headerBar methodForSelector: @selector(naturalSize)];
      return ns(_headerBar, @selector(naturalSize)).width;
    }
  if (tb == nil || ![tb isVisible] || !hasToolbar || ![self hostsToolbar])
    return 0;
  e = [[tb items] objectEnumerator];
  while ((it = [e nextObject]) != nil)
    {
      if ([it view] != nil)
        sum += [it minSize].width + 20;
      else if ([[it itemIdentifier] isEqualToString: NSToolbarFlexibleSpaceItemIdentifier])
        continue;           /* its back view is as wide as it's stretched */
      else if ([it respondsToSelector: @selector(_backView)])
        sum += NSWidth([[it performSelector: @selector(_backView)] frame]);
    }
  return sum;
}

/* A Trellis header bar's width by one of its measures, -1 when this
 * Trellis doesn't have it. */
static CGFloat
croHeaderMeasure(NSView *bar, SEL sel)
{
  NSSize (*ms)(id, SEL);

  if (![bar respondsToSelector: sel])
    return -1;
  ms = (NSSize (*)(id, SEL))[bar methodForSelector: sel];
  return ms(bar, sel).width;
}

- (CGFloat) planeWidth
{
  NSString *title = [self appTitle], *sub = [self subtitle];
  CGFloat frameW = NSWidth([self bounds]);   /* points: the frame is in device pixels when scaled */
  NSDictionary *a;
  CGFloat w, need, cap, tH, sH, y, lo = 0, hi = 1, t = 0.5;
  int i;

  CGFloat tools = [self toolbarMinWidth];
  /* A Trellis header bar's compact width and its minimum keeping the
     primaries (its plain minimum where Trellis has no such measure);
     -1 without a bar or the measure */
  CGFloat compact = -1, keep = -1;

  if (_headerBar != nil)
    {
      keep = croHeaderMeasure(_headerBar, @selector(minimumSizeKeepingPrimaries));
      if (keep < 0)
        keep = croHeaderMeasure(_headerBar, @selector(minimumSize));
      compact = croHeaderMeasure(_headerBar, @selector(compactSize));
      if (compact < 0)
        compact = keep;
    }

  if (_pwTitle != nil && [_pwTitle isEqualToString: title ?: @""]
      && ((sub == nil && _pwSub == nil) || [_pwSub isEqualToString: sub])
      && _pwFrameW == frameW && _pwTools == tools
      && _pwCompact == compact && _pwKeep == keep)
    return _pwVal;

  a = [NSDictionary dictionaryWithObject: [self titleFont] forKey: NSFontAttributeName];
  w = MAX(130, ceil([title sizeWithAttributes: a].width) + 6 + 14 + 20 + 30);
  if (sub != nil)
    {
      /* the subtitle's baseline band sits at y = blockTop + tH + sH (as
         drawn); the curve there is (w + e) for an offset e that doesn't
         depend on w, and the text needs 20 + its advance + 10 */
      tH = [[self titleFont] ascender] - [[self titleFont] descender];
      sH = [[self subtitleFont] ascender] - [[self subtitleFont] descender];
      y = floor((CroHeaderH - tH - sH) / 2) + tH + sH;
      for (i = 0; i < 40; i++)
        {
          t = (lo + hi) / 2;
          if (croCubic(0, 22, 38, CroHeaderH, t) < y)
            lo = t;
          else
            hi = t;
        }
      a = [NSDictionary dictionaryWithObject: [self subtitleFont] forKey: NSFontAttributeName];
      need = 20 + ceil([sub sizeWithAttributes: a].width) + 10 - croCubic(34, 34, -34, -34, t);
      cap = MIN(CroPlaneMaxW, floor(frameW * 0.4));
      /* the subtitle gives way first: the plane only takes what the
         tool zone (W - 172 - 46 - idW) has spare once every toolbar
         item fits at its minimum width (Send hid in the overflow) */
      if (tools > 0)
        cap = MIN(cap, frameW - 172 - 46 - tools);
      if (need > w)
        w = MAX(w, MIN(need, cap));
    }
  /* Beside a Trellis header bar. The whole plane when the bar keeps its
     compact width beside it (search as its button, primaries icon-only,
     nothing overflowed). Otherwise the bar's other start- and end-group
     items go under "..." before the title gives way (aimanager-next,
     2027-01-01: at 700 pt compact 524, and "AIManager" was cut to
     "AIMan..." beside 86 pt of empty bar), but never its primaries: the
     plane is capped so the bar keeps -minimumSizeKeepingPrimaries
     (aimanager-hub-2's review of 0.1.7), and the title then gives way,
     down to about 90 pt of text (agent names run to 40 characters,
     windows down to 420 pt). A wider window never shows less of the
     title: the two caps meet where the whole plane just fits beside
     compact. Both measures are the bar's own, not its current width's. */
  if (compact >= 0)
    {
      CGFloat base = frameW - 172 - CroHeaderBarGap;
      CGFloat room = (base - compact >= w || keep < 0) ? base - compact : base - keep;

      w = MIN(w, MAX(CroPlaneMinWHeader, floor(room)));
    }
  ASSIGN(_pwTitle, title ?: @"");
  ASSIGN(_pwSub, sub);
  _pwFrameW = frameW;
  _pwTools = tools;
  _pwCompact = compact;
  _pwKeep = keep;
  _pwVal = w;
  return w;
}

/* WIN-02 shape: M 0 0 H (idW+34) C (idW+34) 22, (idW-34) 38, (idW-34) 60
 * H 0 Z, in header coordinates, mapped to the view. */
- (NSBezierPath *) planePath
{
  CGFloat w = [self planeWidth];
  NSBezierPath *p = [NSBezierPath bezierPath];

  [p moveToPoint: [self h2v: 0 : 0]];
  [p lineToPoint: [self h2v: w + 34 : 0]];
  [p curveToPoint: [self h2v: w - 34 : CroHeaderH]
    controlPoint1: [self h2v: w + 34 : 22]
    controlPoint2: [self h2v: w - 34 : 38]];
  [p lineToPoint: [self h2v: 0 : CroHeaderH]];
  [p closePath];
  return p;
}

/* x of the plane's trailing curve at header height y (y down). */
- (CGFloat) planeEdgeXAt: (CGFloat)y
{
  CGFloat w = [self planeWidth], lo = 0, hi = 1, t = 0.5;
  int i;

  for (i = 0; i < 40; i++)
    {
      t = (lo + hi) / 2;
      if (croCubic(0, 22, 38, CroHeaderH, t) < y)
        lo = t;
      else
        hi = t;
    }
  return croCubic(w + 34, w + 34, w - 34, w - 34, t);
}

- (NSBezierPath *) planeEdge
{
  CGFloat w = [self planeWidth];
  NSBezierPath *p = [NSBezierPath bezierPath];

  [p moveToPoint: [self h2v: w + 34 : 0]];
  [p curveToPoint: [self h2v: w - 34 : CroHeaderH]
    controlPoint1: [self h2v: w + 34 : 22]
    controlPoint2: [self h2v: w - 34 : 38]];
  return p;
}

/* Region i of the triad as a clip path: bounded by seam i-1 on the left
 * and seam i on the right, extended past the group so the silhouette's
 * shadow stays inside one region. */
- (NSBezierPath *) regionPath: (int)i
{
  NSRect t = [self triadHeaderRect];
  int n = [self regionCount];
  CGFloat H = NSHeight(t), a = croSeamA(H), x0 = NSMinX(t), y0 = NSMinY(t);
  CGFloat left = 0, m;
  int k;
  NSBezierPath *p = [NSBezierPath bezierPath];

  for (k = 0; k < i; k++)
    left += CroRegionW[n == 1 ? 2 : k];
  m = left + CroRegionW[n == 1 ? 2 : i];
#define HP(X, Y) [self h2v: x0 + (X) : y0 + (Y)]
  /* left boundary, top to bottom */
  if (i == 0)
    {
      [p moveToPoint: HP(-8, -6)];
    }
  else
    {
      [p moveToPoint: HP(left + a, -6)];
      [p lineToPoint: HP(left + a, 0)];
    }
  /* top edge to the right boundary */
  if (i == n - 1)
    {
      [p lineToPoint: HP(NSWidth(t) + 8, -6)];
      [p lineToPoint: HP(NSWidth(t) + 8, H + 6)];
    }
  else
    {
      [p lineToPoint: HP(m + a, -6)];
      [p lineToPoint: HP(m + a, 0)];
      [p curveToPoint: HP(m - a, H) controlPoint1: HP(m + a, 0.33 * H) controlPoint2: HP(m - a, 0.67 * H)];
      /* neighbours meet on a whole pixel in the shadow below */
      [p lineToPoint: HP(round(x0 + m - a) - x0, H)];
      [p lineToPoint: HP(round(x0 + m - a) - x0, H + 6)];
    }
  /* bottom edge back to the left boundary, then up it */
  if (i == 0)
    {
      [p lineToPoint: HP(-8, H + 6)];
    }
  else
    {
      [p lineToPoint: HP(round(x0 + left - a) - x0, H + 6)];
      [p lineToPoint: HP(round(x0 + left - a) - x0, H)];
      [p lineToPoint: HP(left - a, H)];
      [p curveToPoint: HP(left + a, 0) controlPoint1: HP(left - a, 0.67 * H) controlPoint2: HP(left + a, 0.33 * H)];
    }
  [p closePath];
#undef HP
  return p;
}

- (NSBezierPath *) seamPath: (int)i   /* seam after region i */
{
  NSRect t = [self triadHeaderRect];
  CGFloat H = NSHeight(t), a = croSeamA(H), x0 = NSMinX(t), y0 = NSMinY(t), m = 0;
  int k;
  NSBezierPath *p = [NSBezierPath bezierPath];

  for (k = 0; k <= i; k++)
    m += CroRegionW[k];
  [p moveToPoint: [self h2v: x0 + m + a : y0]];
  [p curveToPoint: [self h2v: x0 + m - a : y0 + H]
    controlPoint1: [self h2v: x0 + m + a : y0 + 0.33 * H]
    controlPoint2: [self h2v: x0 + m - a : y0 + 0.67 * H]];
  return p;
}

/* The part under a view point: the triad's regions by the drawn seams
 * (GEO-03, HIT-01), the identity plane by its path. */
- (int) partAtPoint: (NSPoint)p
{
  NSRect tv = [self triadViewRect];
  int n = [self regionCount];

  if (n > 0 && NSPointInRect(p, NSInsetRect(tv, -1, -1))
      && [[CromaticaPainter silhouetteInRect: tv flipped: NO] containsPoint: p])
    {
      NSRect th = [self triadHeaderRect];
      NSPoint h = [self v2h: p];
      CGFloat x = h.x - NSMinX(th), y = h.y - NSMinY(th);

      if (n == 1)
        return CroPartClose;
      if (x > croSeamX(CroRegionW[0] + CroRegionW[1], CroTriadH, y))
        return CroPartClose;
      if (x > croSeamX(CroRegionW[0], CroTriadH, y))
        return CroPartMax;
      return CroPartMin;
    }
  if (![self isUtility] && ![self isFilePanel] && [[self planePath] containsPoint: p])
    return CroPartPlane;
  return CroPartNone;
}

- (BOOL) partEnabled: (int)part
{
  NSUInteger s = [window styleMask];

  switch (part)
    {
      case CroPartMin:   return (s & NSMiniaturizableWindowMask) != 0;
      case CroPartMax:   return (s & NSResizableWindowMask) != 0;
      case CroPartClose: return (s & NSClosableWindowMask) != 0;
      case CroPartPlane: return YES;
    }
  return NO;
}

/* ---- life cycle ---- */

- (id) initWithFrame: (NSRect)frame window: (NSWindow *)w
{
  self = [super initWithFrame: frame window: w];
  if (self == nil)
    return nil;
  /* The triad replaces GNUstep's own buttons. */
  [closeButton removeFromSuperview];
  closeButton = nil;
  [miniaturizeButton removeFromSuperview];
  miniaturizeButton = nil;
  _headerTag = 0;
  return self;
}

- (void) dealloc
{
  [_hoverTimer invalidate];
  DESTROY(_pwTitle);
  DESTROY(_pwSub);
  [super dealloc];
}

- (void) viewWillMoveToWindow: (NSWindow *)w
{
  if (w == nil)
    {
      [_hoverTimer invalidate];
      _hoverTimer = nil;
    }
  [super viewWillMoveToWindow: w];
}

/* The backend's shadow margin. Its input shape passes presses to the
 * window only in the frame and a 12 pt band outside it, which is where
 * the edges resize from then. */
- (void) updateShadow
{
  unsigned long extents[4] = { 0, 0, 0, 0 };
  CGFloat scale = [window userSpaceScaleFactor];
  int i;

  _csd = croWMShadow(window, extents);
  for (i = 0; i < 4; i++)
    _band[i] = _csd ? MIN(CroEdgeOutside, extents[i] / (scale > 0 ? scale : 1.0)) : 0;
}

- (BOOL) resizesOutside
{
  return _band[0] > 0 || _band[1] > 0 || _band[2] > 0 || _band[3] > 0;
}

- (void) setWindowNumber: (int)number
{
  [super setWindowNumber: number];
  if (number > 0)
    {
      [self updateShadow];
      [window invalidateCursorRectsForView: self];
    }
}

- (void) updateRects
{
  NSRect b = [self bounds];

  [self updateShadow];

  if (hasTitleBar)
    titleBarRect = [self headerRect];
  if (hasResizeBar)
    resizeBarRect = NSZeroRect;   /* edges resize (WIN-01: no resize bar) */
  closeButtonRect = miniaturizeButtonRect = NSZeroRect;
  /* One tracking rect over the header drives hover (polled only while
   * the pointer is inside it). */
  if (hasTitleBar && window != nil && !NSEqualRects(_trackedHeader, titleBarRect))
    {
      if (_headerTag != 0)
        [self removeTrackingRect: _headerTag];
      _headerTag = [self addTrackingRect: titleBarRect owner: self userData: NULL assumeInside: NO];
      _trackedHeader = titleBarRect;
      /* Header tooltips naming the controls (-addPartToolTips) are off:
         GNUstep's tooltip tracking rects over the header delay the hover
         repaint (perf gate: chrome p50 1.90 -> 5.18 ms). */
    }
  (void)b;
}

/* One tooltip rect per header control (GNUstep keeps a rect's string
 * once shown): the plane up to the middle of its curve, and each triad
 * region up to the middle of its seams. */
- (void) addPartToolTips
{
  NSRect tv = [self triadViewRect];
  int n = [self regionCount], i;
  static const int parts3[3] = { CroPartMin, CroPartMax, CroPartClose };
  CGFloat x = NSMinX(tv);

  if (![self isUtility] && ![self isFilePanel])
    {
      NSRect pb = NSIntersectionRect([[self planePath] bounds], titleBarRect);
      pb.size.width = MAX(0, [self planeWidth] - NSMinX(pb) + NSMinX(titleBarRect));
      [self addToolTipRect: pb owner: self userData: (void *)(intptr_t)CroPartPlane];
    }
  if (n == 1)
    [self addToolTipRect: tv owner: self userData: (void *)(intptr_t)CroPartClose];
  else if (n == 3)
    for (i = 0; i < 3; i++)
      {
        NSRect r = NSMakeRect(x, NSMinY(tv), CroRegionW[i], NSHeight(tv));
        [self addToolTipRect: r owner: self userData: (void *)(intptr_t)parts3[i]];
        x += CroRegionW[i];
      }
}

/* Labels for the header's controls: what a screen reader would announce,
 * shown as tooltips. */
- (NSString *) view: (NSView *)v
   stringForToolTip: (NSToolTipTag)tag
              point: (NSPoint)p
           userData: (void *)data
{
  switch ((int)(intptr_t)data)
    {
      case CroPartPlane:
        /* TYP-02b cuts the subtitle to one line; the window title keeps
           it whole (the WM and screen readers read that), and the plane's
           label says it in full too */
        if ([self subtitle] != nil)
          return [NSString stringWithFormat: @"%@: %@\n%@ menu (F10)",
                           [self appTitle], [self subtitle], [self appTitle]];
        return [NSString stringWithFormat: @"%@ menu (F10)", [self appTitle]];
      case CroPartMin:
        return @"Minimise";
      case CroPartMax:
        return @"Maximise";
      case CroPartClose:
        return @"Close";
      default:
        return nil;
    }
}

/* The subtitle can widen the plane (WIN-02, planeWidth): when the title
 * or the edited state changes its width, the tool zone moves with it. */
- (void) croSubtitleChangedFrom: (CGFloat)oldW
{
  GSToolbarView *tv = [[window toolbar] _toolbarView];

  if ([self planeWidth] != oldW && hasToolbar && [self hostsToolbar] && [tv superview] == self)
    [self placeToolbarView: tv];
  if ([self planeWidth] != oldW && _headerBar != nil)
    [self placeHeaderBar];
  [self setNeedsDisplayInRect: titleBarRect];
}

- (void) setTitle: (NSString *)title
{
  CGFloat oldW = _pwVal;   /* the last width drawn: the window may already hold the new title */

  [super setTitle: title];
  [self croSubtitleChangedFrom: oldW];
}

- (void) setDocumentEdited: (BOOL)flag
{
  CGFloat oldW = _pwVal;

  documentEdited = flag;
  [self croSubtitleChangedFrom: oldW];
}

- (void) setInputState: (int)state
{
  [super setInputState: state];
  [self setNeedsDisplay: YES];   /* the outline changes too (WIN-01a) */
}

/* ---- hover ---- */

- (void) pollHover: (NSTimer *)timer
{
  NSPoint p;

  /* the pointer is over the header when the close button closes the
     window: stop polling then, or the timer drew into the destroyed X
     window (RenderBadPicture, then a crash on quit; Daniel, 2026-12-22) */
  if (window == nil || ![window isVisible] || [window windowNumber] <= 0)
    {
      [_hoverTimer invalidate];
      _hoverTimer = nil;
      return;
    }
  p = [self convertPoint: [window mouseLocationOutsideOfEventStream] fromView: nil];
  int part = [self partAtPoint: p];

  /* INA-01 shows no hover in an inactive window, except on the window
     controls: closing or minimising a background window is what the
     pointer is there for (Daniel, 2026-12-22) */
  if (![self isActive] && part != CroPartMin && part != CroPartMax && part != CroPartClose)
    part = CroPartNone;

  if (!NSPointInRect(p, titleBarRect))
    part = CroPartNone;
  if (part != CroPartNone && ![self partEnabled: part])
    part = CroPartNone;
  if (part != _hover)
    {
      _hover = part;
      [self setNeedsDisplayInRect: titleBarRect];
    }
}

- (void) hoverFromEvent
{
  if (_hoverTimer != nil)     /* only while the pointer is over the header */
    [self pollHover: nil];
}

- (void) mouseEntered: (NSEvent *)event
{
  if (_hoverTimer == nil)
    {
      _hoverTimer = [NSTimer scheduledTimerWithTimeInterval: 1.0 / 30
                                                     target: self
                                                   selector: @selector(pollHover:)
                                                   userInfo: nil
                                                    repeats: YES];
    }
  [self pollHover: nil];
}

- (void) mouseExited: (NSEvent *)event
{
  [_hoverTimer invalidate];
  _hoverTimer = nil;
  if (_hover != CroPartNone)
    {
      _hover = CroPartNone;
      [self setNeedsDisplayInRect: titleBarRect];
    }
}

/* ---- drawing ---- */

- (CromaticaSurfaceState) stateForPart: (int)part
{
  if (![self partEnabled: part])
    return CromaticaDisabled;
  if (![self isActive])
    {
      BOOL control = part == CroPartMin || part == CroPartMax || part == CroPartClose;
      if (control && _pressed == part)
        return CromaticaPressed;
      return (control && _hover == part) ? CromaticaHover : CromaticaInactive;
    }
  if (_pressed == part)
    return CromaticaPressed;
  if (_hover == part)
    return CromaticaHover;
  return CromaticaNormal;
}

/* Tail truncation by hand: GNUstep's string drawing ignores the
 * paragraph style's truncation mode. */
static NSString *
croTruncated(NSString *s, NSDictionary *attrs, CGFloat width)
{
  NSUInteger n;

  if (width <= 0)
    return @"";
  if ([s sizeWithAttributes: attrs].width <= width)
    return s;
  for (n = [s length]; n > 0; n--)
    {
      NSString *t = [[[s substringToIndex: n]
                       stringByTrimmingCharactersInSet: [NSCharacterSet whitespaceCharacterSet]]
                      stringByAppendingString: @"\u2026"];
      if ([t sizeWithAttributes: attrs].width <= width)
        return t;
    }
  return @"\u2026";
}

static NSColor *
croAdjust(NSColor *c, CGFloat brightness, CGFloat saturation)
{
  CGFloat h, s, b, a;

  c = [c colorUsingColorSpaceName: NSCalibratedRGBColorSpace];
  [c getHue: &h saturation: &s brightness: &b alpha: &a];
  return [NSColor colorWithCalibratedHue: h saturation: MIN(1, s * saturation)
                              brightness: MIN(1, b * brightness) alpha: a];
}

- (void) drawHeader
{
  NSRect hr = [self headerRect];
  NSGradient *g = AUTORELEASE([[NSGradient alloc] initWithStartingColor: WCOL(@"croHeaderTop")
                                                            endingColor: WCOL(@"croHeaderBottom")]);

  [g drawInRect: hr angle: -90];
  /* bottom rule: inset 0 -1 0 rgba(ink, .12) */
  [WINK(CromaticaIsHighContrast() ? 1.0 : 0.12) set];
  NSRectFillUsingOperation(NSMakeRect(NSMinX(hr), NSMinY(hr), NSWidth(hr), 1), NSCompositeSourceOver);
}

- (void) drawPlane
{
  NSBezierPath *path = [self planePath];
  BOOL active = [self isActive];
  BOOL hc = CromaticaIsHighContrast();
  CGFloat w = [self planeWidth];
  NSColor *text;
  NSString *title = [self appTitle], *sub = [self subtitle];
  NSFont *tf = [self titleFont], *sf = [self subtitleFont];
  CGFloat tH = [tf ascender] - [tf descender], sH = sub ? [sf ascender] - [sf descender] : 0;
  CGFloat blockTop = floor((CroHeaderH - tH - sH) / 2);
  NSDictionary *ta;
  NSSize ts;
  CGFloat cx, cy;

  [NSGraphicsContext saveGraphicsState];
  [path addClip];
  if (!active)
    {
      /* INA-01: the family's flat inactive plane (SUR-02), whose label
       * colour is checked for each appearance (VER-30, TOK-13); no edge
       * light. */
      /* The ramp is drawn here, inside this clip, as the active plane's
       * is: the painter's own path (paintPlaneFamily:) saves and clips
       * again, and on cairo that left the clip so that the title, chevron
       * and subtitle drawn after it never showed (Daniel #12583). */
      NSGradient *g = [[(id)[GSTheme theme] painter] rampForFamily: CromaticaAppFamily()
                                                             state: CromaticaInactive];
      NSRect pb = [path bounds];

      if (g != nil)
        [g drawFromPoint: NSMakePoint(NSMinX(pb), NSMaxY(pb))
                 toPoint: NSMakePoint(NSMinX(pb), NSMinY(pb))
                 options: NSGradientDrawsBeforeStartingLocation | NSGradientDrawsAfterEndingLocation];
    }
  else if (hc)
    {
      [WCOL(CROID(@"Face")) set];   /* TOK-13: flat face */
      NSRectFill([path bounds]);
    }
  else
    {
      /* APP-01: the plane is in the application's identity family */
      NSColor *lip = WCOL(CROID(@"Lip")), *face = WCOL(CROID(@"Face"));
      NSColor *end = [face blendedColorWithFraction: 0.35 ofColor: WCOL(CROID(@"Shade"))];
      NSGradient *g;

      if (_pressed == CroPartPlane || _menuOpen)
        {
          lip = croAdjust(lip, 0.86, 1); face = croAdjust(face, 0.86, 1); end = croAdjust(end, 0.86, 1);
        }
      else if (_hover == CroPartPlane)
        {
          lip = croAdjust(lip, 1.10, 1.05); face = croAdjust(face, 1.10, 1.05); end = croAdjust(end, 1.10, 1.05);
        }
      g = [[[NSGradient alloc] initWithColorsAndLocations:
                                 lip, (CGFloat)0.0, face, (CGFloat)0.55, end, (CGFloat)1.0, nil] autorelease];
      [g drawFromPoint: [self h2v: 0 : 0]
               toPoint: [self h2v: 0.35 * (w + 34) : CroHeaderH]
               options: NSGradientDrawsBeforeStartingLocation | NSGradientDrawsAfterEndingLocation];
    }
  [NSGraphicsContext restoreGraphicsState];

  if (active && !hc)
    {
      NSBezierPath *edge = [self planeEdge];
      [edge setLineWidth: 1.2];
      [[NSColor colorWithCalibratedRed: 1.0 green: 246 / 255.0 blue: 226 / 255.0 alpha: 0.35] setStroke];
      [edge stroke];
    }
  if (_idFocus && active)
    {
      /* WIN-02 focus: a 4 pt #FFFDF6 stroke of the plane path at 90%,
         the visible half inside the clip */
      [NSGraphicsContext saveGraphicsState];
      [path addClip];
      /* a 1.5 pt shade band inside the ivory half, so the ring reads on
         the curve, where the header behind is ivory too */
      [path setLineWidth: 7];
      [[WCOL(CROID(@"Shade")) colorWithAlphaComponent: 0.9] setStroke];
      [path stroke];
      [path setLineWidth: 4];
      [[NSColor colorWithCalibratedRed: 1.0 green: 253 / 255.0 blue: 246 / 255.0 alpha: 0.9] setStroke];
      [path stroke];
      [NSGraphicsContext restoreGraphicsState];
    }

  text = active ? WCOL(CROON())
    : [[(id)[GSTheme theme] painter] labelColorForFamily: CromaticaAppFamily() state: CromaticaInactive];
  ta = [NSDictionary dictionaryWithObjectsAndKeys: tf, NSFontAttributeName, text,
                     NSForegroundColorAttributeName, nil];
  /* a title wider than the plane leaves room for the chevron (6 + 14)
   * and the curve (30), and ends in an ellipsis */
  title = croTruncated(title, ta, w - 70);
  ts = [title sizeWithAttributes: ta];
  {
    NSPoint o = [self h2v: 20 : blockTop + tH];
    [title drawInRect: NSMakeRect(o.x, o.y, MIN(ts.width, w - 20 - 20), tH) withAttributes: ta];
  }
  /* chevron 14 pt, stroke 2, 6 pt after the title, at the title's x-height
   * centre; turned over while the menu is open */
  cx = 20 + MIN(ts.width, w - 40) + 6;
  cy = blockTop + [tf ascender] - [tf xHeight] / 2;
  /* a file panel's plane names the action; it opens no menu */
  if (![self isFilePanel])
  {
    NSBezierPath *c = [NSBezierPath bezierPath];
    CGFloat d = _menuOpen ? -3.5 : 3.5;
    [c moveToPoint: [self h2v: cx : cy - d]];
    [c lineToPoint: [self h2v: cx + 7 : cy + d]];
    [c lineToPoint: [self h2v: cx + 14 : cy - d]];
    [c setLineWidth: 2];
    [c setLineCapStyle: NSRoundLineCapStyle];
    [c setLineJoinStyle: NSRoundLineJoinStyle];
    [text setStroke];
    [c stroke];
  }
  if (sub)
    {
      NSDictionary *sa = [NSDictionary dictionaryWithObjectsAndKeys: sf, NSFontAttributeName,
                                       [text colorWithAlphaComponent: 0.86 * [text alphaComponent]],
                                       NSForegroundColorAttributeName, nil];
      NSPoint o = [self h2v: 20 : blockTop + tH + sH];
      /* stay left of the curve where the subtitle's line ends (TYP-02b:
       * one line, ellipsis) */
      CGFloat avail = [self planeEdgeXAt: blockTop + tH + sH] - 20 - 10;

      sub = croTruncated(sub, sa, avail);
      [sub drawAtPoint: NSMakePoint(o.x, o.y) withAttributes: sa];
    }
}

- (void) drawUtilityTitle
{
  NSFont *f = [NSFont fontWithName: @"CromaticaSans-Medium" size: 17] ?: [NSFont boldSystemFontOfSize: 17];
  NSMutableParagraphStyle *ps = AUTORELEASE([[NSParagraphStyle defaultParagraphStyle] mutableCopy]);
  NSDictionary *a;
  CGFloat h = [f ascender] - [f descender];
  NSRect t = [self triadHeaderRect];
  NSPoint o = [self h2v: 16 : floor((CroUtilityHeaderH - h) / 2) + h];
  NSString *title = [window title] ?: @"";

  /* DLG-01/03: the native alert and the file panels show their title in
     the content at 21.5/500; the header stays quiet instead of repeating
     it ("Open" twice) or saying "Alert". */
  if ([window isKindOfClass: [NSSavePanel class]]
      || [window isKindOfClass: NSClassFromString(@"GSAlertPanel")])
    return;
  [ps setLineBreakMode: NSLineBreakByTruncatingTail];
  a = [NSDictionary dictionaryWithObjectsAndKeys: f, NSFontAttributeName, WINK(1.0),
                    NSForegroundColorAttributeName, ps, NSParagraphStyleAttributeName, nil];
  /* GNUstep clips instead of truncating: end the title with an ellipsis
   * before the triad (TYP-02b) */
  title = croTruncated(title, a, MAX(0, NSMinX(t) - 16 - 12));
  [title drawAtPoint: o withAttributes: a];
}

/* WIN-04 glyphs in a 16 x 16 box (y down), centred on c (header coords). */
- (void) drawGlyph: (int)part centre: (NSPoint)c colour: (NSColor *)colour
{
  NSBezierPath *p = [NSBezierPath bezierPath];
  CGFloat ox = c.x - 8, oy = c.y - 8;
#define G(X, Y) [self h2v: ox + (X) : oy + (Y)]

  if (part == CroPartMin)
    {
      [p moveToPoint: G(4, 10.5)];
      [p lineToPoint: G(12, 10.5)];
      [p setLineWidth: 1.5];
    }
  else if (part == CroPartMax)
    {
      const CGFloat k = 0.5522847498;
      (void)k;
      [p moveToPoint: G(3.5, 7.8)];
      [p curveToPoint: G(7.8, 3.5) controlPoint1: G(3.5, 5.2) controlPoint2: G(5.2, 3.5)];
      [p lineToPoint: G(12.5, 3.5)];
      [p lineToPoint: G(12.5, 8.2)];
      [p curveToPoint: G(8.2, 12.5) controlPoint1: G(12.5, 10.8) controlPoint2: G(10.8, 12.5)];
      [p lineToPoint: G(3.5, 12.5)];
      [p closePath];
      [p setLineWidth: 1.5];
    }
  else
    {
      [p moveToPoint: G(4.5, 4.5)];
      [p lineToPoint: G(11.5, 11.5)];
      [p moveToPoint: G(11.5, 4.5)];
      [p lineToPoint: G(4.5, 11.5)];
      [p setLineWidth: 1.7];
    }
#undef G
  [p setLineCapStyle: NSRoundLineCapStyle];
  [p setLineJoinStyle: NSRoundLineJoinStyle];
  [colour setStroke];
  [p stroke];
}

- (void) drawTriad
{
  CromaticaPainter *painter = [(id)[GSTheme theme] painter];
  NSRect tv = [self triadViewRect], th = [self triadHeaderRect];
  int n = [self regionCount], i;
  BOOL active = [self isActive];
  static const int parts3[3] = { CroPartMin, CroPartMax, CroPartClose };
  CGFloat x = NSMinX(th);

  for (i = 0; i < n; i++)
    {
      int part = n == 1 ? CroPartClose : parts3[i];
      /* close is cinnabar on the active window, ivory otherwise (WIN-04) */
      NSString *fam = (part == CroPartClose && active) ? @"cinnabar" : @"ivory";
      CromaticaSurfaceState s = [self stateForPart: part];
      CGFloat rw = CroRegionW[n == 1 ? 2 : i];
      NSColor *glyph;

      [painter paintFamily: fam state: s inRect: tv flipped: NO pressable: YES
                      clip: [self regionPath: i]];

      if (s == CromaticaDisabled)
        glyph = WDISABLED;
      else if ([fam isEqualToString: @"cinnabar"])
        glyph = [painter labelColorForFamily: fam state: s];
      else
        glyph = CromaticaIsHighContrast() ? WINK(1.0) : WINK(0.74);
      [self drawGlyph: part
               centre: NSMakePoint(x + rw / 2 + (i == 0 && n == 3 ? 2 : 0), NSMinY(th) + CroTriadH / 2)
               colour: glyph];
      x += rw;
    }
  /* seams: a 1 pt ink line between the ivory regions (TOK-07m); light on
   * the cinnabar edge */
  if (n == 3)
    {
      NSBezierPath *s0 = [self seamPath: 0], *s1 = [self seamPath: 1];

      [NSGraphicsContext saveGraphicsState];
      /* the painted surface (2 pt kept for the shadow): no tick below */
      [[CromaticaPainter silhouetteInRect: NSMakeRect(NSMinX(tv), NSMinY(tv) + 2, NSWidth(tv), NSHeight(tv) - 2)
                                  flipped: NO] addClip];
      [s0 setLineWidth: 1];
      [WINK(CromaticaIsHighContrast() ? 1.0 : 0.16) setStroke];
      [s0 stroke];
      [s1 setLineWidth: 1];
      if (active && !CromaticaIsHighContrast())
        {
          NSAffineTransform *t = [NSAffineTransform transform];
          [t translateXBy: 0.6 yBy: 0];
          [[NSColor colorWithCalibratedRed: 1.0 green: 246 / 255.0 blue: 226 / 255.0 alpha: 0.35] setStroke];
          [[t transformBezierPath: s1] stroke];
          [WINK(0.20) setStroke];
          [s1 stroke];
        }
      else
        {
          [WINK(CromaticaIsHighContrast() ? 1.0 : 0.16) setStroke];
          [s1 stroke];
        }
      [NSGraphicsContext restoreGraphicsState];
    }
}

- (void) drawOutline
{
  NSRect b = [self bounds];
  BOOL maxed = croWMIsMaximized(window);

  if (maxed)
    return;   /* WIN-06: maximised windows lose the frame */
  [WINK(CromaticaIsHighContrast() ? 1.0 : ([self isActive] ? 0.32 : 0.24)) set];
  if (_csd)
    {
      /* the backend rounds the corners (GSBackWindowCornerRadius 6):
         the outline follows them (WIN-01a) */
      NSBezierPath *o = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(b, 0.5, 0.5)
                                                        xRadius: 5.5 yRadius: 5.5];
      [o setLineWidth: 1];
      [o stroke];
      return;
    }
  NSFrameRectWithWidthUsingOperation(b, 1, NSCompositeSourceOver);
}

/* ---- WIN-03 tool zone ---- */

/* Windows with the full 60 pt header carry their toolbar in it. */
- (BOOL) hostsToolbar
{
  return hasTitleBar && ![self isUtility];
}

/* From idW + 46 to W - (148 + 24), controls H 34 (30 under 640 pt),
 * vertically centred in the header. */
- (NSRect) toolZoneRect
{
  CGFloat W = NSWidth([self bounds]);
  /* a Trellis header bar starts 16 pt nearer the curve: its items sit
     lower than the curve's overhang, and narrow windows need the room */
  CGFloat x0 = [self planeWidth] + (_headerBar != nil ? CroHeaderBarGap : 46);
  CGFloat x1 = [self regionCount] == 0 ? W - 16 : W - 172;
  CGFloat h = W < 640 ? 30 : 34;
  NSPoint bl = [self h2v: x0 : (CroHeaderH + h) / 2];

  return NSMakeRect(bl.x, bl.y, MAX(0, x1 - x0), h);
}

- (void) placeToolbarView: (GSToolbarView *)tv
{
  NSRect z = [self toolZoneRect];
  CGFloat h;

  [tv setBorderMask: GSToolbarViewNoBorder];
  /* Search fields shrink first, down to 130 pt; the stock layout then
   * gives them back any width the zone has spare. */
  BOOL relayout = (NSWidth([tv frame]) != NSWidth(z));
  {
    NSEnumerator *e = [[[tv toolbar] items] objectEnumerator];
    NSToolbarItem *it;

    while ((it = [e nextObject]) != nil)
      if ([[it view] isKindOfClass: [NSSearchField class]] && [it minSize].width > 130)
        {
          NSSize mx = [it maxSize];
          [it setMinSize: NSMakeSize(130, [it minSize].height)];
          [it setMaxSize: NSMakeSize(MAX(mx.width, 130), mx.height)];
          relayout = YES;
        }
  }
  if (relayout)
    {
      [tv setFrameSize: NSMakeSize(NSWidth(z), 100)];
      [tv _reload];   /* lays the items out again; overflow goes to the More mark */
    }
  /* the items keep their own height; the zone only centres them */
  h = MIN([tv _heightFromLayout], CroHeaderH - 4);
  [tv setFrame: NSMakeRect(NSMinX(z), floor(NSMidY(z) - h / 2), NSWidth(z), h)];
  [self setNeedsDisplayInRect: titleBarRect];
  if (croDebugMenu())
    {
      NSView *sv;
      NSEnumerator *e = [[tv subviews] objectEnumerator];
      NSLog(@"toolzone: zone %@ tv %@ layoutH %g", NSStringFromRect(z), NSStringFromRect([tv frame]),
            [tv _heightFromLayout]);
      while ((sv = [e nextObject]) != nil)
        {
          NSView *bv;
          NSEnumerator *f = [[sv subviews] objectEnumerator];
          NSLog(@"toolzone:  %@ %@ hidden=%d", [sv class], NSStringFromRect([sv frame]), [sv isHidden]);
          while ((bv = [f nextObject]) != nil)
            NSLog(@"toolzone:    %@ %@", [bv class], NSStringFromRect([bv frame]));
        }
    }
}

- (void) addToolbarView: (GSToolbarView *)tv
{
  if (![self hostsToolbar])
    {
      [super addToolbarView: tv];
      return;
    }
  hasToolbar = YES;
  [self addSubview: tv];
  [self placeToolbarView: tv];   /* no change to the window's height */
}

- (void) removeToolbarView: (GSToolbarView *)tv
{
  if (![self hostsToolbar] || [tv superview] != self)
    {
      [super removeToolbarView: tv];
      return;
    }
  hasToolbar = NO;
  [tv removeFromSuperviewWithoutNeedingDisplay];
  [self setNeedsDisplayInRect: titleBarRect];
}

/* A Trellis header bar (-setGSThemeTitlebarHeaderView:, Trellis 0.13.7):
 * the whole header in the tool zone, between the plane and the window
 * buttons, instead of a toolbar; its slot="title" item goes into the
 * plane. nil gives it back. */
- (BOOL) takeHeaderBar: (NSView *)bar
{
  if (bar == nil)
    {
      if (_titleItem != nil)
        [_titleItem setHidden: NO];
      _titleItem = nil;
      if (_headerBar != nil && [_headerBar superview] == self)
        [_headerBar removeFromSuperviewWithoutNeedingDisplay];
      _headerBar = nil;
      DESTROY(_pwTitle);
      [self setNeedsDisplayInRect: titleBarRect];
      return YES;
    }
  if (![self hostsToolbar])
    return NO;
  if (_headerBar != nil && _headerBar != bar)
    [self takeHeaderBar: nil];
  _headerBar = bar;
  _titleItem = croHeaderTitleItem(bar);
  [_titleItem setHidden: YES];
  [self addSubview: bar];
  DESTROY(_pwTitle);   /* the plane's width follows the title */
  [self placeHeaderBar];
  return YES;
}

/* A resize places the bar before the header draws at the new width
 * (-layout came after one draw with the old frame). */
- (void) resizeSubviewsWithOldSize: (NSSize)oldSize
{
  [super resizeSubviewsWithOldSize: oldSize];
  if (_headerBar != nil)
    [self placeHeaderBar];
}

/* The bar fills the tool zone, centred in the header at its natural
 * height (it lays its own items out when its frame is set). */
- (void) placeHeaderBar
{
  NSRect z;
  CGFloat h;

  if (_headerBar == nil)
    return;
  z = [self toolZoneRect];
  h = NSHeight([_headerBar frame]);
  if ([_headerBar respondsToSelector: @selector(naturalSize)])
    {
      NSSize (*ns)(id, SEL) = (NSSize (*)(id, SEL))[_headerBar methodForSelector: @selector(naturalSize)];
      h = ns(_headerBar, @selector(naturalSize)).height;
    }
  h = MIN(MAX(h, 1), CroHeaderH - 4);
  [_headerBar setFrame: NSMakeRect(NSMinX(z), floor(NSMidY(z) - h / 2), NSWidth(z), h)];
  [self setNeedsDisplayInRect: titleBarRect];
}

- (void) adjustToolbarView: (GSToolbarView *)tv
{
  if ([self hostsToolbar] && [tv superview] == self)
    [self placeToolbarView: tv];
  else
    [super adjustToolbarView: tv];
}

- (void) layout
{
  GSToolbarView *tv = [[window toolbar] _toolbarView];

  if (_headerBar != nil)
    {
      [super layout];
      [self placeHeaderBar];
      return;
    }

  if (hasToolbar && [self hostsToolbar] && [tv superview] == self)
    {
      /* the stock layout would take the toolbar's height from the content */
      hasToolbar = NO;
      [super layout];
      hasToolbar = YES;
      [self placeToolbarView: tv];
    }
  else
    [super layout];
}

- (void) drawRect: (NSRect)rect
{
  /* the content (window background), as GSWindowDecorationView does */
  if (NSIntersectsRect(rect, contentRect))
    {
      NSRectFillUsingOperation(contentRect, NSCompositeClear);
      [[GSTheme theme] drawWindowBackground: contentRect view: self];
    }
  /* The 1 pt border outside contentRect (left, right, bottom) is made
   * opaque, so the outline's ink sits on the window and not on the
   * backend's shadow, which showed through it as a hard dark line along
   * the bottom and sides (Daniel #12581). With CSD it follows the
   * backend's corner radius (6), so the corners stay cut. */
  if (!NSEqualRects(contentRect, [self bounds]))
    {
      NSRect b = [self bounds];
      NSBezierPath *ring = _csd
        ? [NSBezierPath bezierPathWithRoundedRect: b xRadius: 6 yRadius: 6]
        : [NSBezierPath bezierPathWithRect: b];

      [ring appendBezierPath: [NSBezierPath bezierPathWithRect: contentRect]];
      [ring setWindingRule: NSEvenOddWindingRule];
      [([window backgroundColor] ?: [NSColor windowBackgroundColor]) set];
      [ring fill];
    }
  if (hasTitleBar && NSIntersectsRect(rect, titleBarRect))
    {
      [self drawHeader];
      if ([self isUtility])
        {
          if (isTitled)
            [self drawUtilityTitle];
        }
      else
        [self drawPlane];
      if ([self regionCount] > 0)
        [self drawTriad];
    }
  [self drawOutline];
}

/* ---- events ---- */

- (NSView *) hitTest: (NSPoint)aPoint
{
  NSPoint p = [self convertPoint: aPoint fromView: [self superview]];
  NSRect b = [self bounds];

  /* outside the frame, in the backend's band: only the edges */
  if (!NSPointInRect(p, b))
    return [self edgeDirectionAt: p] >= 0 ? self : nil;
  /* the edges resize even where the content view lies under them */
  if (!_csd && [self edgeDirectionAt: p] >= 0)
    {
      NSView *under = [super hitTest: aPoint];
      BOOL corner = [self edgeIsCornerAt: p];
      if (!corner && [under isKindOfClass: [NSScroller class]]
          && p.x >= CroEdgeOverScroller && p.x <= NSMaxX(b) - CroEdgeOverScroller
          && p.y >= CroEdgeOverScroller)
        return under;
      return self;
    }
  return [super hitTest: aPoint];
}

/* The grips show their direction (GNUstep has no diagonal cursors, so
 * the corners say left-right). */
- (void) resetCursorRects
{
  NSRect b = [self bounds];
  CGFloat W = NSWidth(b), H = NSHeight(b);

  [super resetCursorRects];
  if (!([window styleMask] & NSResizableWindowMask) || croWMIsMaximized(window))
    return;
  if ([self resizesOutside])
    {
      CGFloat l = _band[0], r = _band[1], t = _band[2], bo = _band[3];
      [self addCursorRect: NSMakeRect(-l, -bo, l, H + bo + t) cursor: [NSCursor resizeLeftRightCursor]];
      [self addCursorRect: NSMakeRect(W, -bo, r, H + bo + t) cursor: [NSCursor resizeLeftRightCursor]];
      [self addCursorRect: NSMakeRect(0, -bo, W, bo) cursor: [NSCursor resizeUpDownCursor]];
      [self addCursorRect: NSMakeRect(0, H, W, t) cursor: [NSCursor resizeUpDownCursor]];
      return;
    }
  [self addCursorRect: NSMakeRect(0, 0, CroEdgeBand, H) cursor: [NSCursor resizeLeftRightCursor]];
  [self addCursorRect: NSMakeRect(W - CroEdgeBand, 0, CroEdgeBand, H) cursor: [NSCursor resizeLeftRightCursor]];
  [self addCursorRect: NSMakeRect(CroEdgeCorner, 0, W - 2 * CroEdgeCorner, CroEdgeBand)
               cursor: [NSCursor resizeUpDownCursor]];
  [self addCursorRect: NSMakeRect(CroEdgeCorner, H - CroEdgeTop, W - 2 * CroEdgeCorner, CroEdgeTop)
               cursor: [NSCursor resizeUpDownCursor]];
}

- (BOOL) edgeIsCornerAt: (NSPoint)p
{
  NSRect b = [self bounds];
  BOOL nearL = p.x < CroEdgeCorner, nearR = p.x > NSMaxX(b) - CroEdgeCorner;
  BOOL nearB = p.y < CroEdgeCorner, nearT = p.y > NSMaxY(b) - CroEdgeCorner;
  return (nearL || nearR) && (nearB || nearT);
}

- (int) edgeDirectionAt: (NSPoint)p
{
  NSRect b = [self bounds];
  BOOL left, right, bottom, top;

  if ([self resizesOutside])
    {
      /* the band outside the frame; inside, presses are the content's */
      NSRect area = NSMakeRect(-_band[0], -_band[3], NSWidth(b) + _band[0] + _band[1],
                               NSHeight(b) + _band[2] + _band[3]);
      if (NSPointInRect(p, b) || !NSPointInRect(p, area))
        return -1;
      /* outside the left or right edge: that edge, and the top or
         bottom too within 8 pt of a corner (the grip reaches 20 pt) */
      left = p.x < 0;
      right = p.x >= NSMaxX(b);
      bottom = p.y < 0;
      top = p.y >= NSMaxY(b);
      if (left || right)
        {
          bottom = p.y < CroEdgeCorner - CroEdgeOutside;
          top = p.y > NSMaxY(b) - (CroEdgeCorner - CroEdgeOutside);
        }
      else
        {
          left = p.x < CroEdgeCorner - CroEdgeOutside;
          right = p.x > NSMaxX(b) - (CroEdgeCorner - CroEdgeOutside);
        }
      if (!([window styleMask] & NSResizableWindowMask) || croWMIsMaximized(window))
        return -1;
      if (top && left) return CroMoveResizeSizeTopLeft;
      if (top && right) return CroMoveResizeSizeTopRight;
      if (bottom && left) return CroMoveResizeSizeBottomLeft;
      if (bottom && right) return CroMoveResizeSizeBottomRight;
      if (left) return CroMoveResizeSizeLeft;
      if (right) return CroMoveResizeSizeRight;
      if (bottom) return CroMoveResizeSizeBottom;
      if (top) return CroMoveResizeSizeTop;
      return -1;
    }
  left = p.x < CroEdgeBand, right = p.x > NSMaxX(b) - CroEdgeBand;
  bottom = p.y < CroEdgeBand, top = p.y > NSMaxY(b) - CroEdgeTop;

  /* a corner grip reaches 20 pt along both of its edges */
  if (left || right || bottom || top)
    {
      if (p.x < CroEdgeCorner && (bottom || top)) left = YES;
      if (p.x > NSMaxX(b) - CroEdgeCorner && (bottom || top)) right = YES;
      if (p.y < CroEdgeCorner && (left || right)) bottom = YES;
      if (p.y > NSMaxY(b) - CroEdgeCorner && (left || right)) top = YES;
    }

  if (!([window styleMask] & NSResizableWindowMask) || croWMIsMaximized(window))
    return -1;
  if (top && left) return CroMoveResizeSizeTopLeft;
  if (top && right) return CroMoveResizeSizeTopRight;
  if (bottom && left) return CroMoveResizeSizeBottomLeft;
  if (bottom && right) return CroMoveResizeSizeBottomRight;
  if (left) return CroMoveResizeSizeLeft;
  if (right) return CroMoveResizeSizeRight;
  if (bottom) return CroMoveResizeSizeBottom;
  if (top) return CroMoveResizeSizeTop;
  return -1;
}

- (void) performPart: (int)part
{
  switch (part)
    {
      case CroPartMin:
        [window performMiniaturize: self];
        break;
      case CroPartMax:
        if (!croWMToggleMaximized(window))
          [window performZoom: self];
        break;
      case CroPartClose:
        [window performClose: self];
        break;
      case CroPartPlane:
        if (_titleItem != nil)
          [self openTitleItemMenu];
        else
          [self openAppMenu];
        break;
    }
}

/* The title item's menu, attached to the plane's bottom-left corner as
 * the app menu is; an item without a menu is clicked. */
- (void) openTitleItemMenu
{
  NSButton *b = croTitleItemButton(_titleItem);
  NSMenu *m = [b isKindOfClass: [NSPopUpButton class]] ? [(NSPopUpButton *)b menu] : [b menu];

  /* a pull-down (<button kind="menu">) keeps its face in item 0: show
     the rest */
  if ([b isKindOfClass: [NSPopUpButton class]] && [(NSPopUpButton *)b pullsDown] && [m numberOfItems] > 1)
    {
      NSMenu *rest = AUTORELEASE([[NSMenu alloc] initWithTitle: [m title]]);
      NSInteger i;

      [rest setAutoenablesItems: [m autoenablesItems]];   /* Trellis enables its own */
      for (i = 1; i < [m numberOfItems]; i++)
        {
          NSMenuItem *o = [m itemAtIndex: i], *c = AUTORELEASE([o copy]);
          [c setTarget: [o target]];
          [c setAction: [o action]];
          [c setEnabled: [o isEnabled]];
          [rest addItem: c];
        }
      m = rest;
    }

  if (m == nil || [m numberOfItems] == 0)
    {
      [b performClick: self];
      return;
    }
  _menuOpen = YES;
  [self setNeedsDisplayInRect: titleBarRect];
  [window displayIfNeeded];
  {
    /* as a context menu at the plane's bottom-left corner: libs-gui's
       -popUpMenuPositioningItem:… ended at once after the click's release */
    NSPoint at = [self convertPoint: [self h2v: 0 : CroHeaderH] toView: nil];
    NSEvent *ev = [NSEvent mouseEventWithType: NSRightMouseDown location: at
                                modifierFlags: 0 timestamp: [[NSApp currentEvent] timestamp]
                                 windowNumber: [window windowNumber] context: nil
                                  eventNumber: 0 clickCount: 1 pressure: 1];
    [NSMenu popUpContextMenu: m withEvent: ev forView: self];
  }
  _menuOpen = NO;
  [self setNeedsDisplayInRect: titleBarRect];
  /* a pop-up button shows the choice: the plane's title follows it */
  DESTROY(_pwTitle);
  [self placeHeaderBar];
}

/* Track a press on a part until release; act when released over it. */
- (void) trackPart: (int)part withEvent: (NSEvent *)event
{
  NSPoint p = [self convertPoint: [event locationInWindow] fromView: nil];
  NSPoint start = [event locationInWindow];
  BOOL up = NO;

  _pressed = part;
  [self setNeedsDisplayInRect: titleBarRect];
  [window displayIfNeeded];
  while (!up)
    {
      /* Short slices, and the X server's word on the button: a quick
       * click's release can be consumed before this loop asks for it
       * (the app's activation on its first click). */
      NSEvent *e = [window nextEventMatchingMask: NSLeftMouseDraggedMask | NSLeftMouseUpMask
                                       untilDate: [NSDate dateWithTimeIntervalSinceNow: 0.05]
                                          inMode: NSEventTrackingRunLoopMode
                                         dequeue: YES];
      int over;

      if (e != nil)
        {
          p = [self convertPoint: [e locationInWindow] fromView: nil];
          up = ([e type] == NSLeftMouseUp);
          /* The title plane (the app menu's opener) moves the window
           * when dragged 4 px, as the rest of the header does; a click
           * still opens the menu (Daniel, 2026-12-28). */
          if (!up && part == CroPartPlane
              && fabs([e locationInWindow].x - start.x) + fabs([e locationInWindow].y - start.y) >= 4)
            {
              _pressed = CroPartNone;
              [self setNeedsDisplayInRect: titleBarRect];
              if (!croWMMoveResize(window, CroMoveResizeMove))
                [self moveWindowStartingWithEvent: event];
              return;
            }
        }
      else
        {
          int b = croButtonDown();
          if (b == 0)
            {
              up = YES;
              p = [self convertPoint: [window mouseLocationOutsideOfEventStream] fromView: nil];
            }
          else if (b < 0)
            continue;   /* not X11: keep waiting for the event */
        }
      over = [self partAtPoint: p] == part ? part : CroPartNone;
      if (!up && over != _pressed)
        {
          _pressed = over;
          [self setNeedsDisplayInRect: titleBarRect];
          [window displayIfNeeded];
        }
    }
  _pressed = CroPartNone;
  [self setNeedsDisplayInRect: titleBarRect];
  if ([self partAtPoint: p] == part)
    [self performPart: part];
}

- (void) mouseDown: (NSEvent *)event
{
  NSPoint p = [self convertPoint: [event locationInWindow] fromView: nil];
  int edge = [self edgeDirectionAt: p];
  int part;

  if (edge >= 0)
    {
      if (!croWMMoveResize(window, edge)
          && (edge == CroMoveResizeSizeBottom || edge == CroMoveResizeSizeBottomLeft
              || edge == CroMoveResizeSizeBottomRight))
        {
          /* GNUstep's own loop resizes from the bottom edge only */
          resizeBarRect = NSMakeRect(0, 0, NSWidth([self bounds]), CroEdgeBand);
          [self resizeWindowStartingWithEvent: event];
          resizeBarRect = NSZeroRect;
        }
      return;
    }
  if (!hasTitleBar || !NSPointInRect(p, titleBarRect))
    {
      [super mouseDown: event];
      return;
    }
  part = [self partAtPoint: p];
  if (part != CroPartNone && [self partEnabled: part])
    {
      [self trackPart: part withEvent: event];
      return;
    }
  if ([event clickCount] == 2 && ([window styleMask] & NSResizableWindowMask))
    {
      [self performPart: CroPartMax];
      return;
    }
  /* Move only once the pointer has really moved, so clicks stay clicks. */
  {
    NSEvent *e;
    NSPoint start = [event locationInWindow];

    while (YES)
      {
        e = [window nextEventMatchingMask: NSLeftMouseDraggedMask | NSLeftMouseUpMask
                                untilDate: [NSDate distantFuture]
                                   inMode: NSEventTrackingRunLoopMode
                                  dequeue: YES];
        if ([e type] == NSLeftMouseUp)
          return;
        if (fabs([e locationInWindow].x - start.x) + fabs([e locationInWindow].y - start.y) >= 4)
          break;
      }
    if (!croWMMoveResize(window, CroMoveResizeMove))
      [self moveWindowStartingWithEvent: event];
  }
}

/* WIN-01 drag from header controls, as GNOME header bars do (Daniel,
 * 2026-12-22): a press on a button, segmented control or path in the
 * header waits to see what it is. Moving 4 px before release moves the
 * window and the control never sees the press; releasing first replays
 * the press and the release to the control, so a click stays a click.
 * Text fields and pop-up buttons get their press at once: typing and
 * selecting must not wait, and a pop-up opens on press. Returns YES if it
 * handled the event. */
- (BOOL) dragFromHeaderControl: (NSEvent *)event
{
  NSPoint p = [self convertPoint: [event locationInWindow] fromView: nil];
  NSView *hit;
  NSPoint start = [event locationInWindow];
  NSButton *pressed = nil;
  NSEvent *e;

  if (!hasTitleBar || ![self hostsToolbar] || !NSPointInRect(p, titleBarRect)
      || [self edgeDirectionAt: p] >= 0)
    return NO;
  hit = [self hitTest: [event locationInWindow]];   /* the frame view is the root */
  if (![hit isKindOfClass: [NSControl class]] || ![(NSControl *)hit isEnabled]
      || [hit isKindOfClass: [NSPopUpButton class]]
      || [hit isKindOfClass: [NSTextView class]] || ![hit isDescendantOf: self])
    return NO;
  /* A header text field (the search) waits like a button while it isn't
   * being edited: a drag moves the window, a release replays the click
   * and it focuses as before (Daniel, 2026-12-28). Once it's being
   * edited, a drag selects text. */
  if ([hit isKindOfClass: [NSTextField class]])
    {
      NSResponder *fr = [window firstResponder];

      if (![(NSTextField *)hit isEditable] && ![(NSTextField *)hit isSelectable])
        return NO;
      if (fr == hit || ([fr isKindOfClass: [NSTextView class]]
                        && [(NSTextView *)fr delegate] == (id)hit))
        return NO;
    }

  if ([hit isKindOfClass: [NSButton class]])
    {
      pressed = (NSButton *)hit;
      [pressed highlight: YES];
    }
  while (YES)
    {
      e = [window nextEventMatchingMask: NSLeftMouseDraggedMask | NSLeftMouseUpMask
                              untilDate: [NSDate distantFuture]
                                 inMode: NSEventTrackingRunLoopMode
                                dequeue: YES];
      if ([e type] == NSLeftMouseUp)
        {
          if (pressed)
            [pressed highlight: NO];
          /* replay: the control tracks the press and finds the release */
          [NSApp postEvent: e atStart: YES];
          return NO;
        }
      if (fabs([e locationInWindow].x - start.x) + fabs([e locationInWindow].y - start.y) >= 4)
        break;
    }
  if (pressed)
    [pressed highlight: NO];
  if (!croWMMoveResize(window, CroMoveResizeMove))
    [self moveWindowStartingWithEvent: event];
  return YES;
}

/* WIN-02 activation: the two-column application menu (MNU-01), attached
 * to the plane's bottom-left corner. */
- (void) openAppMenu
{
  [self openAppMenuWithKeyboard: NO];
}

- (void) openAppMenuWithKeyboard: (BOOL)keyboard
{
  if ([NSApp mainMenu] == nil || [self isUtility] || [self isFilePanel] || !hasTitleBar)
    return;
  _menuOpen = YES;
  _hover = CroPartNone;
  [self setNeedsDisplayInRect: titleBarRect];
  [window displayIfNeeded];
  CromaticaRunAppMenu(self, [self h2v: 0 : CroHeaderH], keyboard);
  _menuOpen = NO;
  [self setNeedsDisplayInRect: titleBarRect];
}

/* WIN-02: the identity plane as a keyboard focus stop. It is not a
 * view in the app's key-view loop: the window's event hook (below) moves
 * focus onto it when Tab wraps past the last key view or Shift-Tab goes
 * back past the first, and the window itself is first responder while it
 * holds focus. */
- (BOOL) identityFocusable
{
  return hasTitleBar && ![self isUtility] && [NSApp mainMenu] != nil;
}

- (BOOL) identityFocused
{
  return _idFocus;
}

- (void) setIdentityFocused: (BOOL)f
{
  if (f == _idFocus)
    return;
  _idFocus = f;
  if (f)
    [window makeFirstResponder: window];
  [self setNeedsDisplayInRect: titleBarRect];
}

- (BOOL) isPlanePoint: (NSPoint)p
{
  return [self partAtPoint: p] == CroPartPlane;
}

/* ---- accessibility: the header's drawn controls ---- */
- (BOOL) isAccessibilityElement { return NO; }

- (NSArray *) accessibilityChildren
{
  NSMutableArray *a = [NSMutableArray array];
  NSRect tv = [self triadViewRect];
  int n = [self regionCount], i;
  static const int parts3[3] = { CroPartMin, CroPartMax, CroPartClose };
  CGFloat x = NSMinX(tv);

  if (!hasTitleBar)
    return a;
  if (![self isUtility])
    {
      NSRect pb = NSIntersectionRect([[self planePath] bounds], titleBarRect);
      CroA11yElement *e;

      pb.size.width = MAX(0, [self planeWidth] - NSMinX(pb) + NSMinX(titleBarRect));
      /* the plane names the app and opens its menu (WIN-02); the window
         title (subtitle) is its help text, as the window title is */
      e = croA11y(self, NSAccessibilityMenuButtonRole,
                  [NSString stringWithFormat: @"%@ menu", [self appTitle]], pb,
                  [NSApp mainMenu] != nil);
      {
        NSString *sub = [self subtitle];
        NSString *help = sub ? [NSString stringWithFormat: @"%@; F10", sub] : @"F10";
        ASSIGN(e->_help, help);
      }
      e->_focused = _idFocus;
      e->_selected = _menuOpen;
      e->_part = CroPartPlane;
      [a addObject: e];
    }
  for (i = 0; i < n; i++)
    {
      int part = n == 1 ? CroPartClose : parts3[i];
      CGFloat w = n == 1 ? NSWidth(tv) : CroRegionW[i];
      NSString *name = part == CroPartMin ? @"Minimise" : (part == CroPartMax ? @"Maximise" : @"Close");
      CroA11yElement *e = croA11y(self, NSAccessibilityButtonRole, name,
                                  NSMakeRect(x, NSMinY(tv), w, NSHeight(tv)), [self partEnabled: part]);

      e->_part = part;
      [a addObject: e];
      x += w;
    }
  return a;
}

- (id) accessibilityFocusedUIElement
{
  NSEnumerator *en;
  CroA11yElement *e;

  if (!_idFocus)
    return nil;
  en = [[self accessibilityChildren] objectEnumerator];
  while ((e = [en nextObject]) != nil)
    if (e->_focused)
      return e;
  return nil;
}

- (id) accessibilityHitTest: (NSPoint)screenPoint
{
  NSEnumerator *en = [[self accessibilityChildren] objectEnumerator];
  CroA11yElement *e;

  while ((e = [en nextObject]) != nil)
    if (NSPointInRect(screenPoint, [e accessibilityFrame]))
      return e;
  return nil;
}

- (BOOL) croA11yPress: (CroA11yElement *)e
{
  if (![self partEnabled: e->_part])
    return NO;
  if (e->_part == CroPartPlane)
    [self openAppMenuWithKeyboard: YES];
  else
    [self performPart: e->_part];
  return YES;
}

@end

/* ---- MNU-01 application menu ------------------------------------------ */

/* Rows in the rail: the main menu's top-level items with submenus are
 * menus, the rest commands (MNU-01: never invented, renamed or reordered).
 * The list shows the selected menu's items (MNU-03 rows). */
static const CGFloat CroMenuRowH = 30, CroMenuSepH = 9, CroMenuPad = 6;
static const CGFloat CroMenuMaxH = 372;
static NSInteger croLastMenu = 0;     /* last-used menu (MNU-01 opening) */

@interface CromaticaAppMenuView : NSView
{
@public
  NSMenu *_root;
  NSMutableArray *_menus, *_commands;
  NSInteger _sel;          /* selected menu (rail) */
  NSInteger _hotCommand;   /* hovered command, -1 */
  NSInteger _hotItem;      /* highlighted list item, -1 */
  BOOL _inList;            /* keyboard focus in the list (else the rail) */
  CGFloat _railW, _listW;
  CGFloat _listScroll;     /* list column scrolled by, past CroMenuMaxH */
  CGFloat _drop;           /* open motion: rows drawn this far up, 0 at rest */
}
- (id) initWithMenu: (NSMenu *)root;
- (NSSize) preferredSize;
@end

static NSFont *
croMenuFont(BOOL medium, CGFloat size)
{
  NSFont *f = [NSFont fontWithName: medium ? @"CromaticaSans-Medium" : @"CromaticaSans-Regular" size: size];
  return f ?: [NSFont menuFontOfSize: size];
}

static BOOL
croHidden(NSMenuItem *it)
{
  return [it respondsToSelector: @selector(isHidden)]
    && ((BOOL (*)(id, SEL))objc_msgSend)(it, @selector(isHidden));
}

static NSString *
croKeyString(NSMenuItem *item)
{
  NSMenuItemCell *c;
  NSString *s;

  if ([[item keyEquivalent] length] == 0)
    return nil;
  c = AUTORELEASE([NSMenuItemCell new]);
  [c setMenuItem: item];
  s = [c respondsToSelector: @selector(_keyEquivalentString)]
    ? [c performSelector: @selector(_keyEquivalentString)] : [item keyEquivalent];
  return s;
}

static void
croChevron(NSPoint c, CGFloat h, NSColor *colour, CGFloat width)
{
  /* a right-pointing chevron h tall, centred on c, flipped view */
  NSBezierPath *p = [NSBezierPath bezierPath];

  [p moveToPoint: NSMakePoint(c.x - h / 4, c.y - h / 2)];
  [p lineToPoint: NSMakePoint(c.x + h / 4, c.y)];
  [p lineToPoint: NSMakePoint(c.x - h / 4, c.y + h / 2)];
  [p setLineWidth: width];
  [p setLineCapStyle: NSRoundLineCapStyle];
  [p setLineJoinStyle: NSRoundLineJoinStyle];
  [colour setStroke];
  [p stroke];
}

@implementation CromaticaAppMenuView

- (BOOL) isFlipped { return YES; }

- (id) initWithMenu: (NSMenu *)root
{
  NSInteger i, n;

  self = [super initWithFrame: NSMakeRect(0, 0, 10, 10)];
  if (self == nil)
    return nil;
  _root = RETAIN(root);
  _menus = [NSMutableArray new];
  _commands = [NSMutableArray new];
  [root update];
  n = [root numberOfItems];
  for (i = 0; i < n; i++)
    {
      NSMenuItem *it = (NSMenuItem *)[root itemAtIndex: i];
      if ([it isSeparatorItem] || croHidden(it))
        continue;
      if ([it hasSubmenu])
        {
          if ([[it submenu] numberOfItems] > 0)   /* an empty menu has nothing to show */
            [_menus addObject: it];
        }
      else
        [_commands addObject: it];
    }
  _sel = MIN(MAX(croLastMenu, 0), (NSInteger)[_menus count] - 1);
  _hotCommand = _hotItem = -1;
  [self validateSelected];
  return self;
}

- (void) dealloc
{
  RELEASE(_root);
  RELEASE(_menus);
  RELEASE(_commands);
  [super dealloc];
}

- (NSMenu *) selectedMenu
{
  return _sel >= 0 && _sel < (NSInteger)[_menus count] ? [[_menus objectAtIndex: _sel] submenu] : nil;
}

/* validate before display, so disabled items show disabled (MNU-01) */
- (void) validateSelected
{
  [[self selectedMenu] update];
}

- (NSArray *) listItems
{
  NSMenu *m = [self selectedMenu];
  NSMutableArray *a = [NSMutableArray array];
  NSInteger i, n = [m numberOfItems];

  for (i = 0; i < n; i++)
    if (!croHidden((NSMenuItem *)[m itemAtIndex: i]))
      [a addObject: [m itemAtIndex: i]];
  return a;
}

- (CGFloat) railHeight
{
  CGFloat h = CroMenuPad * 2 + [_menus count] * CroMenuRowH + [_commands count] * CroMenuRowH;
  if ([_commands count] && [_menus count])
    h += CroMenuSepH;
  return h;
}

- (CGFloat) listHeightFor: (NSArray *)items
{
  CGFloat h = CroMenuPad * 2;
  NSEnumerator *e = [items objectEnumerator];
  NSMenuItem *it;

  while ((it = [e nextObject]) != nil)
    h += [it isSeparatorItem] ? CroMenuSepH : CroMenuRowH;
  return h;
}

- (NSSize) preferredSize
{
  NSDictionary *reg = [NSDictionary dictionaryWithObject: croMenuFont(NO, 16) forKey: NSFontAttributeName];
  NSDictionary *med = [NSDictionary dictionaryWithObject: croMenuFont(YES, 16) forKey: NSFontAttributeName];
  NSDictionary *key = [NSDictionary dictionaryWithObject: croMenuFont(NO, 14) forKey: NSFontAttributeName];
  CGFloat rail = 0, list = 0, h = [self railHeight];
  NSEnumerator *e;
  NSMenuItem *it;
  NSInteger i;

  e = [_menus objectEnumerator];
  while ((it = [e nextObject]) != nil)
    rail = MAX(rail, [[it title] sizeWithAttributes: med].width);
  e = [_commands objectEnumerator];
  while ((it = [e nextObject]) != nil)
    {
      NSString *k = croKeyString(it);
      rail = MAX(rail, [[it title] sizeWithAttributes: med].width
                 + (k ? [k sizeWithAttributes: key].width + 16 : 0));
    }
  _railW = MAX(150, ceil(rail) + 56);
  /* the list is as wide as the widest menu, so it doesn't jump as the
   * selection moves; each menu is validated first, since an app may set
   * its items' titles there */
  for (i = 0; i < (NSInteger)[_menus count]; i++)
    {
      NSMenu *m = [[_menus objectAtIndex: i] submenu];
      NSInteger j;

      [m update];

      h = MAX(h, [self listHeightFor: [m itemArray]]);
      for (j = 0; j < [m numberOfItems]; j++)
        {
          NSMenuItem *x = (NSMenuItem *)[m itemAtIndex: j];
          NSString *k = croKeyString(x);
          CGFloat w = 6 + 24 + MIN(420, [[x title] sizeWithAttributes: reg].width)
            + ([x hasSubmenu] ? 28 + 12 : (k ? 28 + [k sizeWithAttributes: key].width : 0)) + 14;
          list = MAX(list, w);
        }
    }
  _listW = MAX(230, ceil(list));
  return NSMakeSize(_railW + _listW, MIN(h, CroMenuMaxH));
}

/* rail row rects (flipped): menus, then a separator, then commands */
- (NSRect) railRectForMenu: (NSInteger)i
{
  return NSMakeRect(0, CroMenuPad + i * CroMenuRowH, _railW, CroMenuRowH);
}

- (NSRect) railRectForCommand: (NSInteger)i
{
  CGFloat y = CroMenuPad + [_menus count] * CroMenuRowH + ([_menus count] ? CroMenuSepH : 0);
  return NSMakeRect(0, y + i * CroMenuRowH, _railW, CroMenuRowH);
}

- (NSRect) listRectForItem: (NSInteger)i
{
  NSArray *items = [self listItems];
  CGFloat y = CroMenuPad;
  NSInteger k;

  for (k = 0; k < i; k++)
    y += [[items objectAtIndex: k] isSeparatorItem] ? CroMenuSepH : CroMenuRowH;
  y -= _listScroll;
  return NSMakeRect(_railW, y, _listW,
                    [[items objectAtIndex: i] isSeparatorItem] ? CroMenuSepH : CroMenuRowH);
}

/* hit-testing: returns 1 menu, 2 command, 3 list item, 0 none */
- (int) hit: (NSPoint)p index: (NSInteger *)index
{
  NSInteger i;
  NSArray *items;

  if (p.x < _railW)
    {
      for (i = 0; i < (NSInteger)[_menus count]; i++)
        if (NSPointInRect(p, [self railRectForMenu: i])) { *index = i; return 1; }
      for (i = 0; i < (NSInteger)[_commands count]; i++)
        if (NSPointInRect(p, [self railRectForCommand: i])) { *index = i; return 2; }
      return 0;
    }
  items = [self listItems];
  for (i = 0; i < (NSInteger)[items count]; i++)
    if (NSPointInRect(p, [self listRectForItem: i])) { *index = i; return 3; }
  return 0;
}

/* MNU-01: a list taller than the menu (CroMenuMaxH) scrolls: the wheel,
 * and the keyboard keeps the highlighted item in view. */
- (CGFloat) maxListScroll
{
  return MAX(0, [self listHeightFor: [self listItems]] - NSHeight([self bounds]));
}

- (void) scrollListBy: (CGFloat)dy
{
  CGFloat s = MIN(MAX(0, _listScroll + dy), [self maxListScroll]);
  if (s != _listScroll)
    {
      _listScroll = s;
      [self setNeedsDisplay: YES];
    }
}

- (void) revealItem: (NSInteger)i
{
  NSRect r;
  if (i < 0)
    return;
  r = [self listRectForItem: i];
  if (NSMinY(r) < CroMenuPad)
    [self scrollListBy: NSMinY(r) - CroMenuPad];
  else if (NSMaxY(r) > NSHeight([self bounds]) - CroMenuPad)
    [self scrollListBy: NSMaxY(r) - NSHeight([self bounds]) + CroMenuPad];
}

- (void) drawRect: (NSRect)r
{
  NSRect b = [self bounds];
  NSFont *reg = croMenuFont(NO, 16), *med = croMenuFont(YES, 16), *keyf = croMenuFont(NO, 14);
  NSFont *cmdKey = croMenuFont(NO, 12.5);
  CromaticaPainter *painter = [(id)[GSTheme theme] painter];
  NSColor *ink = WINK(1.0), *on = WCOL(CROON());
  NSArray *items = [self listItems];
  NSInteger i;

  [WCOL(@"croMenu") set];
  NSRectFill(b);
  /* open motion: the rows settle into place inside the menu, which stays
     attached to the plane (moving the mapped window put it 1 pt high
     under WMs other than Mutter) */
  [NSGraphicsContext saveGraphicsState];
  if (_drop > 0)
    {
      NSAffineTransform *t = [NSAffineTransform transform];
      [t translateXBy: 0 yBy: -_drop];
      [t concat];
    }

  /* rail */
  for (i = 0; i < (NSInteger)[_menus count]; i++)
    {
      NSRect row = [self railRectForMenu: i];
      NSMenuItem *it = [_menus objectAtIndex: i];
      BOOL sel = (i == _sel);
      NSDictionary *a;

      if (sel)
        {
          /* SUR-02 plane, shape 0 3 22 0 / 0 3 100% 0: square leading
           * corners, a 3 pt top-right, a 22 x full-height bottom-right
           * sweep (the sidebar selection's) */
          NSRect s = NSMakeRect(0, NSMinY(row), _railW - 6, CroMenuRowH);
          NSBezierPath *p = [NSBezierPath bezierPath];
          CGFloat k = 0.5522847498, x1 = NSMaxX(s), y0 = NSMinY(s), y1 = NSMaxY(s);

          [p moveToPoint: NSMakePoint(NSMinX(s), y0)];
          [p lineToPoint: NSMakePoint(x1 - 3, y0)];
          [p curveToPoint: NSMakePoint(x1, y0 + 3) controlPoint1: NSMakePoint(x1 - 3 + 3 * k, y0)
            controlPoint2: NSMakePoint(x1, y0 + 3 - 3 * k)];
          [p curveToPoint: NSMakePoint(x1 - 22, y1)
            controlPoint1: NSMakePoint(x1, y0 + 3 + (y1 - y0 - 3) * k)
            controlPoint2: NSMakePoint(x1 - 22 + 22 * k, y1)];
          [p lineToPoint: NSMakePoint(NSMinX(s), y1)];
          [p closePath];
          /* APP-06: the rail selection follows the identity family */
          [painter paintPlaneFamily: CromaticaAppFamily() state: CromaticaNormal inPath: p rect: s flipped: YES];
        }
      a = [NSDictionary dictionaryWithObjectsAndKeys: sel ? med : reg, NSFontAttributeName,
                        sel ? on : ([it isEnabled] ? ink : WDISABLED), NSForegroundColorAttributeName, nil];
      [[it title] drawAtPoint: NSMakePoint(16, NSMidY(row) - [[it title] sizeWithAttributes: a].height / 2)
               withAttributes: a];
      croChevron(NSMakePoint(_railW - 12 - 6 - 3, NSMidY(row)), 12, sel ? on : WINK(0.50), 1.8);
    }
  if ([_commands count] && [_menus count])
    {
      CGFloat y = CroMenuPad + [_menus count] * CroMenuRowH + floor(CroMenuSepH / 2);
      [WINK(0.12) set];
      NSRectFillUsingOperation(NSMakeRect(12, y, _railW - 24, 1), NSCompositeSourceOver);
    }
  for (i = 0; i < (NSInteger)[_commands count]; i++)
    {
      NSRect row = [self railRectForCommand: i];
      NSMenuItem *it = [_commands objectAtIndex: i];
      NSString *k = croKeyString(it);
      NSDictionary *a = [NSDictionary dictionaryWithObjectsAndKeys: med, NSFontAttributeName,
                                      [it isEnabled] ? ink : WDISABLED, NSForegroundColorAttributeName, nil];

      if (i == _hotCommand && [it isEnabled])
        {
          [WCOL(@"croMenuHot") set];
          NSRectFill(NSMakeRect(0, NSMinY(row), _railW - 1, CroMenuRowH));
        }
      [[it title] drawAtPoint: NSMakePoint(16, NSMidY(row) - [[it title] sizeWithAttributes: a].height / 2)
               withAttributes: a];
      if (k)
        {
          NSDictionary *ka = [NSDictionary dictionaryWithObjectsAndKeys: cmdKey, NSFontAttributeName,
                                           WINK(0.50), NSForegroundColorAttributeName, nil];
          NSSize ks = [k sizeWithAttributes: ka];
          [k drawAtPoint: NSMakePoint(_railW - 12 - ks.width, NSMidY(row) - ks.height / 2) withAttributes: ka];
        }
    }
  /* rail's right border */
  [WINK(0.10) set];
  NSRectFillUsingOperation(NSMakeRect(_railW - 1, 0, 1, NSHeight(b)), NSCompositeSourceOver);

  /* list (MNU-03 rows) */
  for (i = 0; i < (NSInteger)[items count]; i++)
    {
      NSMenuItem *it = [items objectAtIndex: i];
      NSRect row = [self listRectForItem: i];
      BOOL en = [it isEnabled];
      NSString *k;
      NSDictionary *a;
      CGFloat lx = NSMinX(row) + 6 + 24;

      if ([it isSeparatorItem])
        {
          [WINK(0.12) set];
          NSRectFillUsingOperation(NSMakeRect(NSMinX(row) + 6, NSMinY(row) + 4, NSWidth(row) - 20, 1),
                                   NSCompositeSourceOver);
          continue;
        }
      if (i == _hotItem && en)
        {
          [WCOL(@"croMenuHot") set];
          NSRectFill(NSMakeRect(NSMinX(row) + 1, NSMinY(row), NSWidth(row) - 2, CroMenuRowH));
        }
      if ([it state] != NSOffState)
        {
          NSBezierPath *p = [NSBezierPath bezierPath];
          CGFloat cx = NSMinX(row) + 6 + 12, cy = NSMidY(row), s13 = 13;
          [p moveToPoint: NSMakePoint(cx - s13 * 0.36, cy + s13 * 0.02)];
          [p lineToPoint: NSMakePoint(cx - s13 * 0.10, cy + s13 * 0.26)];
          [p lineToPoint: NSMakePoint(cx + s13 * 0.38, cy - s13 * 0.28)];
          [p setLineWidth: 1.8];
          [p setLineCapStyle: NSRoundLineCapStyle];
          [p setLineJoinStyle: NSRoundLineJoinStyle];
          [(en ? WCOL(@"croPetrolFace") : WINK(0.35)) setStroke];
          [p stroke];
        }
      a = [NSDictionary dictionaryWithObjectsAndKeys: reg, NSFontAttributeName,
                        en ? ink : WDISABLED, NSForegroundColorAttributeName, nil];
      /* the room preferredSize measured: the trailing chevron or
         shortcut and the 14 pt inset (it reserved 60 here, more than
         was measured, so the widest item without a shortcut was cut:
         "Sign out of work acco…", mail-client 2026-12-23) */
      k = [it hasSubmenu] ? nil : croKeyString(it);
      [croTruncated([it title], a, MIN(420, NSMaxX(row) - lx - 14
                                       - ([it hasSubmenu] ? 28 + 12
                                          : k ? 28 + [k sizeWithAttributes:
                                              [NSDictionary dictionaryWithObject: keyf forKey: NSFontAttributeName]].width : 0)))
            drawAtPoint: NSMakePoint(lx, NSMidY(row) - [[it title] sizeWithAttributes: a].height / 2)
         withAttributes: a];
      if ([it hasSubmenu])
        croChevron(NSMakePoint(NSMaxX(row) - 14 - 3, NSMidY(row)), 12, WINK(en ? 0.62 : 0.30), 1.8);
      else if ((k = croKeyString(it)) != nil)
        {
          NSDictionary *ka = [NSDictionary dictionaryWithObjectsAndKeys: keyf, NSFontAttributeName,
                                           WINK(en ? 0.50 : 0.28), NSForegroundColorAttributeName, nil];
          NSSize ks = [k sizeWithAttributes: ka];
          [k drawAtPoint: NSMakePoint(NSMaxX(row) - 14 - ks.width, NSMidY(row) - ks.height / 2)
          withAttributes: ka];
        }
    }

  /* more above or below a scrolled list: a quiet chevron on a fade */
  if ([self maxListScroll] > 0)
    {
      CGFloat cx = _railW + _listW / 2;
      int k;
      for (k = 0; k < 2; k++)
        {
          BOOL top = (k == 0);
          if (top ? _listScroll <= 0 : _listScroll >= [self maxListScroll])
            continue;
          {
            NSRect band = NSMakeRect(_railW, top ? 0 : NSMaxY(b) - 18, _listW - 1, 18);
            NSBezierPath *c = [NSBezierPath bezierPath];
            CGFloat y = NSMidY(band), d = top ? -3 : 3;   /* flipped: + is down */
            [WCOL(@"croMenu") set];
            NSRectFill(band);
            [c moveToPoint: NSMakePoint(cx - 6, y - d)];
            [c lineToPoint: NSMakePoint(cx, y + d)];
            [c lineToPoint: NSMakePoint(cx + 6, y - d)];
            [c setLineWidth: 1.6];
            [c setLineCapStyle: NSRoundLineCapStyle];
            [c setLineJoinStyle: NSRoundLineJoinStyle];
            [WINK(0.60) setStroke];
            [c stroke];
          }
        }
    }

  [NSGraphicsContext restoreGraphicsState];

  /* 1 pt border, none along the top where it attaches to the plane;
     square top-left, the other corners radius 3 where they can show */
  CromaticaMenuShape(self, YES, WINK(CromaticaIsHighContrast() ? 1.0 : 0.16), YES);
}

- (NSInteger) firstEnabledFrom: (NSInteger)i step: (NSInteger)d
{
  NSArray *items = [self listItems];
  NSInteger n = [items count];

  for (; i >= 0 && i < n; i += d)
    {
      NSMenuItem *it = [items objectAtIndex: i];
      if (![it isSeparatorItem] && [it isEnabled])
        return i;
    }
  return -1;
}

- (void) selectMenu: (NSInteger)i
{
  if (i < 0 || i >= (NSInteger)[_menus count] || i == _sel)
    return;
  _sel = i;
  croLastMenu = i;
  _hotItem = -1;
  _listScroll = 0;
  [self validateSelected];
  [self setNeedsDisplay: YES];
}


/* ---- accessibility: rail menus, rail commands, the open list ---- */
- (BOOL) isAccessibilityElement { return YES; }
- (NSString *) accessibilityRole { return NSAccessibilityMenuRole; }
- (NSString *) accessibilityLabel { return [_root title]; }

- (NSArray *) accessibilityChildren
{
  NSMutableArray *a = [NSMutableArray array];
  NSArray *items = [self listItems];
  NSInteger i;

  for (i = 0; i < (NSInteger)[_menus count]; i++)
    {
      NSMenuItem *it = [_menus objectAtIndex: i];
      /* libs-gui declares no menu bar item role: this is its spelling */
      CroA11yElement *e = croA11y(self, @"NSAccessibilityMenuBarItemRole", [it title],
                                  [self railRectForMenu: i], YES);
      e->_selected = i == _sel;
      e->_focused = i == _sel && !_inList;
      e->_kind = 1;
      e->_part = (int)i;
      [a addObject: e];
    }
  for (i = 0; i < (NSInteger)[_commands count]; i++)
    {
      NSMenuItem *it = [_commands objectAtIndex: i];
      CroA11yElement *e = croA11y(self, NSAccessibilityMenuItemRole, [it title],
                                  [self railRectForCommand: i], [it isEnabled]);
      ASSIGN(e->_help, croKeyString(it));
      e->_selected = i == _hotCommand;
      e->_kind = 2;
      [a addObject: e];
    }
  for (i = 0; i < (NSInteger)[items count]; i++)
    {
      NSMenuItem *it = [items objectAtIndex: i];
      CroA11yElement *e;

      if ([it isSeparatorItem])
        continue;
      e = croA11y(self, NSAccessibilityMenuItemRole, [it title], [self listRectForItem: i], [it isEnabled]);
      ASSIGN(e->_help, croKeyString(it));
      e->_selected = i == _hotItem;
      e->_focused = i == _hotItem && _inList;
      e->_kind = 3;
      [a addObject: e];
    }
  return a;
}

/* Pressing a rail menu shows its list. Items are chosen through the
   menu's own loop (keyboard or pointer), which dispatches after the
   menu window is gone: not from here. */
- (BOOL) croA11yPress: (CroA11yElement *)e
{
  if (e->_kind != 1)
    return NO;
  [self selectMenu: e->_part];
  return YES;
}

@end

/* The menu window runs its own loop: pointer and keyboard per MNU-01,
 * dismissal on a click outside, Escape, activation or deactivation. An
 * activated item is dispatched after the window is gone, through the
 * native path (-performActionForItemAtIndex:, which validates and sends
 * the action exactly as a menu does). */

static void
CromaticaRunAppMenu(NSView *owner, NSPoint anchor, BOOL keyboard)
{
  NSWindow *parent = [owner window];
  NSMenu *root = [NSApp mainMenu];
  CromaticaAppMenuView *v;
  NSPanel *panel;
  NSSize size;
  NSPoint top;
  NSMenuItem *chosen = nil;
  NSMenu *cascade = nil;
  NSRect cascadeRow = NSZeroRect;
  BOOL done = NO;
  NSTimeInterval animStart = 0, animDur = 0;
  CGFloat animDrop = 0;

  if (root == nil)
    return;
  v = AUTORELEASE([[CromaticaAppMenuView alloc] initWithMenu: root]);
  if ([v->_menus count] == 0 && [v->_commands count] == 0)
    return;
  size = [v preferredSize];
  /* top-left at the plane's bottom-left (window x 0, y 60). The screen is
     in pixels and the size in points: they differ when GSScaleFactor does. */
  top = [parent convertBaseToScreen: [owner convertPoint: anchor toView: nil]];
  /* an NSMenuPanel, so the backend types it _POPUP_MENU (GNOME grew
     the plain panel open from its centre, as a dialog) and, through
     croMenuPanelInit, makes it a rounded popover */
  panel = [[NSClassFromString(@"NSMenuPanel") ?: [NSPanel class] alloc]
              initWithContentRect: NSMakeRect(top.x, top.y - size.height * [parent userSpaceScaleFactor],
                                              size.width, size.height)
                                     styleMask: NSBorderlessWindowMask
                                       backing: NSBackingStoreBuffered
                                         defer: NO];
  /* the panel is ours: closing keeps it, and it goes with this pool
     (password-manager measured 19 kB kept per opening, 2026-12-30) */
  [panel setReleasedWhenClosed: NO];
  [panel setLevel: NSPopUpMenuWindowLevel];
  [panel setHasShadow: YES];
  [panel setAcceptsMouseMovedEvents: YES];
  [panel setContentView: v];
  [v setFrame: NSMakeRect(0, 0, size.width, size.height)];
  if (keyboard)
    {
      v->_inList = YES;
      v->_hotItem = [v firstEnabledFrom: 0 step: 1];
    }
  /* Open motion: an approved exception to MOT-05 for this menu only
     (Daniel, 2026-12-23, after GNOME stopped animating it once it became
     a real menu): an ease-out fade (CromaticaMenuOpenDuration, 200 ms) while the rows drop (CromaticaMenuOpenDrop, 6 pt) into
     place inside the attached menu.
     Stepped from this menu's own event loop below (a timer never fired
     here, and the menu stayed invisible, 2026-12-22). Reduced motion:
     instant, as MOT-05 says. */
  if (![CromaticaMotion reduceMotion])
    {
      double scale = [[NSUserDefaults standardUserDefaults] doubleForKey: @"CromaticaMotionScale"];

      animDur = [CromaticaMotion menuOpenDuration] * (scale > 0 ? scale : 1.0);
      animDrop = [CromaticaMotion menuOpenDrop];
      if (animDur > 0)
        {
          v->_drop = animDrop;
          [panel setAlphaValue: 0.0];
        }
    }
  [panel orderFront: nil];
  animStart = [NSDate timeIntervalSinceReferenceDate];
  if (croDebugMenu())
    NSLog(@"appmenu: ordered front, visible=%d num=%ld", [panel isVisible], (long)[panel windowNumber]);
  [panel display];
  [panel flushWindow];
  croXFlush();
  if (croDebugMenu())
    {
      NSInteger i;
      NSLog(@"appmenu: open %@ menus=%lu commands=%lu", NSStringFromRect([panel frame]),
            (unsigned long)[v->_menus count], (unsigned long)[v->_commands count]);
      for (i = 0; i < (NSInteger)[v->_menus count]; i++)
        NSLog(@"appmenu:  %@ -> %ld items", [[v->_menus objectAtIndex: i] title],
              (long)[[[v->_menus objectAtIndex: i] submenu] numberOfItems]);
    }

  while (!done)
    {
      NSEvent *e = [NSApp nextEventMatchingMask: NSAnyEventMask
                                      untilDate: animDur > 0
                                                 ? [NSDate dateWithTimeIntervalSinceNow: 1.0 / 60.0]
                                                 : [NSDate distantFuture]
                                         inMode: NSEventTrackingRunLoopMode
                                        dequeue: YES];
      NSEventType t;

      if (animDur > 0)
        {
          double k = ([NSDate timeIntervalSinceReferenceDate] - animStart) / animDur;

          if (k >= 1.0)
            {
              animDur = 0;
              v->_drop = 0;
              [v display];
              [panel setAlphaValue: 1.0];
            }
          else
            {
              double ease = 1.0 - pow(1.0 - MAX(k, 0.0), 3.0);   /* ease-out */
              v->_drop = animDrop * (1.0 - ease);
              [v display];
              [panel setAlphaValue: ease];
            }
          croXFlush();
        }
      if (e == nil)
        continue;
      t = [e type];
      if (croDebugMenu())
        NSLog(@"appmenu: event %d win %ld", (int)t, (long)[e windowNumber]);
      NSPoint sp = [NSEvent mouseLocation];
      NSPoint p = [v convertPoint: [panel convertScreenToBase: sp] fromView: nil];
      BOOL inside = NSPointInRect(p, [v bounds]);
      NSInteger idx = -1;
      int what = inside ? [v hit: p index: &idx] : 0;

      if (t == NSMouseMoved || t == NSLeftMouseDragged)
        {
          NSInteger hc = -1, hi = -1;
          if (what == 1)
            [v selectMenu: idx];           /* hover selects at once */
          else if (what == 2)
            hc = idx;
          else if (what == 3)
            hi = idx;
          if (hc != v->_hotCommand || (inside && hi != v->_hotItem))
            {
              v->_hotCommand = hc;
              if (inside)
                v->_hotItem = hi;
              [v setNeedsDisplay: YES];
            }
        }
      else if (t == NSScrollWheel)
        {
          if (inside && p.x >= v->_railW)
            [v scrollListBy: -[e deltaY] * CroMenuRowH];
        }
      else if (t == NSLeftMouseDown || t == NSRightMouseDown)
        {
          if (!inside)
            {
              /* outside: close; a click on the plane only closes */
              done = YES;
            }
        }
      else if (t == NSLeftMouseUp && inside)
        {
          if (what == 2)
            {
              NSMenuItem *it = [v->_commands objectAtIndex: idx];
              if ([it isEnabled]) { chosen = it; done = YES; }
            }
          else if (what == 3)
            {
              NSMenuItem *it = [[v listItems] objectAtIndex: idx];
              if ([it hasSubmenu] && [it isEnabled])
                {
                  cascade = [it submenu];
                  cascadeRow = [v listRectForItem: idx];
                  done = YES;
                }
              else if (![it isSeparatorItem] && [it isEnabled])
                {
                  chosen = it;
                  done = YES;
                }
            }
        }
      else if (t == NSKeyDown)
        {
          NSString *ch = [e charactersIgnoringModifiers];
          unichar c = [ch length] ? [ch characterAtIndex: 0] : 0;
          NSArray *items = [v listItems];

          if (croDebugMenu())
            NSLog(@"appmenu: key %x inList %d sel %ld", c, v->_inList, (long)v->_sel);
          if (c == 27 || c == '\t')
            done = YES;
          else if (!v->_inList)
            {
              if (c == NSUpArrowFunctionKey)
                [v selectMenu: MAX(0, v->_sel - 1)];
              else if (c == NSDownArrowFunctionKey)
                [v selectMenu: MIN((NSInteger)[v->_menus count] - 1, v->_sel + 1)];
              else if (c == NSRightArrowFunctionKey || c == '\r' || c == ' ' || c == 3)
                {
                  v->_inList = YES;
                  v->_hotItem = [v firstEnabledFrom: 0 step: 1];
                  [v revealItem: v->_hotItem];
                  [v setNeedsDisplay: YES];
                }
            }
          else
            {
              NSInteger h = v->_hotItem, n = [items count], nh = h;

              if (c == NSUpArrowFunctionKey)
                nh = [v firstEnabledFrom: (h < 0 ? n - 1 : h - 1) step: -1];
              else if (c == NSDownArrowFunctionKey)
                nh = [v firstEnabledFrom: h + 1 step: 1];
              else if (c == NSHomeFunctionKey)
                nh = [v firstEnabledFrom: 0 step: 1];
              else if (c == NSEndFunctionKey)
                nh = [v firstEnabledFrom: n - 1 step: -1];
              else if (c == NSLeftArrowFunctionKey)
                {
                  v->_inList = NO;
                  v->_hotItem = -1;
                  [v setNeedsDisplay: YES];
                  continue;
                }
              else if ((c == '\r' || c == 3 || c == ' ' || c == NSRightArrowFunctionKey) && h >= 0)
                {
                  NSMenuItem *it = [items objectAtIndex: h];
                  if ([it hasSubmenu])
                    {
                      cascade = [it submenu];
                      cascadeRow = [v listRectForItem: h];
                      done = YES;
                    }
                  else if (c != NSRightArrowFunctionKey)
                    {
                      chosen = it;
                      done = YES;
                    }
                  continue;
                }
              if (nh >= 0 && nh != h)
                {
                  v->_hotItem = nh;
                  [v revealItem: nh];
                  [v setNeedsDisplay: YES];
                }
            }
        }
      else if (t == NSAppKitDefined && [e subtype] == NSApplicationDeactivatedEventType)
        done = YES;
      else if (t == NSAppKitDefined || t == NSSystemDefined || t == NSApplicationDefined)
        [NSApp sendEvent: e];   /* exposes, moves, focus: the windows need them */
      if ([v needsDisplay])
        {
          [panel displayIfNeeded];
          [panel flushWindow];
          croXFlush();
        }
    }

  if (croDebugMenu())
    NSLog(@"appmenu: loop done chosen=%@ cascade=%@", [chosen title], [cascade title]);
  if (cascade != nil)
    {
      /* MNU-01: Right opens a cascade, drawn as a Cromatica pop-up list */
      NSPoint at = [panel convertBaseToScreen: [v convertPoint: NSMakePoint(NSMaxX(cascadeRow), NSMinY(cascadeRow))
                                                       toView: nil]];
      NSEvent *ev = [NSEvent mouseEventWithType: NSRightMouseDown
                                       location: [parent convertScreenToBase: at]
                                  modifierFlags: 0 timestamp: 0
                                   windowNumber: [parent windowNumber]
                                        context: nil eventNumber: 0 clickCount: 1 pressure: 1];
      [panel orderOut: nil];
      [NSMenu popUpContextMenu: cascade withEvent: ev forView: owner];
    }
  [panel orderOut: nil];
  [panel close];
  AUTORELEASE(panel);
  croXFlush();
  if (croDebugMenu())
    NSLog(@"appmenu: closed");
  if (chosen != nil)
    {
      NSMenu *m = [chosen menu];
      NSInteger i = [m indexOfItem: chosen];
      if (i >= 0)
        [m performActionForItemAtIndex: i];
    }
}

/* ---- F10 anywhere in the window (WIN-02 activation, MNU-01) ---------- */

static IMP stockWindowSendEvent = NULL;
static CroHook hWinSendEvent;   /* defined with the others below */

/* The key view a Tab lands on first, and the logical responder (the
   field, not its field editor) */
static id
croLogicalResponder(NSWindow *w)
{
  id fr = [w firstResponder];

  if ([fr isKindOfClass: [NSText class]] && [fr isFieldEditor] && [fr delegate] != nil)
    return [fr delegate];
  return fr;
}

/* The plane sits in the key loop just before this view: the window's
   initial first responder, or the next view that can take focus when it
   cannot (disabled, hidden). A view being edited counts as able, since
   canBecomeKeyView is false for the field that holds the field editor.
   That goes for the views after the first too: Trellis' initial first
   responder is a placeholder in front of the first control. */
static NSView *
croFirstKeyView(NSWindow *w)
{
  NSView *start = [w initialFirstResponder], *v;
  id editing = croLogicalResponder(w);
  NSUInteger n = 0;

  if (start == nil)
    return [[w contentView] nextValidKeyView];
  for (v = start; v != nil && n < 1000; v = [v nextKeyView], n++)
    {
      if (n > 0 && v == start)
        break;
      if (v == editing || [v canBecomeKeyView])
        return v;
    }
  return nil;
}

/* WIN-02: Tab onto and off the identity plane, and its keys. YES if the
   event was used. */
static BOOL
croIdentityFocusKey(NSWindow *w, CromaticaWindowDecorationView *dv, NSEvent *e)
{
  NSString *ch = [e charactersIgnoringModifiers];
  unichar c = [ch length] ? [ch characterAtIndex: 0] : 0;
  NSUInteger mods = [e modifierFlags] & (NSShiftKeyMask | NSControlKeyMask | NSAlternateKeyMask | NSCommandKeyMask);
  BOOL tab = (c == '\t' || c == NSBackTabCharacter) && (mods & ~NSShiftKeyMask) == 0;
  BOOL back = tab && (c == NSBackTabCharacter || (mods & NSShiftKeyMask));
  NSView *first;

  if (![dv identityFocusable])
    return NO;
  if ([dv identityFocused])
    {
      if ([w firstResponder] != (NSResponder *)w)
        {
          [dv setIdentityFocused: NO];      /* something else took focus */
          return NO;
        }
      if (mods == 0 && (c == '\r' || c == 3 || c == ' ' || c == NSDownArrowFunctionKey))
        {
          [dv openAppMenuWithKeyboard: YES];
          return YES;
        }
      if (tab || (mods == 0 && c == 0x1b))
        {
          first = croFirstKeyView(w);
          [dv setIdentityFocused: NO];
          [w makeFirstResponder: back ? ([first previousValidKeyView] ?: first) : first];
          return YES;
        }
      return NO;
    }
  if (!tab)
    return NO;
  first = croFirstKeyView(w);
  if (first == nil)
    return NO;
  {
    id fr = croLogicalResponder(w);
    BOOL onto = back ? (fr == first)
                     : ([fr isKindOfClass: [NSView class]] && [(NSView *)fr nextValidKeyView] == first
                        && fr != first);
    if (onto || fr == (id)w || fr == nil)
      {
        if ([[w firstResponder] isKindOfClass: [NSText class]])
          [w endEditingFor: nil];
        [dv setIdentityFocused: YES];
        return YES;
      }
  }
  return NO;
}

static void
croWindowSendEvent(id self, SEL _cmd, NSEvent *e)
{
  CRO_PASS_VOID(hWinSendEvent, void (*)(id, SEL, NSEvent *), e);
  if ([e type] == NSKeyDown)
    {
      NSView *frameView = [[(NSWindow *)self contentView] superview];
      if ([frameView isKindOfClass: [CromaticaWindowDecorationView class]])
        {
          CromaticaWindowDecorationView *dv = (CromaticaWindowDecorationView *)frameView;
          NSString *ch = [e charactersIgnoringModifiers];
          unichar c = [ch length] ? [ch characterAtIndex: 0] : 0;
          NSUInteger mods = [e modifierFlags] & (NSControlKeyMask | NSAlternateKeyMask | NSCommandKeyMask);
          id before;

          if (croIdentityFocusKey(self, dv, e))
            return;
          /* the end of a key loop that does not wrap: a Tab that left
             the first responder where it was moves focus onto the plane
             (not in a text view, where Tab is text) */
          if ((c == '\t' || c == NSBackTabCharacter) && mods == 0 && [dv identityFocusable]
              && ![dv identityFocused])
            {
              before = croLogicalResponder(self);
              ((void (*)(id, SEL, NSEvent *))stockWindowSendEvent)(self, _cmd, e);
              if (croLogicalResponder(self) == before
                  && !([[self firstResponder] isKindOfClass: [NSTextView class]]
                       && ![(NSTextView *)[self firstResponder] isFieldEditor]))
                [dv setIdentityFocused: YES];
              return;
            }
        }
    }
  if ([e type] == NSLeftMouseDown)
    {
      NSView *frameView = [[(NSWindow *)self contentView] superview];
      if ([frameView isKindOfClass: [CromaticaWindowDecorationView class]])
        [(CromaticaWindowDecorationView *)frameView setIdentityFocused: NO];
    }
  if ([e type] == NSKeyDown
      && ([e modifierFlags] & (NSShiftKeyMask | NSControlKeyMask | NSAlternateKeyMask | NSCommandKeyMask)) == 0)
    {
      NSString *ch = [e charactersIgnoringModifiers];
      NSView *frameView = [[(NSWindow *)self contentView] superview];

      if ([ch length] == 1 && [ch characterAtIndex: 0] == NSF10FunctionKey
          && [frameView isKindOfClass: [CromaticaWindowDecorationView class]])
        {
          [(CromaticaWindowDecorationView *)frameView openAppMenuWithKeyboard: YES];
          return;
        }
    }
  if ([e type] == NSLeftMouseDown)
    {
      NSView *frameView = [[(NSWindow *)self contentView] superview];
      if ([frameView isKindOfClass: [CromaticaWindowDecorationView class]]
          && [(CromaticaWindowDecorationView *)frameView dragFromHeaderControl: e])
        return;
    }
  ((void (*)(id, SEL, NSEvent *))stockWindowSendEvent)(self, _cmd, e);
  /* Hover follows the pointer on the event itself; the 30 Hz poll only
     covers windows that don't get mouse-moved events. */
  if ([e type] == NSMouseMoved)
    {
      NSView *frameView = [[(NSWindow *)self contentView] superview];
      if ([frameView isKindOfClass: [CromaticaWindowDecorationView class]])
        [(CromaticaWindowDecorationView *)frameView hoverFromEvent];
    }
}

/* A toolbar in the header draws no row of its own: the header shows
 * through, so the view can't claim to be opaque either. */
static IMP stockToolbarDraw = NULL, stockToolbarOpaque = NULL;
static CroHook hToolbarDraw, hToolbarOpaque;

static BOOL
croInHeader(NSView *v)
{
  NSView *sv = [v superview];
  return [sv isKindOfClass: [CromaticaWindowDecorationView class]]
    && [(CromaticaWindowDecorationView *)sv hostsToolbar];
}

static void
croToolbarDraw(id self, SEL _cmd, NSRect r)
{
  CRO_PASS_VOID(hToolbarDraw, void (*)(id, SEL, NSRect), r);
  if (!croInHeader(self))
    ((void (*)(id, SEL, NSRect))stockToolbarDraw)(self, _cmd, r);
}

/* WIN-01 whole-header drag: the toolbar view covers the tool zone, and
 * its own surfaces (the clip view, an item's padding, a space) took the
 * click, so large parts of the header wouldn't move the window (Daniel,
 * Files, 2026-12-22). Only controls take clicks there; the rest falls
 * through to the header. */
static IMP stockToolbarHitTest;

static NSView *
croToolbarHitTest(id self, SEL _cmd, NSPoint p)
{
  NSView *v = ((NSView *(*)(id, SEL, NSPoint))stockToolbarHitTest)(self, _cmd, p);
  NSString *cls;

  if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
    return v;
  if (v == nil)
    return nil;
  cls = NSStringFromClass([v class]);
  if ([v isKindOfClass: [NSPathControl class]]
      && !CromaticaPathHitsSegment((NSPathControl *)v, [v convertPoint: p fromView: [self superview]]))
    return nil;
  if (v == self || [v isKindOfClass: [NSClipView class]]
      || [cls isEqualToString: @"GSToolbarBackView"])
    return nil;
  if ([cls isEqualToString: @"GSToolbarButton"] && [v respondsToSelector: @selector(toolbarItem)])
    {
      NSString *ident = [[v performSelector: @selector(toolbarItem)] itemIdentifier];
      if ([ident isEqualToString: NSToolbarFlexibleSpaceItemIdentifier]
          || [ident isEqualToString: NSToolbarSpaceItemIdentifier]
          || [ident isEqualToString: NSToolbarSeparatorItemIdentifier])
        return nil;
    }
  return v;
}

static BOOL
croToolbarOpaque(id self, SEL _cmd)
{
  CRO_PASS(hToolbarOpaque, BOOL (*)(id, SEL));
  if (croInHeader(self))
    return NO;
  return ((BOOL (*)(id, SEL))stockToolbarOpaque)(self, _cmd);
}

/* Trellis's theme hooks on the window (TRThemeWindowHooks): Cromatica
 * takes a header bar into its title bar. Added to NSWindow while the
 * theme is active; with another theme's decoration they say NO. */
static IMP stockHeaderView = NULL, stockHeaderLayout = NULL;
static BOOL croAddedHeaderView = NO, croAddedHeaderLayout = NO;

static BOOL
croSetHeaderView(id self, SEL _cmd, NSView *bar)
{
  NSView *fv = [[(NSWindow *)self contentView] superview];

  if ([fv isKindOfClass: [CromaticaWindowDecorationView class]]
      && [[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
    return [(CromaticaWindowDecorationView *)fv takeHeaderBar: bar];
  if (stockHeaderView != NULL)
    return ((BOOL (*)(id, SEL, NSView *))stockHeaderView)(self, _cmd, bar);
  return NO;
}

static void
croHeaderNeedsLayout(id self, SEL _cmd, NSView *bar)
{
  NSView *fv = [[(NSWindow *)self contentView] superview];

  if ([fv isKindOfClass: [CromaticaWindowDecorationView class]])
    [(CromaticaWindowDecorationView *)fv placeHeaderBar];
  else if (stockHeaderLayout != NULL)
    ((void (*)(id, SEL, NSView *))stockHeaderLayout)(self, _cmd, bar);
}

static void
croHook(SEL sel, IMP imp, const char *types, IMP *stock, BOOL *added)
{
  Method m = class_getInstanceMethod([NSWindow class], sel);

  if (*added || *stock != NULL)
    return;
  if (m == NULL)
    *added = class_addMethod([NSWindow class], sel, imp, types);
  else if (method_getImplementation(m) != imp)
    *stock = method_setImplementation(m, imp);
}

static void
croUnswap(Class c, SEL sel, IMP *stock)
{
  if (*stock != NULL)
    {
      method_setImplementation(class_getInstanceMethod(c, sel), *stock);
      *stock = NULL;
    }
}

/* POP-01 sticky pop-up lists. Since libs-gui 82717eef (2024-11, "fix
 * issue with nsmenu items") any mouse-up ends menu tracking, so a click
 * on a pop-up button opens the list and the release closes it again,
 * choosing the current item: the list only stayed open when the release
 * happened to arrive before tracking began (Daniel, 2026-12-22: "i have
 * to click several times to get it to open"). GNOME keeps a list open
 * after a click. So: the list opens on the press; releasing before the
 * pointer moves leaves it open, and the next press inside it tracks and
 * chooses as usual; a press outside, or Escape, closes it. Pressing and
 * dragging to an item still chooses on release. */
static IMP stockPopUpTrack = NULL;
static CroHook hPopUpTrack;

static NSPoint
croPointInWindow(NSEvent *e, NSWindow *w)
{
  NSPoint p = [e locationInWindow];
  if ([e window] != nil && [e window] != w)
    p = [w convertScreenToBase: [[e window] convertBaseToScreen: p]];
  return p;
}

static NSEvent *
croRetarget(NSEvent *e, NSWindow *w)
{
  return [NSEvent mouseEventWithType: [e type]
                            location: croPointInWindow(e, w)
                       modifierFlags: [e modifierFlags]
                           timestamp: [e timestamp]
                        windowNumber: [w windowNumber]
                             context: [e context]
                         eventNumber: [e eventNumber]
                          clickCount: [e clickCount]
                            pressure: [e pressure]];
}

/* CMP-10 sleeve pop-up list (SLEEVE-SPEC, Daniel 2026-12-23: list-only
 * widening, dark colours from the mockup, the app menu's open motion).
 * PROTOTYPE, off unless -CromaticaSleeve YES: one shaped window whose
 * button band lies exactly over the closed control and whose list hangs
 * below it (or above, near the bottom edge). The outline keeps the
 * control's big top-left curve and bottom-right sweep; when the list is
 * wider than the control only the list steps out, below the band. */
static NSColor *
croSleeveColour(NSString *key, NSString *fallback)
{
  NSColor *c = [[[GSTheme theme] colors] colorWithKey: key];
  return c ? c : [NSColor colorWithCalibratedWhite: 0.5 alpha: 1];
  (void)fallback;
}

@interface CromaticaSleeveView : NSView
{
@public
  NSPopUpButtonCell *_cell;
  CGFloat _H, _Wb, _W, _row, _pad, _drop;
  BOOL _up;
  NSInteger _hot, _current;
}
@end

@implementation CromaticaSleeveView
- (BOOL) isFlipped { return YES; }
- (BOOL) isOpaque { return NO; }

- (NSRect) bandRect
{
  NSRect b = [self bounds];
  return NSMakeRect(0, _up ? NSHeight(b) - _H : 0, _Wb, _H);
}

- (NSRect) listRect
{
  NSRect b = [self bounds];
  return NSMakeRect(0, _up ? 0 : _H, _W, NSHeight(b) - _H);
}

- (NSRect) rowRect: (NSInteger)i
{
  NSRect l = [self listRect];
  return NSMakeRect(0, NSMinY(l) + _pad + i * _row, _W, _row);
}

- (NSInteger) rowAtPoint: (NSPoint)p
{
  NSInteger n = [[_cell menu] numberOfItems], i;
  for (i = 0; i < n; i++)
    if (NSPointInRect(p, [self rowRect: i]))
      return i;
  return -1;
}

/* the sleeve outline in this flipped view (y down) */
- (NSBezierPath *) outline
{
  NSRect b = [self bounds];
  CGFloat W = _W, T = NSHeight(b), H = _H, wb = _Wb, s = MIN(2.2, H / 4);
  CGFloat tlx = MIN(0.62 * H, 0.30 * wb), tly = MIN(0.56 * H, 0.45 * wb);
  CGFloat brx = MIN(0.50 * H, 0.30 * wb), bry = MIN(0.48 * H, 0.45 * wb);
  NSBezierPath *p = [NSBezierPath bezierPath];
  const CGFloat k = 0.5523;
  /* top edge from the top-left curve */
  [p moveToPoint: NSMakePoint(tlx, 0)];
  if (wb < W && !_up)
    {
      CGFloat c = 4;
      [p lineToPoint: NSMakePoint(wb - s, 0)];
      [p curveToPoint: NSMakePoint(wb, s) controlPoint1: NSMakePoint(wb - s + k * s, 0) controlPoint2: NSMakePoint(wb, s - k * s)];
      [p lineToPoint: NSMakePoint(wb, H - c)];
      [p curveToPoint: NSMakePoint(wb + c, H) controlPoint1: NSMakePoint(wb, H - c + k * c) controlPoint2: NSMakePoint(wb + c - k * c, H)];
      [p lineToPoint: NSMakePoint(W - s, H)];
      [p curveToPoint: NSMakePoint(W, H + s) controlPoint1: NSMakePoint(W - s + k * s, H) controlPoint2: NSMakePoint(W, H + s - k * s)];
    }
  else
    {
      [p lineToPoint: NSMakePoint(W - s, 0)];
      [p curveToPoint: NSMakePoint(W, s) controlPoint1: NSMakePoint(W - s + k * s, 0) controlPoint2: NSMakePoint(W, s - k * s)];
    }
  [p lineToPoint: NSMakePoint(W, T - bry)];
  [p curveToPoint: NSMakePoint(W - brx, T) controlPoint1: NSMakePoint(W, T - bry + k * bry) controlPoint2: NSMakePoint(W - brx + k * brx, T)];
  [p lineToPoint: NSMakePoint(s, T)];
  [p curveToPoint: NSMakePoint(0, T - s) controlPoint1: NSMakePoint(s - k * s, T) controlPoint2: NSMakePoint(0, T - s + k * s)];
  [p lineToPoint: NSMakePoint(0, tly)];
  [p curveToPoint: NSMakePoint(tlx, 0) controlPoint1: NSMakePoint(0, tly - k * tly) controlPoint2: NSMakePoint(tlx - k * tlx, 0)];
  [p closePath];
  return p;
}

- (void) drawRect: (NSRect)r
{
  NSRect b = [self bounds], band = [self bandRect];
  NSBezierPath *shape = [self outline], *outside;
  NSGraphicsContext *ctx = [NSGraphicsContext currentContext];
  CromaticaPainter *painter = [(id)[GSTheme theme] painter];
  NSMenu *m = [_cell menu];
  NSInteger n = [m numberOfItems], i;
  NSFont *font = [NSFont menuFontOfSize: 0];
  NSFont *bold = [[NSFontManager sharedFontManager] convertWeight: YES ofFont: font] ?: font;
  NSColor *ink = croSleeveColour(@"croInk", nil);
  BOOL dark = CromaticaIsDark();
  NSColor *paperTop = dark ? [NSColor colorWithCalibratedRed: 0x2D/255.0 green: 0x35/255.0 blue: 0x36/255.0 alpha: 1]
                           : [NSColor colorWithCalibratedRed: 0xFD/255.0 green: 0xFA/255.0 blue: 0xF3/255.0 alpha: 1];
  NSColor *paperBot = dark ? [NSColor colorWithCalibratedRed: 0x26/255.0 green: 0x2D/255.0 blue: 0x2E/255.0 alpha: 1]
                           : [NSColor colorWithCalibratedRed: 0xF4/255.0 green: 0xEE/255.0 blue: 0xE2/255.0 alpha: 1];

  [[NSColor clearColor] set];
  NSRectFillUsingOperation(b, NSCompositeClear);

  [ctx saveGraphicsState];
  [shape addClip];
  [AUTORELEASE([[NSGradient alloc] initWithStartingColor: paperTop endingColor: paperBot])
    drawInRect: b angle: 90];

  /* rows, dropped by _drop while opening */
  [ctx saveGraphicsState];
  {
    NSAffineTransform *t = [NSAffineTransform transform];
    [t translateXBy: 0 yBy: -_drop];
    [t concat];
  }
  for (i = 0; i < n; i++)
    {
      NSMenuItem *it = [m itemAtIndex: i];
      NSRect rr = [self rowRect: i];
      NSDictionary *at;

      if ([it isSeparatorItem])
        {
          [WINK(0.12) set];
          NSRectFill(NSMakeRect(14, NSMidY(rr), _W - 28, 1));
          continue;
        }
      if (i == _current)
        {
          CGFloat ex = _W - 26;
          NSBezierPath *sw = [NSBezierPath bezierPath];
          [sw moveToPoint: NSMakePoint(0, NSMinY(rr))];
          [sw lineToPoint: NSMakePoint(ex - 3, NSMinY(rr))];
          [sw curveToPoint: NSMakePoint(ex, NSMinY(rr) + 3) controlPoint1: NSMakePoint(ex - 1.3, NSMinY(rr)) controlPoint2: NSMakePoint(ex, NSMinY(rr) + 1.3)];
          [sw curveToPoint: NSMakePoint(ex - 22, NSMaxY(rr)) controlPoint1: NSMakePoint(ex, NSMinY(rr) + 18) controlPoint2: NSMakePoint(ex - 10, NSMaxY(rr))];
          [sw lineToPoint: NSMakePoint(0, NSMaxY(rr))];
          [sw closePath];
          [painter paintPlaneFamily: @"petrol" state: (i == _hot ? CromaticaHover : CromaticaNormal)
                             inPath: sw rect: rr flipped: YES];
          at = @{ NSFontAttributeName: bold,
                  NSForegroundColorAttributeName: [painter labelColorForFamily: @"petrol" state: CromaticaNormal] };
        }
      else
        {
          if (i == _hot && [it isEnabled])
            {
              [croSleeveColour(@"croMenuHot", nil) set];
              NSRectFill(rr);
            }
          at = @{ NSFontAttributeName: font,
                  NSForegroundColorAttributeName: [it isEnabled] ? ink : [ink colorWithAlphaComponent: 0.45] };
        }
      [[it title] drawAtPoint: NSMakePoint(30, NSMidY(rr) - [font defaultLineHeightForFont] / 2) withAttributes: at];
    }
  [ctx restoreGraphicsState];

  /* the button band: the control as pressed, over the closed one */
  {
    CGFloat opener = MIN(38, floor(_Wb / 3));
    NSString *title = [[_cell selectedItem] title] ?: @"";
    CGFloat cx = NSMaxX(band) - opener / 2, cy = NSMidY(band), sz = round(0.16 * _H * 2) / 2;
    CGFloat dir = _up ? 1 : -1;     /* open: the chevron points back at the list */
    NSBezierPath *c = [NSBezierPath bezierPath];

    [ctx saveGraphicsState];
    NSRectClip(band);
    [painter paintPlaneFamily: @"ivory" state: CromaticaNormal inPath: [NSBezierPath bezierPathWithRect: band] rect: band flipped: YES];
    NSRectClip(NSMakeRect(NSMaxX(band) - opener, NSMinY(band), opener, _H));
    [painter paintPlaneFamily: @"petrol" state: CromaticaPressed inPath: [NSBezierPath bezierPathWithRect: band] rect: band flipped: YES];
    [ctx restoreGraphicsState];
    [title drawAtPoint: NSMakePoint(14, cy - [font defaultLineHeightForFont] / 2)
        withAttributes: @{ NSFontAttributeName: font, NSForegroundColorAttributeName: ink }];
    [c moveToPoint: NSMakePoint(cx - sz, cy - dir * sz / 2)];
    [c lineToPoint: NSMakePoint(cx, cy + dir * sz / 2)];
    [c lineToPoint: NSMakePoint(cx + sz, cy - dir * sz / 2)];
    [c setLineWidth: 1.7];
    [c setLineCapStyle: NSRoundLineCapStyle];
    [c setLineJoinStyle: NSRoundLineJoinStyle];
    [croSleeveColour(@"croOnColour", nil) setStroke];
    [c stroke];
    /* the junction between band and list, with its shade */
    [WINK(0.14) set];
    NSRectFill(NSMakeRect(0, _up ? NSMinY(band) - 1 : NSMaxY(band), _W, 1));
  }
  [ctx restoreGraphicsState];

  /* clear outside the outline (compositor with alpha), then the border */
  outside = [self outline];
  [outside appendBezierPathWithRect: NSInsetRect(b, -1, -1)];
  [outside setWindingRule: NSEvenOddWindingRule];
  [ctx saveGraphicsState];
  [outside addClip];
  NSRectFillUsingOperation(b, NSCompositeClear);
  [ctx restoreGraphicsState];
  [WINK(CromaticaIsHighContrast() ? 1.0 : 0.16) setStroke];
  [shape setLineWidth: 1];
  [shape stroke];
}
@end

static BOOL
CromaticaSleeveEnabled(void)
{
  return [[NSUserDefaults standardUserDefaults] boolForKey: @"CromaticaSleeve"];
}

/* Runs the sleeve for a press on a pop-up cell; YES when it handled it. */
static BOOL
CromaticaRunSleeve(NSPopUpButtonCell *cell, NSRect frame, NSView *view)
{
  NSMenu *m = [cell menu];
  NSInteger n = [m numberOfItems], i, chosen = -1;
  NSWindow *pw = [view window];
  NSFont *font = [NSFont menuFontOfSize: 0];
  CromaticaSleeveView *v;
  NSPanel *panel;
  NSRect band, screenBand, vis;
  CGFloat listH, wl = 0, W, k;
  BOOL done = NO, up;
  NSTimeInterval animStart = 0, animDur = 0;
  CGFloat animDrop = 0;

  /* the band: the control without the painter's 2 pt shadow */
  band = frame;
  band.size.height -= 2.0;
  if (![view isFlipped])
    band.origin.y += 2.0;
  band = [view convertRect: band toView: nil];
  screenBand = band;
  screenBand.origin = [pw convertBaseToScreen: band.origin];
  /* The window's base and the screen are in pixels, a view in points. */
  k = [pw userSpaceScaleFactor];
  band.size.width /= k;
  band.size.height /= k;

  for (i = 0; i < n; i++)
    wl = MAX(wl, [[[m itemAtIndex: i] title] sizeWithAttributes: @{ NSFontAttributeName: font }].width);
  W = MAX(NSWidth(band), ceil(wl) + 30 + 14 + 26);
  listH = 6 * 2 + 30 * n;
  vis = [[pw screen] visibleFrame];
  W = MIN(W, (NSMaxX(vis) - NSMinX(screenBand)) / k);
  /* SLEEVE-SPEC: below if it fits, else above if that fits, else the
     roomier side, capped (prototype: no scrolling yet) */
  {
    CGFloat below = (NSMinY(screenBand) - NSMinY(vis)) / k, above = (NSMaxY(vis) - NSMaxY(screenBand)) / k;
    up = !(listH <= below) && (listH <= above || above > below);
    listH = MIN(listH, up ? above : below);
  }

  v = AUTORELEASE([[CromaticaSleeveView alloc] initWithFrame: NSMakeRect(0, 0, W, NSHeight(band) + listH)]);
  v->_cell = cell;
  v->_H = NSHeight(band);
  v->_Wb = NSWidth(band);
  v->_W = W;
  v->_row = 30;
  v->_pad = 6;
  v->_up = up;
  v->_hot = -1;
  v->_current = [cell indexOfSelectedItem];

  panel = [[NSClassFromString(@"NSMenuPanel") ?: [NSPanel class] alloc]
              initWithContentRect: NSMakeRect(NSMinX(screenBand),
                                              up ? NSMinY(screenBand) : NSMinY(screenBand) - listH * k,
                                              W, NSHeight(band) + listH)
                        styleMask: NSBorderlessWindowMask
                          backing: NSBackingStoreBuffered
                            defer: NO];
  [panel setReleasedWhenClosed: NO];   /* ours: released after close, below */
  [panel setLevel: NSPopUpMenuWindowLevel];
  [panel setHasShadow: YES];
  [panel setAcceptsMouseMovedEvents: YES];
  [panel setContentView: v];
  if (![CromaticaMotion reduceMotion])
    {
      double scale = [[NSUserDefaults standardUserDefaults] doubleForKey: @"CromaticaMotionScale"];
      animDur = [CromaticaMotion menuOpenDuration] * (scale > 0 ? scale : 1.0);
      animDrop = [CromaticaMotion menuOpenDrop];
      if (animDur > 0)
        {
          v->_drop = up ? -animDrop : animDrop;
          [panel setAlphaValue: 0.0];
        }
    }
  [panel orderFront: nil];
  animStart = [NSDate timeIntervalSinceReferenceDate];
  [panel display];
  croXFlush();

  while (!done)
    {
      NSEvent *e = [NSApp nextEventMatchingMask: NSAnyEventMask
                                      untilDate: animDur > 0
                                                 ? [NSDate dateWithTimeIntervalSinceNow: 1.0 / 60.0]
                                                 : [NSDate distantFuture]
                                         inMode: NSEventTrackingRunLoopMode
                                        dequeue: YES];
      NSEventType t;
      NSPoint p;

      if (animDur > 0)
        {
          double k = ([NSDate timeIntervalSinceReferenceDate] - animStart) / animDur;
          double ease = k >= 1.0 ? 1.0 : 1.0 - pow(1.0 - MAX(k, 0.0), 3.0);
          v->_drop = (up ? -animDrop : animDrop) * (1.0 - ease);
          [v display];
          [panel setAlphaValue: ease];
          if (k >= 1.0)
            animDur = 0;
          croXFlush();
        }
      if (e == nil)
        continue;
      t = [e type];
      if (t == NSMouseMoved || t == NSLeftMouseDragged)
        {
          p = [v convertPoint: croPointInWindow(e, panel) fromView: nil];
          i = [v rowAtPoint: p];
          if (i >= 0 && ([[m itemAtIndex: i] isSeparatorItem] || ![[m itemAtIndex: i] isEnabled]))
            i = -1;
          if (i != v->_hot)
            {
              v->_hot = i;
              [v setNeedsDisplay: YES];
              [v displayIfNeeded];
              croXFlush();
            }
          continue;
        }
      if (t == NSLeftMouseDown || t == NSLeftMouseUp)
        {
          p = [v convertPoint: croPointInWindow(e, panel) fromView: nil];
          i = [v rowAtPoint: p];
          if (t == NSLeftMouseUp && i < 0)
            continue;      /* the release of the opening press */
          if (i >= 0 && ![[m itemAtIndex: i] isSeparatorItem] && [[m itemAtIndex: i] isEnabled])
            chosen = i;
          done = YES;
          continue;
        }
      if (t == NSRightMouseDown)
        {
          done = YES;
          continue;
        }
      if (t == NSKeyDown)
        {
          NSString *ch = [e charactersIgnoringModifiers];
          unichar c = [ch length] ? [ch characterAtIndex: 0] : 0;
          NSInteger k, hot = v->_hot >= 0 ? v->_hot : v->_current;

          if (c == 0x1b)
            done = YES;
          else if (c == NSUpArrowFunctionKey || c == NSDownArrowFunctionKey)
            {
              NSInteger step = c == NSUpArrowFunctionKey ? -1 : 1;
              for (k = 0; k < n; k++)
                {
                  hot = (hot < 0) ? (step > 0 ? 0 : n - 1) : (hot + step + n) % n;
                  if (![[m itemAtIndex: hot] isSeparatorItem] && [[m itemAtIndex: hot] isEnabled])
                    break;
                }
              v->_hot = hot;
              [v setNeedsDisplay: YES];
              [v displayIfNeeded];
              croXFlush();
            }
          else if ((c == '\r' || c == 3 || c == ' ') && hot >= 0)
            {
              chosen = hot;
              done = YES;
            }
          continue;
        }
      if (t == NSAppKitDefined)
        {
          [[e window] sendEvent: e];
          continue;
        }
    }
  [panel orderOut: nil];
  [panel close];
  AUTORELEASE(panel);
  croXFlush();
  if (chosen >= 0)
    [m performActionForItemAtIndex: chosen];
  return YES;
}

static BOOL
croPopUpTrack(id self, SEL _cmd, NSEvent *event, NSRect frame, NSView *view, BOOL untilUp)
{
  CRO_PASS(hPopUpTrack, BOOL (*)(id, SEL, NSEvent *, NSRect, NSView *, BOOL), event, frame, view, untilUp);
  NSPopUpButtonCell *cell = self;
  NSMenuView *mr;
  NSWindow *mw;
  NSPoint start = [event locationInWindow];
  NSEvent *e;

  if (![[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")]
      || [event type] != NSLeftMouseDown || ![cell isEnabled]
      || [[cell menu] numberOfItems] == 0)
    return ((BOOL (*)(id, SEL, NSEvent *, NSRect, NSView *, BOOL))stockPopUpTrack)
      (self, _cmd, event, frame, view, untilUp);

  if (CromaticaSleeveEnabled() && ![cell pullsDown])
    return CromaticaRunSleeve(cell, frame, view);
  mr = [[cell menu] menuRepresentation];
  mw = [mr window];
  [cell attachPopUpWithFrame: frame inView: view];

  /* the press: a drag hands over to the stock tracking, a release leaves
     the list open */
  while (YES)
    {
      e = [NSApp nextEventMatchingMask: NSLeftMouseDraggedMask | NSLeftMouseUpMask
                                        | NSLeftMouseDownMask | NSKeyDownMask
                             untilDate: [NSDate distantFuture]
                                inMode: NSEventTrackingRunLoopMode
                               dequeue: YES];
      if ([e type] == NSLeftMouseUp)
        break;
      if ([e type] == NSLeftMouseDown || [e type] == NSKeyDown)
        {
          /* the release went missing (it does when the list maps under
             the pointer): a press or a key is already the next action,
             so the list is open; without the key here, Escape waited
             for the next click (mail-client, 2026-12-23) */
          if (croDebugMenu())
            NSLog(@"popup: no release; %s", [e type] == NSKeyDown ? "key" : "press");
          [NSApp postEvent: e atStart: YES];
          break;
        }
      if (fabs([e locationInWindow].x - start.x) + fabs([e locationInWindow].y - start.y) >= 4)
        {
          [NSApp postEvent: e atStart: YES];
          [mr mouseDown: croRetarget(event, mw)];
          if ([mw isVisible])
            [cell dismissPopUp];
          return NO;
        }
    }

  /* open: wait for the next press or key */
  if (croDebugMenu())
    NSLog(@"popup: released, staying open");
  while ([mw isVisible])
    {
      e = [NSApp nextEventMatchingMask: NSLeftMouseDownMask | NSRightMouseDownMask
                                        | NSKeyDownMask | NSAppKitDefinedMask
                             untilDate: [NSDate distantFuture]
                                inMode: NSEventTrackingRunLoopMode
                               dequeue: YES];
      if ([e type] == NSAppKitDefined)
        {
          [[e window] sendEvent: e];
          continue;
        }
      if ([e type] == NSKeyDown)
        {
          NSString *ch = [e charactersIgnoringModifiers];
          unichar c = [ch length] ? [ch characterAtIndex: 0] : 0;
          NSInteger n = [[cell menu] numberOfItems], i = [mr highlightedItemIndex];

          if (c == 0x1b)
            break;
          if (c == NSUpArrowFunctionKey || c == NSDownArrowFunctionKey)
            {
              NSInteger step = c == NSUpArrowFunctionKey ? -1 : 1, k;
              for (k = 0; k < n; k++)
                {
                  i = (i < 0) ? (step > 0 ? 0 : n - 1) : (i + step + n) % n;
                  if (![[[cell menu] itemAtIndex: i] isSeparatorItem]
                      && [[[cell menu] itemAtIndex: i] isEnabled])
                    break;
                }
              [mr setHighlightedItemIndex: i];
              continue;
            }
          if ((c == '\r' || c == 3 || c == ' ') && i >= 0)
            {
              [mr setHighlightedItemIndex: -1];
              [cell dismissPopUp];
              [[cell menu] performActionForItemAtIndex: i];
              return YES;
            }
          continue;
        }
      if ([e type] == NSLeftMouseDown
          && NSPointInRect(croPointInWindow(e, mw), [[mw contentView] bounds]))
        {
          if (croDebugMenu())
            NSLog(@"popup: press inside, tracking");
          [mr mouseDown: croRetarget(e, mw)];
          if (croDebugMenu())
            NSLog(@"popup: tracking done, visible=%d", [mw isVisible]);
          break;
        }
      break;   /* a press outside closes the list, and is used up */
    }
  if ([mw isVisible])
    [cell dismissPopUp];
  return YES;
}

/* Menus are popovers for the backend (adwaita's CSD series): a
 * borderless window marked NSUtilityWindowMask gets the popover margin,
 * shadow and GSBackPopoverCornerRadius corners. The backend also types
 * NSMenuPanel windows _POPUP_MENU just before mapping them, which Mutter
 * needs (anything else, it focused them or animated them as dialogs).
 * NSMenuPanel inherits its initialiser, so the theme adds one, which
 * passes straight through while another theme is active. */
static IMP croPanelInit;

static id
croMenuPanelInit(id self, SEL _cmd, NSRect r, NSUInteger style, NSBackingStoreType b, BOOL defer)
{
  if (style == NSBorderlessWindowMask && CromaticaUsesOwnDecorations()
      && [[GSTheme theme] isKindOfClass: NSClassFromString(@"CromaticaTheme")])
    style |= NSUtilityWindowMask;
  return ((id (*)(id, SEL, NSRect, NSUInteger, NSBackingStoreType, BOOL))croPanelInit)(self, _cmd, r, style, b, defer);
}

static void
croMarkMenuPanels(void)
{
  Class menuPanel = NSClassFromString(@"NSMenuPanel");
  SEL sel = @selector(initWithContentRect:styleMask:backing:defer:);
  Method m;

  if (menuPanel == Nil || croPanelInit != NULL)
    return;
  m = class_getInstanceMethod([menuPanel superclass], sel);
  croPanelInit = method_getImplementation(m);
  if (!class_addMethod(menuPanel, sel, (IMP)croMenuPanelInit, method_getTypeEncoding(m)))
    {
      Method own = class_getInstanceMethod(menuPanel, sel);
      croPanelInit = method_getImplementation(own);
      method_setImplementation(own, (IMP)croMenuPanelInit);
    }
}

/* INA-01: buttons, pop-ups and other theme-drawn controls change with
 * the window's active state; libs-gui only redraws the frame, so the
 * contents keep the old look until something else redraws them. */
static id croActiveObservers[4];

static void
croObserveActive(void)
{
  NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
  NSString *names[4] = { NSWindowDidBecomeKeyNotification, NSWindowDidResignKeyNotification,
                         NSWindowDidBecomeMainNotification, NSWindowDidResignMainNotification };
  int i;

  if (croActiveObservers[0] != nil)
    return;
  for (i = 0; i < 4; i++)
    croActiveObservers[i] = RETAIN([nc addObserverForName: names[i] object: nil queue: nil
                                               usingBlock: ^(NSNotification *note) {
        NSWindow *w = [note object];
        if ([w isKindOfClass: [NSWindow class]] && [w contentView] != nil)
          [[w contentView] setNeedsDisplay: YES];
      }]);
}

/* DLG-02: focus moves into a sheet, to its default button. libs-gui
 * gives it to the first key view instead (Cancel in a Cancel | Replace
 * row). Only when the app chose no initial first responder and the sheet
 * holds no editable text, where focus belongs in the field. Runs on
 * NSWindowWillBeginSheetNotification, before the modal session makes the
 * sheet key, so the session keeps this choice. */
static id croSheetObserver;

static BOOL
croHasEditableText(NSView *v)
{
  NSEnumerator *e = [[v subviews] objectEnumerator];
  NSView *s;

  while ((s = [e nextObject]) != nil)
    {
      if ([s isHiddenOrHasHiddenAncestor])
        continue;
      if (([s isKindOfClass: [NSTextField class]] && [(NSTextField *)s isEditable] && [(NSTextField *)s isEnabled])
          || ([s isKindOfClass: [NSTextView class]] && [(NSTextView *)s isEditable] && ![(NSTextView *)s isFieldEditor]))
        return YES;
      if (croHasEditableText(s))
        return YES;
    }
  return NO;
}

/* The control holding cell: a cell's -controlView is set only once it
 * has been drawn, so a sheet not yet shown has none. */
static NSView *
croControlForCell(NSView *v, NSCell *cell)
{
  NSEnumerator *e = [[v subviews] objectEnumerator];
  NSView *s, *found;

  while ((s = [e nextObject]) != nil)
    {
      if ([s isKindOfClass: [NSControl class]] && [(NSControl *)s cell] == cell)
        return s;
      if ((found = croControlForCell(s, cell)) != nil)
        return found;
    }
  return nil;
}

static void
croSheetFocus(NSWindow *sheet)
{
  NSCell *cell = [sheet defaultButtonCell];
  NSView *def = cell ? croControlForCell([sheet contentView], cell) : nil;

  if (sheet == nil || def == nil || [sheet initialFirstResponder] != nil
      || [def window] != sheet || ![def canBecomeKeyView] || croHasEditableText([sheet contentView]))
    return;
  [sheet makeFirstResponder: def];
}

static void
croObserveSheets(void)
{
  if (croSheetObserver != nil)
    return;
  croSheetObserver = RETAIN([[NSNotificationCenter defaultCenter]
    addObserverForName: NSWindowWillBeginSheetNotification object: nil queue: nil
            usingBlock: ^(NSNotification *note) {
        NSWindow *w = [note object];
        if ([w isKindOfClass: [NSWindow class]])
          croSheetFocus([w attachedSheet]);
      }]);
}

static void
croUnobserveSheets(void)
{
  if (croSheetObserver != nil)
    {
      [[NSNotificationCenter defaultCenter] removeObserver: croSheetObserver];
      DESTROY(croSheetObserver);
    }
}

static void
croUnobserveActive(void)
{
  int i;
  for (i = 0; i < 4; i++)
    if (croActiveObservers[i] != nil)
      {
        [[NSNotificationCenter defaultCenter] removeObserver: croActiveObservers[i]];
        DESTROY(croActiveObservers[i]);
      }
}

/* Chain-safe hooks (CromaticaHook.h); the rest of this file's hooks
   move to it in later stages */
static CroHook hWinSendEvent = { "NSWindow", "sendEvent:", (IMP)croWindowSendEvent, &stockWindowSendEvent };
static CroHook hPopUpTrack = { "NSPopUpButtonCell", "trackMouse:inRect:ofView:untilMouseUp:",
                               (IMP)croPopUpTrack, &stockPopUpTrack };
static CroHook hToolbarDraw = { "GSToolbarView", "drawRect:", (IMP)croToolbarDraw, &stockToolbarDraw };
static CroHook hToolbarOpaque = { "GSToolbarView", "isOpaque", (IMP)croToolbarOpaque, &stockToolbarOpaque };

void
CromaticaWindowActivate(void)
{
  {
    static char types[16];
    snprintf(types, sizeof(types), "%s@:@", @encode(BOOL));
    croHook(@selector(setGSThemeTitlebarHeaderView:), (IMP)croSetHeaderView, types,
            &stockHeaderView, &croAddedHeaderView);
  }
  croHook(@selector(headerViewNeedsLayout:), (IMP)croHeaderNeedsLayout, "v@:@",
          &stockHeaderLayout, &croAddedHeaderLayout);
  croObserveActive();
  croObserveSheets();
  croMarkMenuPanels();
  CroHookSet(&hWinSendEvent, YES);
  CroHookSet(&hPopUpTrack, YES);
  CroHookSet(&hToolbarDraw, YES);
  CroHookSet(&hToolbarOpaque, YES);
  /* GSToolbarView inherits -hitTest:; add its own (swapping would change
     NSView's for every view) */
  if (stockToolbarHitTest == NULL)
    {
      Method m = class_getInstanceMethod([NSView class], @selector(hitTest:));
      stockToolbarHitTest = method_getImplementation(m);
      if (!class_addMethod([GSToolbarView class], @selector(hitTest:), (IMP)croToolbarHitTest,
                           method_getTypeEncoding(m)))
        method_setImplementation(class_getInstanceMethod([GSToolbarView class], @selector(hitTest:)),
                                 (IMP)croToolbarHitTest);
    }
}

void
CromaticaWindowDeactivate(void)
{
  croUnobserveActive();
  croUnobserveSheets();
  CroHookSet(&hWinSendEvent, NO);
  CroHookSet(&hPopUpTrack, NO);
  CroHookSet(&hToolbarDraw, NO);
  CroHookSet(&hToolbarOpaque, NO);
  /* the added -hitTest: passes straight through when the theme is off */
  croUnswap([NSWindow class], @selector(setGSThemeTitlebarHeaderView:), &stockHeaderView);
  croUnswap([NSWindow class], @selector(headerViewNeedsLayout:), &stockHeaderLayout);
  /* a hook Cromatica added stays, and says NO under another theme */
}

/* ---- theme side ------------------------------------------------------- */

BOOL
CromaticaUsesOwnDecorations(void)
{
  GSDisplayServer *server = GSCurrentServer();

  return server != nil && [server handlesWindowDecorations] == NO
    && ![[NSUserDefaults standardUserDefaults] boolForKey: @"CromaticaStockWindowChrome"];
}

/* Before the display server exists (the theme's info dictionary is read
 * early), decide from the defaults the backend will read. */
BOOL
CromaticaChromeExpected(void)
{
  NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
  GSDisplayServer *server = GSCurrentServer();

  if ([d boolForKey: @"CromaticaStockWindowChrome"])
    return NO;
  if (server != nil)
    return [server handlesWindowDecorations] == NO;
  return ([d objectForKey: @"GSX11HandlesWindowDecorations"] != nil
          && ![d boolForKey: @"GSX11HandlesWindowDecorations"])
    || ([d objectForKey: @"GSBackHandlesWindowDecorations"] != nil
        && ![d boolForKey: @"GSBackHandlesWindowDecorations"]);
}

Class
CromaticaWindowDecoratorClass(void)
{
  return [CromaticaWindowDecorationView class];
}
