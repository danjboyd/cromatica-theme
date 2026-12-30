/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaFilePanel: the Cromatica Open and Save panels (OPEN-06, DLG-03;
 * concept A, Daniel #12900, built under #13767).
 *
 * The theme answers GSTheme -openPanelClass / -savePanelClass with
 * subclasses of the stock panels. The stock panel stays the engine: its
 * browser, name form, OK and Cancel buttons, delegate calls, file-type
 * filters, return values and key equivalents (Return = OK, Escape =
 * Cancel) are untouched. What changes is the furniture around them:
 *
 *   - the header is the full 60 pt one, its identity plane naming the
 *     action ("Open", "Save") with "in <app>" under it, in the calling
 *     app's family (CromaticaWindow.m, -isFilePanel);
 *   - the header's tool zone holds back/forward and the CMP-09 path bar
 *     (and, in narrow panels, the sidebar button), as an NSToolbar;
 *   - a places sidebar (PLC families) on the left, with what GNOME's
 *     own dialogs list (DLG-04, Daniel #13715): Recent, Home and the user
 *     folders, pinned folders (Ctrl-D pins, right-click unpins), drives
 *     (with eject) and network shares (CromaticaPlaces.m);
 *   - a location field (Ctrl-L, or / or ~ typed in the list) that takes a
 *     path, or a server address (smb://, sftp:// ...) to connect to;
 *   - the browser shows one folder at a time, under a list header that
 *     takes the folder's place family (an ordinary folder keeps the place
 *     it is in: Documents/Reports is olive);
 *   - a preview card for the selected file, in its kind's family (CMP-31);
 *   - Save puts the name first, in a bar under the header;
 *   - the footer: Cancel and the cinnabar verb.
 *
 * Widths (DLG-03): wide >= 836 has sidebar, list and preview; medium
 * 584-835 drops the preview; narrow < 584 puts the sidebar behind the
 * sidebar button, where it slides over the list.
 */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import <objc/runtime.h>
#import "CromaticaPainter.h"
#import "CromaticaWindow.h"
#import "CromaticaPlaces.h"

extern BOOL CromaticaIsHighContrast(void);

@interface GSTheme (CromaticaFilePanelPainter)
- (CromaticaPainter *) painter;
@end

@interface NSObject (CromaticaFilePanelVerb)
- (NSString *) cromaticaFilePanelVerb;
- (void) croShowLocation: (NSString *)typed;
@end

@interface NSSavePanel (CromaticaFilePanelPrivate)
- (void) _getOriginalSize;
- (void) _windowResized: (NSNotification *)n;
- (void) _selectTextInColumn: (int)column;
- (void) _setupForDirectory: (NSString *)path file: (NSString *)filename;
- (void) browserDidScroll: (NSBrowser *)sender;
- (void) browser: (NSBrowser *)b createRowsForColumn: (NSInteger)column inMatrix: (NSMatrix *)m;
- (NSComparisonResult) _compareFilename: (NSString *)n1 with: (NSString *)n2;
- (void) _selectCellName: (NSString *)title;
- (void) controlTextDidChange: (NSNotification *)n;
@end

static const CGFloat CroWideMin = 836, CroMediumMin = 584;
static const CGFloat CroNameBarH = 56, CroListHeadH = 34;

/* Sortable columns (Daniel #14458). The list stays the stock browser, so
 * the panel keeps its selection, filters, return values and keys; after
 * the stock code makes a folder's rows, the theme reorders the cells (by
 * identity, never by index) and each row draws Size, Modified and Kind.
 * Folders stay first in both directions; ties fall back to the stock name
 * order, and descending is the exact reverse of ascending. One sort for
 * every panel in the process; nothing is written to the defaults. */
typedef enum { CroSortName = 0, CroSortSize, CroSortModified, CroSortKind } CroSortKey;
static CroSortKey croSortKey = CroSortName;
static BOOL croSortAscending = YES;
static const CGFloat CroSortBarH = 26;
static const CGFloat CroColGap = 12, CroColChevron = 20, CroColNameMin = 140;
static const CGFloat CroColSizeW = 64, CroColModW = 100, CroColKindW = 84;

/* The row's columns for a row width: Name takes the rest; Kind, then
   Modified, then Size give way as the list narrows. 0 = not shown. */
typedef struct { CGFloat name, size, mod, kind; } CroCols;

static CroCols
croColumns(CGFloat w)
{
  CroCols c = { 0, 0, 0, 0 };
  CGFloat rest = w - CroColChevron;

  if (rest - (CroColSizeW + CroColGap) >= CroColNameMin)
    {
      c.size = CroColSizeW;
      rest -= CroColSizeW + CroColGap;
      if (rest - (CroColModW + CroColGap) >= CroColNameMin)
        {
          c.mod = CroColModW;
          rest -= CroColModW + CroColGap;
          if (rest - (CroColKindW + CroColGap) >= CroColNameMin)
            {
              c.kind = CroColKindW;
              rest -= CroColKindW + CroColGap;
            }
        }
    }
  c.name = rest;
  return c;
}

static id
croIv(id obj, const char *name)
{
  Ivar iv = class_getInstanceVariable(object_getClass(obj), name);
  return iv ? object_getIvar(obj, iv) : nil;
}

static NSColor *
croCol(NSString *key, NSColor *fallback)
{
  return [[[GSTheme theme] colors] colorWithKey: key] ?: fallback;
}

static NSColor *
croInk(CGFloat a)
{
  NSColor *ink = croCol(@"croInk", [NSColor controlTextColor]);
  return [ink colorWithAlphaComponent: a * [ink alphaComponent]];
}

static NSFont *
croFont(BOOL medium, CGFloat size)
{
  return [NSFont fontWithName: medium ? @"CromaticaSans-Medium" : @"CromaticaSans-Regular" size: size]
    ?: (medium ? [NSFont boldSystemFontOfSize: size] : [NSFont systemFontOfSize: size]);
}

static CromaticaPainter *
croPainter(void)
{
  GSTheme *t = [GSTheme theme];
  return [t respondsToSelector: @selector(painter)] ? [t painter] : nil;
}

/* The place a folder is in: its own place family, or the nearest place
 * above it (Documents/Reports is olive); nil outside every place. */
static NSString *
croPlaceOf(NSString *dir, NSString **placePath)
{
  NSString *p = [dir stringByStandardizingPath];

  while ([p length] > 1)
    {
      NSString *f = CromaticaPlaceFamily(p, NULL, NULL);
      if (f != nil)
        {
          if (placePath != NULL)
            *placePath = p;
          return f;
        }
      p = [p stringByDeletingLastPathComponent];
    }
  return nil;
}

/* A 16 pt glyph as an image, for toolbar controls. */
static NSImage *
croGlyphImage(NSString *name)
{
  NSImage *im = [[NSImage alloc] initWithSize: NSMakeSize(16, 16)];

  [im lockFocus];
  CromaticaDrawGlyph(name, NSMakePoint(8, 8), NO, croInk(0.74));
  [im unlockFocus];
  return AUTORELEASE(im);
}

/* The row's selection plane: square on the left, the swept curve on the
 * right (the sidebar selection of Files, CMP-27). */
static NSBezierPath *
croSweptPath(NSRect r, BOOL flipped)
{
  NSBezierPath *p = [NSBezierPath bezierPath];
  CGFloat x0 = NSMinX(r), x1 = NSMaxX(r), sweep = MIN(30, NSWidth(r) / 3);
  CGFloat top = flipped ? NSMinY(r) : NSMaxY(r), bot = flipped ? NSMaxY(r) : NSMinY(r);
  CGFloat mid = (top + bot) / 2;

  [p moveToPoint: NSMakePoint(x0, top)];
  [p lineToPoint: NSMakePoint(x1 - 3, top)];
  [p curveToPoint: NSMakePoint(x1, top + (bot - top) * 0.12)
    controlPoint1: NSMakePoint(x1 - 1.3, top) controlPoint2: NSMakePoint(x1, top + (bot - top) * 0.05)];
  [p curveToPoint: NSMakePoint(x1 - sweep, bot)
    controlPoint1: NSMakePoint(x1, mid + (bot - top) * 0.2) controlPoint2: NSMakePoint(x1 - sweep * 0.45, bot)];
  [p lineToPoint: NSMakePoint(x0, bot)];
  [p closePath];
  return p;
}

static void
croDrawTile(NSString *family, NSString *glyph, NSRect r, BOOL flipped)
{
  CromaticaPainter *pt = croPainter();

  [pt paintFamily: family state: CromaticaNormal inRect: r flipped: flipped pressable: NO];
  CromaticaDrawGlyph(glyph, NSMakePoint(NSMidX(r), NSMidY(r)), flipped,
                     [pt labelColorForFamily: family state: CromaticaNormal] ?: croInk(0.74));
}

/* Is r the stock (hidden) name form, or the field editor editing it? */
static BOOL
croIsHiddenFormFocus(NSWindow *w, NSResponder *r)
{
  NSForm *form = croIv(w, "_form");

  if (form == nil)
    return NO;
  if (r == (NSResponder *)form)
    return YES;
  if ([r isKindOfClass: [NSText class]] && [(NSText *)r isFieldEditor])
    {
      id d = [(NSText *)r delegate];
      return d == form;
    }
  return NO;
}

/* ---- the panel's parts --------------------------------------------------- */

@class CroPanelUI;

@interface CroFlipped : NSView
@end
@implementation CroFlipped
- (BOOL) isFlipped { return YES; }
@end

/* A filled band (the footer and the name bar): chrome with a rule. */
@interface CroBand : NSView
{
@public
  BOOL ruleTop;
}
@end
@implementation CroBand
- (void) drawRect: (NSRect)r
{
  NSRect b = [self bounds];

  [croCol(@"croToolbarBottom", [NSColor windowBackgroundColor]) set];
  NSRectFill(b);
  [croInk(CromaticaIsHighContrast() ? 1.0 : 0.12) set];
  NSRectFill(ruleTop ? NSMakeRect(0, NSMaxY(b) - 1, NSWidth(b), 1) : NSMakeRect(0, 0, NSWidth(b), 1));
}
@end

/* PLC sidebar: the sections of CromaticaPlacesSections (Places, Pinned,
 * Devices, Network). It scrolls when they outgrow the panel. */
@interface CroPlacesView : CroFlipped
{
@public
  CroPanelUI *ui;            /* not retained */
  BOOL drawer;               /* over the list (narrow panels) */
  NSMutableArray *rows;      /* {path, title, family, glyph, kind} or a heading string */
  NSString *selectedPath;
}
- (void) reloadPlaces;
- (CGFloat) contentHeight;
- (NSArray *) rowForPath: (NSString *)dir exact: (BOOL)exact;
@end

/* The list header: the folder's name on its place's plane. */
@interface CroListHead : NSView
{
@public
  NSString *title, *family;
}
@end

/* The list's column headers (sortable columns, #14458): Name, Size,
 * Modified and Kind, over the row's own columns; a click sorts by a
 * column, again reverses; the context menu has every key (the narrow
 * panel shows fewer columns). */
@class CroPanelUI;
@interface CroSortBar : NSView
{
@public
  CroPanelUI *ui;            /* not retained */
}
@end

/* The wide panel's preview card. */
@interface CroPreview : CroFlipped
{
@public
  NSString *path;
}
@end

@interface CroPanelUI : NSObject
{
@public
  NSSavePanel *panel;        /* not retained: the panel owns us */
  BOOL isSave;
  CroPlacesView *places;
  NSScrollView *placesScroll;
  NSTextField *locField;     /* the location field, while it is open */
  CroListHead *head;
  CroSortBar *sortBar;
  CroPreview *preview;
  CroBand *footer, *nameBar;
  NSView *scrim;
  NSToolbar *toolbar;
  NSSegmentedControl *history;
  NSPathControl *pathBar;
  NSSegmentedControl *sideButton;
  NSButton *newFolderButton;
  NSMutableArray *back, *fwd;
  NSString *current;
  BOOL travelling, drawerOpen, laidOut;
  int mode;                  /* 0 wide, 1 medium, 2 narrow */
}
- (id) initWithPanel: (NSSavePanel *)p save: (BOOL)save;
- (void) build;
- (void) layout;
- (void) refresh;
- (void) goTo: (NSString *)dir;
- (void) selectBaseName;
- (void) layoutFooter;
- (void) toggleHidden: (id)sender;
- (void) focusVisibleColumn;
- (void) newFolder: (id)sender;
- (void) showLocation: (NSString *)typed;
- (void) hideLocation;
- (BOOL) locationActive;
- (void) locationEntered;
- (void) pinCurrent;
- (void) unpinPath: (NSString *)p;
- (void) ejectPath: (NSString *)p;
- (void) openRecent: (NSString *)file;
- (void) layoutPlaces;
- (NSBrowser *) browser;
- (void) sortMatrix: (NSMatrix *)m column: (NSInteger)col;
- (void) sortBy: (CroSortKey)key;
@end

@implementation CroPlacesView
/* accessibility (informal protocol: libs-gui has no screen-reader bridge
   yet, so these are unexercised; they name what the view is) */
- (BOOL) isAccessibilityElement { return YES; }
- (NSString *) accessibilityRole { return NSAccessibilityListRole; }
- (NSString *) accessibilityLabel { return @"Places"; }

- (void) dealloc
{
  RELEASE(rows);
  RELEASE(selectedPath);
  [super dealloc];
}

- (void) reloadPlaces
{
  ASSIGN(rows, [NSMutableArray array]);
  for (NSArray *sec in CromaticaPlacesSections())
    {
      [rows addObject: [sec objectAtIndex: 0]];
      [rows addObjectsFromArray: [sec objectAtIndex: 1]];
    }
  [self setNeedsDisplay: YES];
}

- (CGFloat) rowY: (NSUInteger)i
{
  CGFloat y = 8;
  NSUInteger k;

  for (k = 0; k < i; k++)
    y += [[rows objectAtIndex: k] isKindOfClass: [NSString class]] ? (k == 0 ? 28 : 44) : 36;
  return y;
}

- (CGFloat) contentHeight
{
  return [self rowY: [rows count]] + 8;
}

/* The row a folder belongs to: its own (exact), or the deepest row above
   it (Documents/Reports is in Documents, a share's subfolder in the
   share); the file system's root last. */
- (NSArray *) rowForPath: (NSString *)dir exact: (BOOL)exact
{
  NSArray *best = nil;
  NSUInteger bestLen = 0;

  for (id row in rows)
    {
      NSString *p, *kind;
      if (![row isKindOfClass: [NSArray class]])
        continue;
      p = [row objectAtIndex: 0];
      kind = [row objectAtIndex: 4];
      if ([p length] == 0 || [kind isEqualToString: @"recent"])
        continue;
      if ([dir isEqualToString: p])
        return row;
      if (!exact && [p length] > bestLen
          && ([p isEqualToString: @"/"] || [dir hasPrefix: [p stringByAppendingString: @"/"]]))
        {
          best = row;
          bestLen = [p length];
        }
    }
  return best;
}

- (BOOL) canEject: (NSArray *)row
{
  NSString *kind = [row objectAtIndex: 4];
  return ([kind isEqualToString: @"device"] || [kind isEqualToString: @"network"])
    && ![[row objectAtIndex: 0] isEqualToString: @"/"];
}

- (NSRect) ejectRect: (CGFloat)y
{
  return NSMakeRect(NSWidth([self bounds]) - 10 - 32, y + 4, 28, 28);
}

- (void) drawRect: (NSRect)dirty
{
  NSRect b = [self bounds];
  NSDictionary *hA = @{ NSFontAttributeName: croFont(YES, 15), NSForegroundColorAttributeName: croInk(0.72) };
  NSUInteger i;

  [croCol(@"croSidebar", [NSColor controlBackgroundColor]) set];
  NSRectFill(b);
  if (drawer)
    {
      /* over the list: its edge is a shade, not a hairline (GNUstep can't
         composite a soft shadow over a sibling that redraws itself) */
      NSGradient *g = AUTORELEASE([[NSGradient alloc] initWithStartingColor: [croInk(1.0) colorWithAlphaComponent: 0]
                                                                endingColor: [croInk(1.0) colorWithAlphaComponent: 0.10]]);
      [g drawInRect: NSMakeRect(NSMaxX(b) - 8, 0, 8, NSHeight(b)) angle: 0];
    }
  [croInk(CromaticaIsHighContrast() ? 1.0 : (drawer ? 0.22 : 0.10)) set];
  NSRectFill(NSMakeRect(NSMaxX(b) - 1, 0, 1, NSHeight(b)));
  for (i = 0; i < [rows count]; i++)
    {
      id row = [rows objectAtIndex: i];
      CGFloat y = [self rowY: i];

      if (y > NSMaxY(dirty) || y + 44 < NSMinY(dirty))
        continue;
      if ([row isKindOfClass: [NSString class]])
        {
          CGFloat hy = y + (i == 0 ? 4 : 20);
          [row drawAtPoint: NSMakePoint(16, hy) withAttributes: hA];
          continue;
        }
      {
        NSString *path = [row objectAtIndex: 0], *title = [row objectAtIndex: 1];
        NSString *fam = [row objectAtIndex: 2], *glyph = [row objectAtIndex: 3];
        BOOL sel = selectedPath != nil && [path length] && [path isEqualToString: selectedPath];
        BOOL eject = [self canEject: row];
        NSRect rr = NSMakeRect(0, y, NSWidth(b) - 10, 36);
        NSRect tile = NSMakeRect(14, y + 7, 22, 22);
        NSColor *tc = croInk(1.0);
        CGFloat maxW = NSWidth(rr) - 46 - (eject ? 38 : 8);
        NSDictionary *ta;

        if (sel)
          {
            NSString *pf = [fam isEqualToString: @"ivory"] ? @"petrol" : fam;
            [croPainter() paintPlaneFamily: pf state: CromaticaNormal
                                    inPath: croSweptPath(rr, YES) rect: rr flipped: YES];
            tc = [croPainter() labelColorForFamily: pf state: CromaticaNormal] ?: tc;
          }
        croDrawTile(fam, glyph, tile, YES);
        ta = @{ NSFontAttributeName: croFont(sel, 16), NSForegroundColorAttributeName: tc };
        /* long share names end in an ellipsis rather than run under the
           eject button */
        if ([title sizeWithAttributes: ta].width > maxW)
          {
            NSString *t = title;
            while ([t length] > 1 && [[t stringByAppendingString: @"\u2026"] sizeWithAttributes: ta].width > maxW)
              t = [t substringToIndex: [t length] - 1];
            title = [t stringByAppendingString: @"\u2026"];
          }
        [title drawAtPoint: NSMakePoint(46, y + 8) withAttributes: ta];
        if (eject)
          {
            NSRect er = [self ejectRect: y];
            CromaticaDrawGlyph(@"eject", NSMakePoint(NSMidX(er), NSMidY(er)), YES,
                               [tc colorWithAlphaComponent: sel ? 1.0 : 0.72]);
          }
      }
    }
}

- (NSArray *) rowAt: (NSPoint)p y: (CGFloat *)yOut
{
  NSUInteger i;

  for (i = 0; i < [rows count]; i++)
    {
      id row = [rows objectAtIndex: i];
      CGFloat y = [self rowY: i];

      if (![row isKindOfClass: [NSArray class]])
        continue;
      if (p.y >= y && p.y < y + 36)
        {
          if (yOut != NULL)
            *yOut = y;
          return row;
        }
    }
  return nil;
}

- (void) recentChosen: (id)item
{
  [ui openRecent: [item representedObject]];
}

- (void) unpinChosen: (id)item
{
  [ui unpinPath: [item representedObject]];
}

- (void) pinChosen: (id)item
{
  if (CromaticaPinFolder([item representedObject]))
    {
      [self reloadPlaces];
      [ui layoutPlaces];
    }
  else
    NSBeep();
}

- (void) ejectChosen: (id)item
{
  [ui ejectPath: [item representedObject]];
}

/* Recent: a menu of the latest files; choosing one opens its folder with
   the file selected. */
- (void) showRecentAt: (NSPoint)p event: (NSEvent *)e
{
  NSMenu *m = AUTORELEASE([[NSMenu alloc] initWithTitle: @"Recent"]);
  NSString *home = [NSHomeDirectory() stringByStandardizingPath];

  for (NSString *f in CromaticaRecentFiles(12))
    {
      NSString *dir = [f stringByDeletingLastPathComponent];
      NSString *where = [dir hasPrefix: home] ? [@"~" stringByAppendingString: [dir substringFromIndex: [home length]]] : dir;
      NSString *title = [NSString stringWithFormat: @"%@ \u2014 %@", [f lastPathComponent], where];
      NSMenuItem *it = AUTORELEASE([[NSMenuItem alloc] initWithTitle: title
                                                              action: @selector(recentChosen:) keyEquivalent: @""]);
      [it setTarget: self];
      [it setRepresentedObject: f];
      [m addItem: it];
    }
  if ([m numberOfItems] == 0)
    {
      NSBeep();
      return;
    }
  [NSMenu popUpContextMenu: m withEvent: e forView: self];
}

- (void) mouseDown: (NSEvent *)e
{
  NSPoint p = [self convertPoint: [e locationInWindow] fromView: nil];
  CGFloat y = 0;
  NSArray *row = [self rowAt: p y: &y];
  NSString *kind = [row objectAtIndex: 4];

  if (row == nil)
    return;
  if ([e modifierFlags] & NSControlKeyMask)
    {
      [self rightMouseDown: e];
      return;
    }
  if ([kind isEqualToString: @"recent"])
    {
      [self showRecentAt: p event: e];
      return;
    }
  if ([self canEject: row] && NSPointInRect(p, [self ejectRect: y]))
    {
      [ui ejectPath: [row objectAtIndex: 0]];
      return;
    }
  [ui goTo: [row objectAtIndex: 0]];
}

/* Right-click: Remove from Pinned on a pin, Eject on a drive or share. */
- (void) rightMouseDown: (NSEvent *)e
{
  NSPoint p = [self convertPoint: [e locationInWindow] fromView: nil];
  NSArray *row = [self rowAt: p y: NULL];
  NSString *kind = [row objectAtIndex: 4];
  NSMenu *m = AUTORELEASE([[NSMenu alloc] initWithTitle: @"Place"]);
  NSMenuItem *it = nil;

  if ([kind isEqualToString: @"pin"])
    it = AUTORELEASE([[NSMenuItem alloc] initWithTitle: @"Remove from Pinned"
                                                action: @selector(unpinChosen:) keyEquivalent: @""]);
  else if (row != nil && [self canEject: row])
    it = AUTORELEASE([[NSMenuItem alloc] initWithTitle: [kind isEqualToString: @"network"] ? @"Disconnect" : @"Eject"
                                                action: @selector(ejectChosen:) keyEquivalent: @""]);
  if (it == nil)
    return;
  [it setTarget: self];
  [it setRepresentedObject: [row objectAtIndex: 0]];
  [m addItem: it];
  [NSMenu popUpContextMenu: m withEvent: e forView: self];
}

@end

@implementation CroListHead
/* accessibility (informal protocol: libs-gui has no screen-reader bridge
   yet, so these are unexercised; they name what the view is) */
- (BOOL) isAccessibilityElement { return YES; }
- (NSString *) accessibilityRole { return NSAccessibilityStaticTextRole; }
- (NSString *) accessibilityLabel { return [NSString stringWithFormat: @"Folder %@", title ?: @""]; }

- (void) dealloc
{
  RELEASE(title);
  RELEASE(family);
  [super dealloc];
}

- (void) drawRect: (NSRect)dirty
{
  NSRect b = [self bounds];
  NSString *f = family ?: @"ivory";
  NSColor *lc = [croPainter() labelColorForFamily: f state: CromaticaNormal] ?: croInk(1.0);
  NSFont *font = croFont(YES, 16);

  [croPainter() paintPlaneFamily: f state: CromaticaNormal
                          inPath: [NSBezierPath bezierPathWithRect: b] rect: b flipped: NO];
  [(title ?: @"") drawAtPoint: NSMakePoint(12, floor((NSHeight(b) - ([font ascender] - [font descender])) / 2))
               withAttributes: @{ NSFontAttributeName: font, NSForegroundColorAttributeName: lc }];
}

@end

@implementation CroPreview
/* accessibility (informal protocol: libs-gui has no screen-reader bridge
   yet, so these are unexercised; they name what the view is) */
- (BOOL) isAccessibilityElement { return YES; }
- (NSString *) accessibilityRole { return NSAccessibilityGroupRole; }
- (NSString *) accessibilityLabel { return @"Preview"; }

- (void) dealloc
{
  RELEASE(path);
  [super dealloc];
}

- (void) drawRect: (NSRect)dirty
{
  NSRect b = [self bounds], card, plane, icon;
  NSFileManager *fm = [NSFileManager defaultManager];
  NSDictionary *at;
  BOOL dir = NO;
  NSString *ext, *fam, *kind, *size = nil, *mod = nil;
  NSDictionary *lab = @{ NSFontAttributeName: croFont(NO, 14.5), NSForegroundColorAttributeName: croInk(0.72) };
  NSDictionary *val = @{ NSFontAttributeName: croFont(NO, 14.5), NSForegroundColorAttributeName: croInk(1.0) };
  NSImage *im;
  CGFloat y;

  [croCol(@"croCanvas", [NSColor windowBackgroundColor]) set];
  NSRectFill(b);
  [croInk(CromaticaIsHighContrast() ? 1.0 : 0.10) set];
  NSRectFill(NSMakeRect(0, 0, 1, NSHeight(b)));
  if (path == nil || ![fm fileExistsAtPath: path isDirectory: &dir])
    return;
  at = [fm fileAttributesAtPath: path traverseLink: YES];
  ext = [path pathExtension];
  fam = dir ? (croPlaceOf(path, NULL) ?: @"ivory") : (CromaticaKindFamily(ext) ?: @"ivory");
  kind = dir ? @"Folder" : ([ext length] ? [NSString stringWithFormat: @"%@ file", [ext uppercaseString]] : @"Document");
  if (!dir)
    {
      unsigned long long n = [at fileSize];
      size = n < 1000 ? [NSString stringWithFormat: @"%llu bytes", n]
        : n < 1000000 ? [NSString stringWithFormat: @"%.0f kB", n / 1000.0]
        : [NSString stringWithFormat: @"%.1f MB", n / 1000000.0];
    }
  if ([at fileModificationDate] != nil)
    mod = [[at fileModificationDate] descriptionWithCalendarFormat: @"%b %e, %H:%M" timeZone: nil locale: nil];

  card = NSMakeRect(14, 14, NSWidth(b) - 28, 0);
  y = 14;
  /* the card */
  card.size.height = 44 + 140 + 16 + 3 * 22 + 16;
  [croCol(@"croContent", [NSColor whiteColor]) set];
  [[NSBezierPath bezierPathWithRoundedRect: card xRadius: 5 yRadius: 5] fill];
  [croInk(0.12) set];
  [[NSBezierPath bezierPathWithRoundedRect: NSInsetRect(card, 0.5, 0.5) xRadius: 5 yRadius: 5] stroke];
  /* its title plane, in the kind's family */
  plane = NSMakeRect(NSMinX(card), y, NSWidth(card), 44);
  {
    NSFont *tf = croFont(YES, 18);
    NSColor *lc = [croPainter() labelColorForFamily: fam state: CromaticaNormal] ?: croInk(1.0);
    NSRect pr = plane;
    NSString *name = [path lastPathComponent];
    NSDictionary *ta = @{ NSFontAttributeName: tf, NSForegroundColorAttributeName: lc };
    CGFloat tw = MIN([name sizeWithAttributes: ta].width, NSWidth(card) - 70);

    pr.size.width = MIN(NSWidth(card), tw + 24 + 40);
    [croPainter() paintPlaneFamily: fam state: CromaticaNormal inPath: croSweptPath(pr, YES) rect: pr flipped: YES];
    [name drawInRect: NSMakeRect(NSMinX(pr) + 14, y + 10, tw + 2, 26) withAttributes: ta];
  }
  y += 44 + 12;
  icon = NSMakeRect(NSMidX(card) - 64, y, 128, 128);
  im = [[NSWorkspace sharedWorkspace] iconForFile: path];
  [im drawInRect: icon fromRect: NSZeroRect operation: NSCompositeSourceOver fraction: 1.0
  respectFlipped: YES hints: nil];
  y += 128 + 16;
  {
    NSArray *rowsA = @[@[@"Kind", kind], @[@"Size", size ?: @"—"], @[@"Modified", mod ?: @"—"]];
    for (NSArray *r in rowsA)
      {
        [[r objectAtIndex: 0] drawAtPoint: NSMakePoint(NSMinX(card) + 14, y) withAttributes: lab];
        [[r objectAtIndex: 1] drawAtPoint: NSMakePoint(NSMinX(card) + 88, y) withAttributes: val];
        y += 22;
      }
  }
}

@end

/* The list's rows: CMP-26 rows, 16 pt text on 32 pt rows (the stock
 * browser cell keeps its images, leaf state and editing). */
@interface CroPanelBrowserCell : NSBrowserCell
{
@public
  /* the sort keys and column text, read once per cell (croLoad:) */
  NSString *croKind;
  NSDate *croMod;
  long long croSize;          /* -1: a folder, or unknown */
  BOOL croLoaded;
}
- (void) croLoad: (NSString *)path;
@end

static NSString *
croFit(NSString *s, NSDictionary *a, CGFloat maxW)
{
  NSString *t = s;

  if ([s sizeWithAttributes: a].width <= maxW)
    return s;
  while ([t length] > 1 && [[t stringByAppendingString: @"\u2026"] sizeWithAttributes: a].width > maxW)
    t = [t substringToIndex: [t length] - 1];
  return [t stringByAppendingString: @"\u2026"];
}

static NSString *
croSizeText(long long n)
{
  if (n < 0)
    return @"\u2014";
  if (n < 1000)
    return [NSString stringWithFormat: @"%lld bytes", n];
  if (n < 1000000)
    return [NSString stringWithFormat: @"%.0f kB", n / 1000.0];
  if (n < 1000000000)
    return [NSString stringWithFormat: @"%.1f MB", n / 1000000.0];
  return [NSString stringWithFormat: @"%.1f GB", n / 1000000000.0];
}

/* today: the time; this year: the day; before: the day and year */
static NSString *
croDateText(NSDate *d)
{
  NSCalendarDate *cd, *now = [NSCalendarDate calendarDate];

  if (d == nil)
    return @"\u2014";
  cd = [d dateWithCalendarFormat: nil timeZone: nil];
  if ([cd yearOfCommonEra] == [now yearOfCommonEra] && [cd dayOfYear] == [now dayOfYear])
    return [cd descriptionWithCalendarFormat: @"%H:%M"];
  if ([cd yearOfCommonEra] == [now yearOfCommonEra])
    return [cd descriptionWithCalendarFormat: @"%b %e"];
  return [cd descriptionWithCalendarFormat: @"%b %e, %Y"];
}

@implementation CroPanelBrowserCell
- (id) initTextCell: (NSString *)s
{
  if ((self = [super initTextCell: s]) != nil)
    [self setFont: croFont(NO, 16)];
  return self;
}
- (id) initImageCell: (NSImage *)i
{
  if ((self = [super initImageCell: i]) != nil)
    [self setFont: croFont(NO, 16)];
  return self;
}
- (id) copyWithZone: (NSZone *)z
{
  CroPanelBrowserCell *c = [super copyWithZone: z];

  RETAIN(c->croKind);
  RETAIN(c->croMod);
  return c;
}
- (void) dealloc
{
  RELEASE(croKind);
  RELEASE(croMod);
  [super dealloc];
}
- (NSSize) cellSize
{
  NSSize s = [super cellSize];
  s.height = MAX(s.height, 32);
  return s;
}
- (void) croLoad: (NSString *)path
{
  NSDictionary *at = [[NSFileManager defaultManager] fileAttributesAtPath: path traverseLink: YES];
  BOOL dir = ![self isLeaf];
  NSString *ext = [path pathExtension];

  croSize = (dir || at == nil) ? -1 : (long long)[at fileSize];
  ASSIGN(croMod, [at fileModificationDate]);
  ASSIGN(croKind, dir ? @"Folder"
         : ([ext length] ? [NSString stringWithFormat: @"%@ file", [ext uppercaseString]] : @"Document"));
  croLoaded = YES;
}
/* Name through the theme's browser drawing (CMP-28), on the name column
   only; the other columns, and the folder chevron at the row's end. */
- (void) drawInteriorWithFrame: (NSRect)f inView: (NSView *)v
{
  CroCols c = croColumns(NSWidth(f));
  BOOL leaf = [self isLeaf], sel = [self isHighlighted] || [self state];
  BOOL focused = [[v window] firstResponder] == v;
  NSRect nr = f;
  NSDictionary *a;
  NSFont *font;
  CGFloat x, h;

  if (!croLoaded || c.size == 0)
    {
      [super drawInteriorWithFrame: f inView: v];
      return;
    }
  if (sel)
    [(focused ? [NSColor selectedControlColor] : [NSColor secondarySelectedControlColor]) setFill];
  else
    [croCol(@"croContent", [NSColor controlBackgroundColor]) setFill];
  NSRectFill(f);
  nr.size.width = c.name;
  [self setLeaf: YES];          /* no chevron at the name column's end */
  [super drawInteriorWithFrame: nr inView: v];
  [self setLeaf: leaf];
  if (!leaf)
    {
      CGFloat cx = NSMaxX(f) - 10, cy = NSMidY(f);
      NSBezierPath *p = [NSBezierPath bezierPath];

      [p moveToPoint: NSMakePoint(cx - 2.5, cy - 5)];
      [p lineToPoint: NSMakePoint(cx + 2.5, cy)];
      [p lineToPoint: NSMakePoint(cx - 2.5, cy + 5)];
      [p setLineWidth: 1.6];
      [p setLineCapStyle: NSRoundLineCapStyle];
      [p setLineJoinStyle: NSRoundLineJoinStyle];
      [croInk(sel ? 0.8 : 0.6) setStroke];
      [p stroke];
    }
  font = croFont(NO, 13.5);
  a = @{ NSFontAttributeName: font, NSForegroundColorAttributeName: croInk(sel ? 0.86 : 0.72) };
  h = ceil([font ascender] - [font descender]) + 2;
  x = NSMinX(f) + c.name + CroColGap;
  {
    NSString *s = croSizeText(croSize);
    CGFloat w = [s sizeWithAttributes: a].width;
    [croFit(s, a, c.size) drawInRect: NSMakeRect(x + MAX(0, c.size - w), NSMidY(f) - h / 2, MIN(w, c.size) + 1, h)
                      withAttributes: a];
    x += c.size + CroColGap;
  }
  if (c.mod > 0)
    {
      [croFit(croDateText(croMod), a, c.mod) drawInRect: NSMakeRect(x, NSMidY(f) - h / 2, c.mod, h) withAttributes: a];
      x += c.mod + CroColGap;
    }
  if (c.kind > 0)
    [croFit(croKind ?: @"", a, c.kind) drawInRect: NSMakeRect(x, NSMidY(f) - h / 2, c.kind, h) withAttributes: a];
}
@end

/* The list's matrix: type-to-select. The stock browser's type select
 * needs a row already selected and matches case-sensitively, so "r" never
 * finds "Reading list.txt"; here letters typed within a second of each
 * other build a prefix, matched without case, from the current row on,
 * and the first match is selected as a click would (preview, verb). */
@interface CroPanelMatrix : NSMatrix
{
  NSMutableString *typed;
  NSTimeInterval typedAt;
}
@end
@implementation CroPanelMatrix
- (void) dealloc
{
  RELEASE(typed);
  [super dealloc];
}
/* An empty folder's matrix has no rows, but keeps a frame and filled it
 * with its background colour: a tan band at the top of the list (mail-
 * client, #14251). Nothing to draw: the list's own colour shows. */
- (void) drawRect: (NSRect)r
{
  if ([self numberOfRows] == 0)
    return;
  [super drawRect: r];
}
- (BOOL) isOpaque
{
  return [self numberOfRows] > 0 && [super isOpaque];
}
- (NSBrowser *) croBrowser
{
  NSView *v = [self superview];
  while (v != nil && ![v isKindOfClass: [NSBrowser class]])
    v = [v superview];
  return (NSBrowser *)v;
}
- (void) keyDown: (NSEvent *)e
{
  NSString *c = [e characters];
  NSUInteger mods = [e modifierFlags];
  unichar ch = [c length] ? [c characterAtIndex: 0] : 0;
  NSBrowser *b = [self croBrowser];
  NSInteger n = [self numberOfRows], start, i, col;

  if (b == nil || [c length] == 0 || ch < 0x21 || ch >= 0xF700
      || (mods & (NSCommandKeyMask | NSControlKeyMask | NSAlternateKeyMask)))
    {
      [super keyDown: e];
      return;
    }
  if (typed == nil)
    typed = [NSMutableString new];
  if ([e timestamp] - typedAt > 1.0)
    [typed setString: @""];
  /* GNOME: / or ~ starts a location */
  if ([typed length] == 0 && (ch == '/' || ch == '~')
      && [[self window] respondsToSelector: @selector(croShowLocation:)])
    {
      [(id)[self window] croShowLocation: c];
      return;
    }
  typedAt = [e timestamp];
  [typed appendString: c];
  col = [b columnOfMatrix: self];
  start = MAX([self selectedRow], 0);
  /* a fresh letter moves on from the current row; a longer prefix may
     still match it */
  if ([typed length] == 1 && [self selectedRow] >= 0)
    start = [self selectedRow] + 1;
  for (i = 0; i < n; i++)
    {
      NSInteger r = (start + i) % n;
      NSString *sv = [[b loadedCellAtRow: r column: col] stringValue];
      if ([sv length] && [sv rangeOfString: typed
                                    options: NSCaseInsensitiveSearch | NSAnchoredSearch].location == 0)
        {
          [self deselectAllCells];
          [b selectRow: r inColumn: col];
          [self scrollCellToVisibleAtRow: r column: 0];
          [self performClick: b];
          return;
        }
    }
  NSBeep();
}
@end

/* ---- the controller ------------------------------------------------------ */

@implementation CroPanelUI

- (id) initWithPanel: (NSSavePanel *)p save: (BOOL)save
{
  if ((self = [super init]) != nil)
    {
      panel = p;
      isSave = save;
      back = [NSMutableArray new];
      fwd = [NSMutableArray new];
      mode = -1;
    }
  return self;
}

- (void) dealloc
{
  [[NSNotificationCenter defaultCenter] removeObserver: self];
  RELEASE(back);
  RELEASE(fwd);
  RELEASE(current);
  RELEASE(toolbar);
  RELEASE(history);
  RELEASE(pathBar);
  RELEASE(sideButton);
  RELEASE(newFolderButton);
  RELEASE(placesScroll);
  RELEASE(locField);
  [super dealloc];
}

/* ---- toolbar ---- */

- (NSArray *) itemIdentifiers
{
  return mode == 2 ? @[@"cro.sidebar", @"cro.history", @"cro.path"]
                   : @[@"cro.history", @"cro.path"];
}

- (NSArray *) toolbarDefaultItemIdentifiers: (NSToolbar *)tb { return [self itemIdentifiers]; }
- (NSArray *) toolbarAllowedItemIdentifiers: (NSToolbar *)tb { return @[@"cro.sidebar", @"cro.history", @"cro.path"]; }

- (NSToolbarItem *) toolbar: (NSToolbar *)tb itemForItemIdentifier: (NSString *)ident
  willBeInsertedIntoToolbar: (BOOL)flag
{
  NSToolbarItem *it = AUTORELEASE([[NSToolbarItem alloc] initWithItemIdentifier: ident]);
  NSView *v = nil;

  if ([ident isEqualToString: @"cro.sidebar"])
    {
      v = sideButton;
      [it setLabel: @"Places"];
    }
  else if ([ident isEqualToString: @"cro.history"])
    {
      v = history;
      [it setLabel: @"Back and forward"];
    }
  else if ([ident isEqualToString: @"cro.path"])
    {
      v = pathBar;
      [it setLabel: @"Location"];
      [it setMinSize: NSMakeSize(120, 34)];
      [it setMaxSize: NSMakeSize(560, 34)];
      [it setView: v];
      return it;
    }
  [it setView: v];
  [it setMinSize: [v frame].size];
  [it setMaxSize: [v frame].size];
  return it;
}

- (void) build
{
  NSView *top = croIv(panel, "_topView");
  NSView *bottom = croIv(panel, "_bottomView");
  NSBrowser *browser = croIv(panel, "_browser");
  NSForm *form = croIv(panel, "_form");

  /* the stock furniture: title, icon and groove are the header's job
     now; Home and the mount buttons give way to the places */
  for (NSView *v in [[top subviews] copy])
    if (v != browser)
      [v setHidden: YES];
  for (NSView *v in [[bottom subviews] copy])
    {
      NSInteger tag = [v tag];
      if (tag == NSFileHandlingPanelHomeButton || tag == NSFileHandlingPanelDiskButton
          || tag == NSFileHandlingPanelDiskEjectButton)
        [v setHidden: YES];
    }

  [browser setCellClass: [CroPanelBrowserCell class]];
  [browser setMatrixClass: [CroPanelMatrix class]];
  [browser setTitled: NO];
  [browser setHasHorizontalScroller: NO];
  [browser setMaxVisibleColumns: 1];

  places = AUTORELEASE([[CroPlacesView alloc] initWithFrame: NSMakeRect(0, 0, 200, 100)]);
  places->ui = self;
  [places reloadPlaces];
  placesScroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 200, 100)];
  [placesScroll setBorderType: NSNoBorder];
  [placesScroll setHasVerticalScroller: YES];
  [placesScroll setHasHorizontalScroller: NO];
  [placesScroll setDrawsBackground: NO];
  [placesScroll setDocumentView: places];
  [top addSubview: placesScroll];
  head = AUTORELEASE([[CroListHead alloc] initWithFrame: NSMakeRect(0, 0, 100, CroListHeadH)]);
  [top addSubview: head];
  sortBar = AUTORELEASE([[CroSortBar alloc] initWithFrame: NSMakeRect(0, 0, 100, CroSortBarH)]);
  sortBar->ui = self;
  [top addSubview: sortBar];
  preview = AUTORELEASE([[CroPreview alloc] initWithFrame: NSMakeRect(0, 0, 268, 100)]);
  [top addSubview: preview];
  footer = AUTORELEASE([[CroBand alloc] initWithFrame: [bottom bounds]]);
  footer->ruleTop = YES;
  [footer setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  [bottom addSubview: footer positioned: NSWindowBelow relativeTo: nil];
  if (isSave)
    {
      nameBar = AUTORELEASE([[CroBand alloc] initWithFrame: NSMakeRect(0, 0, 100, CroNameBarH)]);
      [top addSubview: nameBar];
      /* the bottom view holds the stock panel's only reference */
      RETAIN(form);
      [form removeFromSuperview];
      [nameBar addSubview: form];
      RELEASE(form);
    }
  else
    {
      /* Open has no name field (concept A); the form stays alive, hidden,
         so the stock OK logic that reads it still works */
      [form setHidden: YES];
      [panel setInitialFirstResponder: browser];
    }

  history = [[NSSegmentedControl alloc] initWithFrame: NSMakeRect(0, 0, 84, 34)];
  [history setSegmentCount: 2];
  [history setImage: croGlyphImage(@"back") forSegment: 0];
  [history setImage: croGlyphImage(@"forward") forSegment: 1];
  [history setWidth: 40 forSegment: 0];
  [history setWidth: 40 forSegment: 1];
  [[history cell] setTrackingMode: NSSegmentSwitchTrackingMomentary];
  [history setTarget: self];
  [history setAction: @selector(historyClicked:)];
  [history setToolTip: @"Back and forward"];
  pathBar = [[NSPathControl alloc] initWithFrame: NSMakeRect(0, 0, 300, 34)];
  [pathBar setPathStyle: NSPathStyleStandard];
  [pathBar setTarget: self];
  [pathBar setAction: @selector(pathClicked:)];
  sideButton = [[NSSegmentedControl alloc] initWithFrame: NSMakeRect(0, 0, 44, 34)];
  [sideButton setSegmentCount: 1];
  [sideButton setImage: croGlyphImage(@"sidebar") forSegment: 0];
  [sideButton setWidth: 44 forSegment: 0];
  [[sideButton cell] setTrackingMode: NSSegmentSwitchTrackingSelectAny];
  [sideButton setTarget: self];
  [sideButton setAction: @selector(sidebarClicked:)];
  [sideButton setToolTip: @"Places"];

  if (isSave)
    {
      /* New folder (Save only: a folder to save into); Cmd-Shift-N too */
      newFolderButton = [[NSButton alloc] initWithFrame: NSMakeRect(0, 0, 120, 34)];
      [newFolderButton setTitle: @"New folder"];
      [newFolderButton setTag: -1];   /* Cancel's tag is 0 */
      [newFolderButton setBezelStyle: NSRoundedBezelStyle];
      [newFolderButton setTarget: self];
      [newFolderButton setAction: @selector(newFolder:)];
      [newFolderButton setToolTip: @"New folder (Shift-Cmd-N)"];
      [bottom addSubview: newFolderButton];
    }

  [self setMode: 0];
  /* the footer's buttons are drawn in the inactive state until the panel
     is key (the primary's label is ink then); redraw them when it turns */
  [[NSNotificationCenter defaultCenter] addObserver: self selector: @selector(keyChanged:)
                                               name: NSWindowDidBecomeKeyNotification object: panel];
  [[NSNotificationCenter defaultCenter] addObserver: self selector: @selector(keyChanged:)
                                               name: NSWindowDidResignKeyNotification object: panel];
}

- (void) keyChanged: (NSNotification *)n
{
  [croIv(panel, "_bottomView") setNeedsDisplay: YES];
}

- (void) setMode: (int)m
{
  if (m == mode)
    return;
  mode = m;
  drawerOpen = NO;
  [sideButton setSelected: NO forSegment: 0];
  /* the toolbar's items change with the width: a new toolbar each time
     (GNUstep caches the item list per identifier) */
  [panel setToolbar: nil];
  {
    NSString *ident = [NSString stringWithFormat: @"CromaticaFilePanel%d", m];
    NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: ident];
    RELEASE(toolbar);
    toolbar = tb;
  }
  [toolbar setDelegate: (id)self];
  [toolbar setDisplayMode: NSToolbarDisplayModeIconOnly];
  [toolbar setAllowsUserCustomization: NO];
  [panel setToolbar: toolbar];
}

- (void) layout
{
  NSView *top = croIv(panel, "_topView");
  NSBrowser *browser = croIv(panel, "_browser");
  NSForm *form = croIv(panel, "_form");
  NSRect b = [top bounds];
  CGFloat W = NSWidth([[panel contentView] bounds]);
  CGFloat x = NSMinX(b), y0 = NSMinY(b), yTop = NSMaxY(b);
  CGFloat sideW, prevW;
  int m = W >= CroWideMin ? 0 : (W >= CroMediumMin ? 1 : 2);

  [self setMode: m];
  sideW = m == 0 ? 200 : 176;
  prevW = m == 0 ? 268 : 0;
  if (isSave)
    {
      NSRect nr = NSMakeRect(x, yTop - CroNameBarH, NSWidth(b), CroNameBarH);
      CGFloat fw = MIN(460, NSWidth(nr) - 32);

      [nameBar setFrame: nr];
      [form setFrame: NSMakeRect(16, floor((CroNameBarH - 26) / 2), fw, 26)];
      [form setEntryWidth: fw];
      [form setCellSize: NSMakeSize(fw, 26)];
      yTop -= CroNameBarH;
    }
  [placesScroll setHidden: m == 2 && !drawerOpen];
  [placesScroll setFrame: NSMakeRect(x, y0, sideW, yTop - y0)];
  [self layoutPlaces];
  if (m != 2)
    x += sideW;
  [preview setHidden: m != 0];
  if (m == 0)
    [preview setFrame: NSMakeRect(NSMaxX(b) - prevW, y0, prevW, yTop - y0)];
  {
    CGFloat lw = NSMaxX(b) - prevW - x;
    [head setFrame: NSMakeRect(x, yTop - CroListHeadH, lw, CroListHeadH)];
    if (locField != nil)
      [locField setFrame: NSInsetRect([head frame], 8, 3)];
    [sortBar setFrame: NSMakeRect(x, yTop - CroListHeadH - CroSortBarH, lw, CroSortBarH)];
    [sortBar setNeedsDisplay: YES];
    [browser setFrame: NSMakeRect(x, y0, lw, yTop - y0 - CroListHeadH - CroSortBarH)];
  }
  [browser setMaxVisibleColumns: 1];
  /* the drawer sits over the list, with a shadow on its edge */
  if (m == 2 && drawerOpen && [[top subviews] lastObject] != placesScroll)
    {
      [placesScroll removeFromSuperview];
      [top addSubview: placesScroll positioned: NSWindowAbove relativeTo: nil];
    }
  places->drawer = (m == 2 && drawerOpen);
  [self layoutFooter];
  [[panel contentView] setNeedsDisplay: YES];
  [browser setNeedsDisplay: YES];
  laidOut = YES;
}

- (void) layoutFooter
{
  NSView *bottom = croIv(panel, "_bottomView");
  NSRect b = [bottom bounds];
  NSButton *ok = croIv(panel, "_okButton"), *cancel = nil;
  CGFloat bw = 96, bh = 34, y = NSMinY(b) + floor((NSHeight(b) - bh) / 2);

  for (NSView *v in [bottom subviews])
    if ([v tag] == NSFileHandlingPanelCancelButton && v != newFolderButton
        && [v isKindOfClass: [NSButton class]])
      cancel = (NSButton *)v;
  [footer setFrame: b];
  [ok setImage: nil];
  [ok setAlternateImage: nil];
  [ok setImagePosition: NSNoImage];
  /* the verb on the button (the stock panel says "OK") */
  if ([[ok title] isEqualToString: @"OK"])
    [ok setTitle: [(id)panel cromaticaFilePanelVerb]];
  [ok setFrame: NSMakeRect(NSMaxX(b) - 16 - bw, y, bw, bh)];
  [cancel setFrame: NSMakeRect(NSMaxX(b) - 16 - bw - 12 - bw, y, bw, bh)];
  if (newFolderButton != nil)
    {
      CGFloat nw = MAX(120, ceil([[newFolderButton attributedTitle] size].width) + 40);
      /* leading, away from the verb; it gives way when the footer is narrow */
      [newFolderButton setFrame: NSMakeRect(NSMinX(b) + 16, y, nw, bh)];
      [newFolderButton setHidden: NSMinX(b) + 16 + nw + 24 > NSMinX([cancel frame])];
    }
}

/* The sidebar fills the scroll view, and grows past it (scrolling) when
 * its sections need more room. */
- (void) layoutPlaces
{
  NSSize vis = [placesScroll contentSize];
  CGFloat h;

  h = MAX([places contentHeight], vis.height);
  [places setFrame: NSMakeRect(0, 0, vis.width, h)];
  [places setNeedsDisplay: YES];
}

/* ---- places: pins, eject, recent ---- */

- (void) pinCurrent
{
  NSString *sel = [self selectedPath], *p = nil;
  BOOL dir = NO;

  if (sel != nil && [[NSFileManager defaultManager] fileExistsAtPath: sel isDirectory: &dir] && dir)
    p = sel;
  else
    p = [self currentDirectory];
  if (p == nil || !CromaticaPinFolder(p))
    {
      NSBeep();
      return;
    }
  [places reloadPlaces];
  [self layoutPlaces];
  [self refresh];
}

- (void) unpinPath: (NSString *)p
{
  if (!CromaticaUnpinFolder(p))
    NSBeep();
  [places reloadPlaces];
  [self layoutPlaces];
  [self refresh];
}

/* Run a helper for up to 20 s, without a terminal (so a password prompt
   fails rather than waits). Returns its exit status, -1 if it can't run;
   its output in *out. */
static int
croRun(NSString *tool, NSArray *args, NSString **out)
{
  NSString *exe = nil;
  NSTask *t;
  NSPipe *pipe = [NSPipe pipe];
  NSDate *limit = [NSDate dateWithTimeIntervalSinceNow: 20];
  NSData *d;

  /* checks stand a script in for gio (CROMATICA_GIO), run by sh */
  NSString *stub = [tool isEqualToString: @"gio"]
    ? [[[NSProcessInfo processInfo] environment] objectForKey: @"CROMATICA_GIO"] : nil;

  if ([stub length])
    {
      args = [@[stub] arrayByAddingObjectsFromArray: args];
      exe = @"/bin/sh";
    }
  else
  for (NSString *dir in [[[[NSProcessInfo processInfo] environment] objectForKey: @"PATH"]
                           componentsSeparatedByString: @":"])
    {
      NSString *c = [dir stringByAppendingPathComponent: tool];
      if ([[NSFileManager defaultManager] isExecutableFileAtPath: c])
        {
          exe = c;
          break;
        }
    }
  if (exe == nil)
    return -1;
  t = AUTORELEASE([NSTask new]);
  [t setLaunchPath: exe];
  [t setArguments: args];
  [t setStandardInput: [NSFileHandle fileHandleWithNullDevice]];
  [t setStandardOutput: pipe];
  [t setStandardError: pipe];
  NS_DURING
    [t launch];
  NS_HANDLER
    return -1;
  NS_ENDHANDLER
  while ([t isRunning] && [limit timeIntervalSinceNow] > 0)
    [NSThread sleepForTimeInterval: 0.05];
  if ([t isRunning])
    {
      [t terminate];
      if (out != NULL)
        *out = @"It took too long to answer.";
      return -2;
    }
  d = [[pipe fileHandleForReading] readDataToEndOfFile];
  if (out != NULL)
    *out = AUTORELEASE([[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding]);
  return [t terminationStatus];
}

- (void) ejectPath: (NSString *)p
{
  NSString *msg = nil;
  int r;

  /* out of it first: a folder in use can't be unmounted */
  if ([current isEqualToString: p] || [current hasPrefix: [p stringByAppendingString: @"/"]])
    [self goTo: NSHomeDirectory()];
  r = croRun(@"gio", @[@"mount", @"--eject", p], &msg);
  if (r != 0)
    r = croRun(@"gio", @[@"mount", @"--unmount", p], &msg);
  if (r != 0)
    r = croRun(@"umount", @[p], &msg);
  if (r != 0)
    NSRunAlertPanel(@"Eject", @"\u201C%@\u201D could not be ejected.\n%@", @"OK", nil, nil,
                    [p lastPathComponent], msg ?: @"");
  [places reloadPlaces];
  [self layoutPlaces];
  [self refresh];
}

- (void) openRecent: (NSString *)file
{
  NSBrowser *browser = croIv(panel, "_browser");

  [self goTo: [file stringByDeletingLastPathComponent]];
  [browser setPath: file];
  [self refresh];
  [self focusVisibleColumn];
}

/* ---- the location field ---- */

- (BOOL) locationActive
{
  id fr = [panel firstResponder];

  if (locField == nil || [locField isHidden])
    return NO;
  return fr == locField
    || ([fr isKindOfClass: [NSText class]] && [(NSText *)fr delegate] == (id)locField);
}

- (void) showLocation: (NSString *)typed
{
  NSView *top = croIv(panel, "_topView");
  NSString *start;

  if (locField == nil)
    {
      locField = [[NSTextField alloc] initWithFrame: NSInsetRect([head frame], 8, 3)];
      [locField setFont: croFont(NO, 16)];
      [[locField cell] setScrollable: YES];
      [locField setToolTip: @"A folder or file, or a server: smb://, sftp://, dav:// \u2026"];
    }
  if ([locField superview] == nil)
    [top addSubview: locField positioned: NSWindowAbove relativeTo: head];
  [locField setFrame: NSInsetRect([head frame], 8, 3)];
  [locField setHidden: NO];
  [head setHidden: YES];
  if (typed != nil)
    start = typed;
  else
    {
      NSString *dir = [self currentDirectory] ?: NSHomeDirectory();
      start = [dir isEqualToString: @"/"] ? dir : [dir stringByAppendingString: @"/"];
    }
  [locField setStringValue: start];
  [panel makeFirstResponder: locField];
  /* Ctrl-L: the current folder, selected, so typing replaces it (Right
     goes on from its end); / or ~: the caret after it */
  {
    id fr = [panel firstResponder];
    if ([fr isKindOfClass: [NSText class]])
      [(NSText *)fr setSelectedRange: typed != nil ? NSMakeRange([start length], 0)
                                                   : NSMakeRange(0, [start length])];
  }
}

- (void) hideLocation
{
  if (locField == nil || [locField isHidden])
    return;
  [locField abortEditing];
  [locField setHidden: YES];
  [head setHidden: NO];
  if (isSave)
    [self selectBaseName];
  else
    {
      NSBrowser *b = croIv(panel, "_browser");
      [panel makeFirstResponder: [b matrixInColumn: [b lastColumn]] ?: (NSResponder *)b];
    }
}

/* smb://nas/share: mount it as GNOME does (gvfs, through gio) and go to
   where it appears; the sidebar lists it under Network from then on. */
- (BOOL) connectTo: (NSString *)uri
{
  NSString *msg = nil, *info = nil, *local = nil;
  int r = croRun(@"gio", @[@"mount", uri], &msg);

  if (r == -1)
    {
      NSRunAlertPanel(@"Connect to server",
                      @"Connecting to servers needs GNOME's gio tool, which isn't installed.",
                      @"OK", nil, nil);
      return NO;
    }
  /* already mounted is fine; anything else is an error */
  if (r != 0 && [msg rangeOfString: @"already mounted" options: NSCaseInsensitiveSearch].location == NSNotFound)
    {
      NSRunAlertPanel(@"Connect to server", @"Couldn't connect to %@.\n%@", @"OK", nil, nil,
                      uri, [msg length] ? msg : @"");
      return NO;
    }
  if (croRun(@"gio", @[@"info", @"--attributes=standard::name", uri], &info) == 0)
    for (NSString *line in [info componentsSeparatedByString: @"\n"])
      if ([line hasPrefix: @"local path: "])
        local = [line substringFromIndex: 12];
  [places reloadPlaces];
  [self layoutPlaces];
  if ([local length] == 0)
    {
      NSRunAlertPanel(@"Connect to server", @"%@ is connected, but has no local folder to open.",
                      @"OK", nil, nil, uri);
      return NO;
    }
  [self goTo: local];
  return YES;
}

- (void) locationEntered
{
  NSFileManager *fm = [NSFileManager defaultManager];
  NSString *s = [[locField stringValue] stringByTrimmingCharactersInSet:
                   [NSCharacterSet whitespaceAndNewlineCharacterSet]];
  NSString *p, *parent;
  BOOL dir = NO;

  if ([s length] == 0)
    {
      [self hideLocation];
      return;
    }
  if ([s hasPrefix: @"file://"])
    s = [[NSURL URLWithString: s] path] ?: s;
  else if ([s rangeOfString: @"://"].location != NSNotFound)
    {
      if ([self connectTo: s])
        [self hideLocation];
      return;
    }
  if ([s hasPrefix: @"~"])
    p = [s stringByExpandingTildeInPath];
  else if ([s isAbsolutePath])
    p = s;
  else
    p = [([self currentDirectory] ?: NSHomeDirectory()) stringByAppendingPathComponent: s];
  p = [p stringByStandardizingPath];
  parent = [p stringByDeletingLastPathComponent];
  if ([fm fileExistsAtPath: p isDirectory: &dir])
    {
      if (dir)
        [self goTo: p];
      else
        {
          [self goTo: parent];
          [(NSBrowser *)croIv(panel, "_browser") setPath: p];
          [self refresh];
        }
      [self hideLocation];
      return;
    }
  /* Save: a new name in an existing folder is where to save */
  if (isSave && [fm fileExistsAtPath: parent isDirectory: &dir] && dir)
    {
      NSForm *form = croIv(panel, "_form");
      [self goTo: parent];
      [[form cellAtIndex: 0] setStringValue: [p lastPathComponent]];
      [self hideLocation];
      return;
    }
  NSBeep();
}

/* ---- hidden files and new folder ---- */

- (void) toggleHidden: (id)sender
{
  [panel setShowsHiddenFiles: ![panel showsHiddenFiles]];
  [self refresh];
  [self focusVisibleColumn];
}

- (void) newFolder: (id)sender
{
  NSString *dir = [self currentDirectory], *name, *path;
  NSFileManager *fm = [NSFileManager defaultManager];
  NSTextField *field;
  NSInteger n = 2;

  if (!isSave || dir == nil)
    return;
  name = @"New folder";
  while ([fm fileExistsAtPath: [dir stringByAppendingPathComponent: name]])
    name = [NSString stringWithFormat: @"New folder %ld", (long)n++];
  /* GNUstep's NSAlert has no accessory view: a small modal panel with
     the name field (Return creates, Escape cancels) */
  {
    NSPanel *w = AUTORELEASE([[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 380, 150)
                                                        styleMask: NSTitledWindowMask
                                                          backing: NSBackingStoreBuffered defer: NO]);
    NSView *cv = [w contentView];
    NSTextField *label = AUTORELEASE([[NSTextField alloc] initWithFrame: NSMakeRect(20, 102, 340, 24)]);
    NSButton *create = AUTORELEASE([[NSButton alloc] initWithFrame: NSMakeRect(264, 16, 96, 34)]);
    NSButton *cancel = AUTORELEASE([[NSButton alloc] initWithFrame: NSMakeRect(156, 16, 96, 34)]);
    NSInteger r;

    [w setTitle: @"New folder"];
    [label setStringValue: [NSString stringWithFormat: @"New folder in %@", [dir lastPathComponent]]];
    [label setEditable: NO]; [label setSelectable: NO];
    [label setBezeled: NO]; [label setDrawsBackground: NO];
    [label setFont: croFont(YES, 15)];
    [cv addSubview: label];
    field = AUTORELEASE([[NSTextField alloc] initWithFrame: NSMakeRect(20, 62, 340, 32)]);
    [field setStringValue: name];
    [cv addSubview: field];
    [create setTitle: @"Create"]; [create setKeyEquivalent: @"\r"];
    [create setTarget: NSApp]; [create setAction: @selector(stopModal)];
    [create setTag: NSAlertFirstButtonReturn];
    [cancel setTitle: @"Cancel"]; [cancel setKeyEquivalent: @"\e"];
    [cancel setTarget: NSApp]; [cancel setAction: @selector(abortModal)];
    [cv addSubview: create];
    [cv addSubview: cancel];
    [w setDefaultButtonCell: [create cell]];
    [w setInitialFirstResponder: field];
    [w center];
    /* Show it, make it key and put the field first before the modal run:
       libs-gui's -beginModalSessionForWindow: asks for key while the
       window is still off screen, which a window manager ignores, so
       keys stayed with the Save panel (mail-client under openbox,
       2026-12-28). The name is selected so typing replaces it.
       The modal level comes first: libs-back asks the window manager for
       _NET_WM_STATE_MODAL only when the window is mapped at that level,
       and without it openbox kept the modal Save panel above the box
       (mail-client, #14251). */
    [w setLevel: NSModalPanelWindowLevel];
    [w makeKeyAndOrderFront: nil];
    [w makeFirstResponder: field];
    [field selectText: nil];
    r = [NSApp runModalForWindow: w];
    [w orderOut: nil];
    if (r != NSRunStoppedResponse)
      return;
  }
  name = [[field stringValue] stringByTrimmingCharactersInSet: [NSCharacterSet whitespaceCharacterSet]];
  if ([name length] == 0 || [name rangeOfString: @"/"].location != NSNotFound
      || [name isEqualToString: @"."] || [name isEqualToString: @".."])
    {
      NSBeep();
      return;
    }
  path = [dir stringByAppendingPathComponent: name];
  if (![fm createDirectoryAtPath: path withIntermediateDirectories: NO attributes: nil error: NULL])
    {
      NSRunAlertPanel(@"New folder", @"The folder \u201C%@\u201D could not be created.", @"OK", nil, nil, name);
      return;
    }
  /* into the new folder, ready to save there */
  [self goTo: path];
}

/* ---- navigation ---- */

- (NSString *) currentDirectory
{
  NSBrowser *browser = croIv(panel, "_browser");
  NSString *p = [browser pathToColumn: [browser lastColumn]];

  if ([p length] == 0)
    p = [panel directory];
  return [p stringByStandardizingPath];
}

- (NSString *) selectedPath
{
  NSBrowser *browser = croIv(panel, "_browser");
  id cell = [browser selectedCell];

  if (cell == nil || [browser selectedColumn] != [browser lastColumn])
    return nil;
  return [[browser path] stringByStandardizingPath];
}

/* Keyboard focus follows the visible column: the browser shows one
 * column, so opening a folder (Down onto it, type select, a place) leaves
 * focus in a hidden column, and a reload drops it. Left goes back up. */
- (void) focusVisibleColumn
{
  NSBrowser *browser = croIv(panel, "_browser");
  NSMatrix *m = [browser matrixInColumn: [browser firstVisibleColumn]];
  NSResponder *fr = [panel firstResponder];

  if (m == nil || fr == m)
    return;
  if (fr == nil || fr == (NSResponder *)panel || fr == (NSResponder *)browser
      || ([fr isKindOfClass: [NSMatrix class]] && [(NSView *)fr isDescendantOf: browser]))
    [panel makeFirstResponder: m];
}

- (void) refresh
{
  NSString *dir = [self currentDirectory], *placePath = nil, *fam;

  if (dir == nil)
    return;
  if (current != nil && ![dir isEqualToString: current] && !travelling)
    {
      [back addObject: current];
      [fwd removeAllObjects];
    }
  ASSIGN(current, dir);
  fam = croPlaceOf(dir, &placePath);
  ASSIGN(head->title, [dir isEqualToString: @"/"] ? @"Computer" : [dir lastPathComponent]);
  {
    NSString *label = nil;
    if (CromaticaPlaceFamily(dir, &label, NULL) != nil)
      ASSIGN(head->title, label);
  }
  {
    /* a pin, drive or share's own name in the header */
    NSArray *own = [places rowForPath: dir exact: YES];
    if (own != nil && CromaticaPlaceFamily(dir, NULL, NULL) == nil && ![dir isEqualToString: @"/"])
      ASSIGN(head->title, [own objectAtIndex: 1]);
  }
  ASSIGN(head->family, fam);
  ASSIGN(places->selectedPath, [[places rowForPath: dir exact: NO] objectAtIndex: 0] ?: placePath);
  [pathBar setURL: [NSURL fileURLWithPath: dir]];
  [history setEnabled: [back count] > 0 forSegment: 0];
  [history setEnabled: [fwd count] > 0 forSegment: 1];
  ASSIGN(preview->path, [self selectedPath] ?: dir);
  [self layoutFooter];
  [head setNeedsDisplay: YES];
  [places setNeedsDisplay: YES];
  [preview setNeedsDisplay: YES];
}

- (void) goTo: (NSString *)dir
{
  if (dir == nil)
    return;
  [panel setDirectory: dir];
  if (mode == 2 && drawerOpen)
    {
      drawerOpen = NO;
      [sideButton setSelected: NO forSegment: 0];
      [self layout];
    }
  [self refresh];
}

/* DLG-03: the name is selected and the extension is not, so typing
 * replaces the name and keeps the type. */
- (void) selectBaseName
{
  NSForm *form = croIv(panel, "_form");
  NSString *name = [[form cellAtIndex: 0] stringValue];
  NSString *ext = [name pathExtension];
  id fr;

  [form selectTextAtIndex: 0];
  fr = [panel firstResponder];
  if ([ext length] > 0 && [ext length] + 1 < [name length] && [fr isKindOfClass: [NSText class]])
    [(NSText *)fr setSelectedRange: NSMakeRange(0, [name length] - [ext length] - 1)];
}

- (void) historyClicked: (id)sender
{
  NSInteger s = [sender isKindOfClass: [NSSegmentedControl class]] ? [sender selectedSegment] : [history selectedSegment];
  NSMutableArray *from = s == 0 ? back : fwd, *to = s == 0 ? fwd : back;
  NSString *dir;

  if ([from count] == 0)
    return;
  dir = RETAIN([from lastObject]);
  [from removeLastObject];
  if (current != nil)
    [to addObject: current];
  travelling = YES;
  [panel setDirectory: dir];
  [self refresh];
  travelling = NO;
  RELEASE(dir);
}

- (void) pathClicked: (id)sender
{
  NSURL *u = [[pathBar clickedPathComponentCell] URL];

  if (u != nil && [u isFileURL])
    [self goTo: [u path]];
}

- (void) sidebarClicked: (id)sender
{
  drawerOpen = [sender isKindOfClass: [NSSegmentedControl class]]
    ? [(NSSegmentedControl *)sender isSelectedForSegment: 0] : !drawerOpen;
  [self layout];
}

- (NSBrowser *) browser
{
  return croIv(panel, "_browser");
}

/* Reorder a folder's cells by the sort (identity, not index: the
   selected cells stay selected, the key one last so it stays the
   matrix's selected cell, and scrolled to). */
- (void) sortMatrix: (NSMatrix *)m column: (NSInteger)col
{
  NSBrowser *b = [self browser];
  NSString *dir = [b pathToColumn: col];
  NSArray *cells = [m cells], *sorted, *sel;
  NSCell *key;
  NSUInteger i, n = [cells count];
  BOOL same = YES;
  NSSavePanel *p = panel;
  CroSortKey k = croSortKey;
  BOOL asc = croSortAscending;

  if (n < 2 || [m numberOfColumns] != 1)
    return;
  if ([dir length] == 0)
    dir = @"/";
  for (id c in cells)
    if ([c isKindOfClass: [CroPanelBrowserCell class]] && !((CroPanelBrowserCell *)c)->croLoaded)
      [(CroPanelBrowserCell *)c croLoad: [dir stringByAppendingPathComponent: [c stringValue]]];
  sorted = [cells sortedArrayUsingComparator: ^NSComparisonResult (id a, id z) {
      BOOL da = ![a isLeaf], dz = ![z isLeaf];
      NSComparisonResult r = NSOrderedSame;
      CroPanelBrowserCell *x = [a isKindOfClass: [CroPanelBrowserCell class]] ? a : nil;
      CroPanelBrowserCell *y = [z isKindOfClass: [CroPanelBrowserCell class]] ? z : nil;

      if (da != dz)
        return da ? NSOrderedAscending : NSOrderedDescending;   /* folders first, both ways */
      if (x != nil && y != nil)
        switch (k)
          {
          case CroSortSize:
            r = x->croSize < y->croSize ? NSOrderedAscending
              : (x->croSize > y->croSize ? NSOrderedDescending : NSOrderedSame);
            break;
          case CroSortModified:
            if (x->croMod != nil && y->croMod != nil)
              r = [x->croMod compare: y->croMod];
            else if (x->croMod != y->croMod)
              r = x->croMod == nil ? NSOrderedAscending : NSOrderedDescending;
            break;
          case CroSortKind:
            r = [x->croKind ?: @"" caseInsensitiveCompare: y->croKind ?: @""];
            break;
          default:
            break;
          }
      if (r == NSOrderedSame)
        r = [p _compareFilename: [a stringValue] with: [z stringValue]];
      if (r == NSOrderedSame)
        r = [[a stringValue] compare: [z stringValue]];
      if (!asc)
        r = (r == NSOrderedAscending) ? NSOrderedDescending
          : (r == NSOrderedDescending ? NSOrderedAscending : r);
      return r;
    }];
  for (i = 0; i < n && same; i++)
    same = [sorted objectAtIndex: i] == [cells objectAtIndex: i];
  if (same)
    return;
  key = [m selectedCell];
  sel = [m selectedCells];
  [m deselectAllCells];
  for (i = 0; i < n; i++)
    [m putCell: [sorted objectAtIndex: i] atRow: i column: 0];
  for (NSCell *c in sel)
    if (c != key)
      [m selectCellAtRow: [sorted indexOfObjectIdenticalTo: c] column: 0];
  if (key != nil)
    {
      NSUInteger r = [sorted indexOfObjectIdenticalTo: key];
      [m selectCellAtRow: r column: 0];
      [m scrollCellToVisibleAtRow: r column: 0];
    }
  [m setNeedsDisplay: YES];
}

- (void) sortBy: (CroSortKey)key
{
  NSBrowser *b = [self browser];
  NSInteger col = [b lastColumn];

  if (key == croSortKey)
    croSortAscending = !croSortAscending;
  else
    {
      croSortKey = key;
      croSortAscending = YES;
    }
  if (col >= 0 && [b matrixInColumn: col] != nil)
    [self sortMatrix: [b matrixInColumn: col] column: col];
  [sortBar setNeedsDisplay: YES];
}

- (void) sortMenuPicked: (id)sender
{
  NSInteger t = [sender tag];

  /* Reverse flips the direction; another key sorts by it, ascending */
  if (t == 99)
    [self sortBy: croSortKey];
  else if ((CroSortKey)t != croSortKey)
    [self sortBy: (CroSortKey)t];
}

@end

@implementation CroSortBar
- (BOOL) isAccessibilityElement { return YES; }
- (NSString *) accessibilityRole { return NSAccessibilityGroupRole; }
- (NSString *) accessibilityLabel { return @"Sort"; }

/* The visible matrix's columns in this bar's coordinates. */
- (CroCols) croCols: (CGFloat *)x0
{
  NSBrowser *b = [ui browser];
  NSMatrix *m = [b matrixInColumn: [b lastColumn]];
  CGFloat w;

  if (m != nil && [m window] == [self window] && [m superview] != nil)
    {
      NSRect r = [self convertRect: [m bounds] fromView: m];
      *x0 = NSMinX(r);
      w = NSWidth(r);
    }
  else
    {
      *x0 = 0;
      w = NSWidth([self bounds]) - [NSScroller scrollerWidth];
    }
  return croColumns(w);
}

- (void) drawRect: (NSRect)dirty
{
  NSRect bb = [self bounds];
  CGFloat x0, x;
  CroCols c = [self croCols: &x0];
  NSString *titles[4] = { @"Name", @"Size", @"Modified", @"Kind" };
  CGFloat widths[4] = { c.name, c.size, c.mod, c.kind };
  NSFont *font = croFont(YES, 12.5);
  CGFloat h = ceil([font ascender] - [font descender]) + 2;
  int i;

  [croCol(@"croContent", [NSColor controlBackgroundColor]) set];
  NSRectFill(bb);
  [croInk(CromaticaIsHighContrast() ? 1.0 : 0.12) set];
  NSRectFill(NSMakeRect(0, 0, NSWidth(bb), 1));
  x = x0;
  for (i = 0; i < 4; i++)
    {
      BOOL on = (int)croSortKey == i;
      NSDictionary *a = @{ NSFontAttributeName: font, NSForegroundColorAttributeName: croInk(on ? 1.0 : 0.72) };
      NSString *t;
      CGFloat tw, tx, avail;

      if (widths[i] <= 0)
        continue;
      avail = widths[i] - (on ? 14 : 0);
      t = croFit(titles[i], a, MAX(avail, 8));
      tw = [t sizeWithAttributes: a].width;
      /* Size is right-aligned, as its numbers are; the arrow follows */
      tx = (i == 1) ? x + widths[i] - tw - (on ? 14 : 0) : x + (i == 0 ? 12 : 0);
      [t drawInRect: NSMakeRect(tx, floor((NSHeight(bb) - h) / 2), tw + 1, h) withAttributes: a];
      if (on)
        {
          NSBezierPath *p = [NSBezierPath bezierPath];
          CGFloat ax = tx + tw + 8, ay = NSMidY(bb), d = croSortAscending ? 1 : -1;
          /* up for ascending, in a flipped or unflipped bar alike */
          if ([self isFlipped])
            d = -d;
          [p moveToPoint: NSMakePoint(ax - 4, ay - 2 * d)];
          [p lineToPoint: NSMakePoint(ax, ay + 2 * d)];
          [p lineToPoint: NSMakePoint(ax + 4, ay - 2 * d)];
          [p setLineWidth: 1.6];
          [p setLineCapStyle: NSRoundLineCapStyle];
          [p setLineJoinStyle: NSRoundLineJoinStyle];
          [croInk(1.0) setStroke];
          [p stroke];
        }
      x += widths[i] + CroColGap;
    }
}

- (void) mouseDown: (NSEvent *)e
{
  NSPoint pt = [self convertPoint: [e locationInWindow] fromView: nil];
  CGFloat x0, x;
  CroCols c = [self croCols: &x0];
  CGFloat widths[4] = { c.name, c.size, c.mod, c.kind };
  int i;

  x = x0;
  for (i = 0; i < 4; i++)
    {
      if (widths[i] <= 0)
        continue;
      if (pt.x >= x - CroColGap / 2 && pt.x < x + widths[i] + CroColGap / 2)
        {
          [ui sortBy: (CroSortKey)i];
          return;
        }
      x += widths[i] + CroColGap;
    }
}

- (NSMenu *) menuForEvent: (NSEvent *)e
{
  NSMenu *menu = AUTORELEASE([[NSMenu alloc] initWithTitle: @"Sort"]);
  NSString *titles[4] = { @"Sort by Name", @"Sort by Size", @"Sort by Modified", @"Sort by Kind" };
  int i;

  for (i = 0; i < 4; i++)
    {
      NSMenuItem *it = (NSMenuItem *)[menu addItemWithTitle: titles[i] action: @selector(sortMenuPicked:) keyEquivalent: @""];
      [it setTarget: ui];
      [it setTag: i];
      [it setState: (int)croSortKey == i ? NSOnState : NSOffState];
    }
  [menu addItem: [NSMenuItem separatorItem]];
  {
    NSMenuItem *it = (NSMenuItem *)[menu addItemWithTitle: @"Reverse order" action: @selector(sortMenuPicked:) keyEquivalent: @""];
    [it setTarget: ui];
    [it setTag: 99];
  }
  return menu;
}
@end

/* The row whose name is exactly NAME (the stock compare), in any order. */
static void
croSelectExact(NSSavePanel *p, NSMatrix *m, NSString *name)
{
  NSInteger i, n = [m numberOfRows];

  for (i = 0; i < n; i++)
    {
      NSString *cs = [[m cellAtRow: i column: 0] stringValue];
      if ([cs length] == [name length] && [p _compareFilename: cs with: name] == NSOrderedSame)
        {
          [m deselectAllCells];
          [m selectCellAtRow: i column: 0];
          [m scrollCellToVisibleAtRow: i column: 0];
          return;
        }
    }
}

/* ---- the panel classes ----------------------------------------------------
 * The same additions on both (NSOpenPanel is a subclass of NSSavePanel, so
 * the Open class can't inherit them from the Save one). */

#define CRO_PANEL_BODY(IS_SAVE)                                                  \
- (id) init                                                                      \
{                                                                                \
  self = [super init];                                                           \
  if (self != nil && _croUI == nil)                                              \
    {                                                                            \
      _croUI = [[CroPanelUI alloc] initWithPanel: self save: IS_SAVE];           \
      [_croUI build];                                                            \
      [self setMinSize: NSMakeSize(392, 420)];                                   \
      [self setContentSize: NSMakeSize(IS_SAVE ? 780 : 900, IS_SAVE ? 560 : 540)];\
      [self _getOriginalSize];                                                   \
      [_croUI layout];                                                           \
    }                                                                            \
  return self;                                                                   \
}                                                                                \
- (void) dealloc                                                                 \
{                                                                                \
  RELEASE(_croUI);                                                               \
  [super dealloc];                                                               \
}                                                                                \
- (NSString *) cromaticaFilePanelVerb                                            \
{                                                                                \
  /* the panel's title is its action ("Open", "Save", or the app's own,  */     \
  /* such as "Export")                                                   */     \
  NSString *t = [self title];                                                    \
  return [t length] ? t : (IS_SAVE ? @"Save" : @"Open");                         \
}                                                                                \
- (void) _windowResized: (NSNotification *)n                                     \
{                                                                                \
  [_croUI layout];                                                               \
}                                                                                \
- (void) setAccessoryView: (NSView *)v                                           \
{                                                                                \
  [super setAccessoryView: v];                                                   \
  [_croUI layout];                                                               \
}                                                                                \
- (void) _selectTextInColumn: (int)column                                        \
{                                                                                \
  [super _selectTextInColumn: column];                                           \
  [_croUI refresh];                                                              \
  if (!IS_SAVE)                                                                  \
    [_croUI focusVisibleColumn];                                                 \
}                                                                                \
- (void) browserDidScroll: (NSBrowser *)sender                                   \
{                                                                                \
  [super browserDidScroll: sender];                                              \
  [_croUI refresh];                                                              \
}                                                                                \
/* sortable columns: the stock rows, then the theme's order              */     \
- (void) browser: (NSBrowser *)b createRowsForColumn: (NSInteger)column          \
        inMatrix: (NSMatrix *)m                                                  \
{                                                                                \
  [super browser: b createRowsForColumn: column inMatrix: m];                    \
  [_croUI sortMatrix: m column: column];                                         \
}                                                                                \
/* the stock name lookups stop at the first name past the one sought   */     \
/* (they assume name order); with the theme's order, look at every row */     \
- (void) _selectCellName: (NSString *)title                                      \
{                                                                                \
  NSMatrix *m;                                                                   \
  [super _selectCellName: title];                                                \
  m = [[_croUI browser] matrixInColumn: [[_croUI browser] lastColumn]];          \
  if (m != nil && [m selectedCell] == nil)                                       \
    croSelectExact(self, m, title);                                              \
}                                                                                \
- (void) controlTextDidChange: (NSNotification *)n                               \
{                                                                                \
  NSMatrix *m;                                                                   \
  NSString *s;                                                                   \
  [super controlTextDidChange: n];                                               \
  if (!IS_SAVE)                                                                  \
    return;                                                                      \
  s = [[[n userInfo] objectForKey: @"NSFieldEditor"] string];                    \
  m = [[_croUI browser] matrixInColumn: [[_croUI browser] lastColumn]];          \
  if (m != nil && [s length] > 0 && ![s isAbsolutePath]                          \
      && ![[[m selectedCell] stringValue] isEqualToString: s])                   \
    croSelectExact(self, m, s);                                                  \
}                                                                                \
- (void) _setupForDirectory: (NSString *)path file: (NSString *)name             \
{                                                                                \
  [super _setupForDirectory: path file: name];                                   \
  [_croUI refresh];                                                              \
  if (IS_SAVE)                                                                   \
    [_croUI selectBaseName];                                                     \
}                                                                                \
- (void) setDirectory: (NSString *)path                                          \
{                                                                                \
  [super setDirectory: path];                                                    \
  [_croUI refresh];                                                              \
}                                                                                \
- (void) croShowLocation: (NSString *)typed                                       \
{                                                                                \
  [_croUI showLocation: typed];                                                  \
}                                                                                \
- (BOOL) performKeyEquivalent: (NSEvent *)e                                      \
{                                                                                \
  NSString *c = [e charactersIgnoringModifiers];                                 \
  NSUInteger m = [e modifierFlags] & (NSCommandKeyMask | NSControlKeyMask        \
                                      | NSShiftKeyMask | NSAlternateKeyMask);    \
  /* the location field takes Return and Escape before the panel's     */      \
  /* buttons do                                                         */      \
  if ([_croUI locationActive] && m == 0                                          \
      && ([c isEqualToString: @"\r"] || [c isEqualToString: @"\e"]))             \
    {                                                                            \
      if ([c isEqualToString: @"\r"])                                            \
        [_croUI locationEntered];                                                \
      else                                                                       \
        [_croUI hideLocation];                                                   \
      return YES;                                                                \
    }                                                                            \
  /* Ctrl-L: a location; Ctrl-D: pin the folder (GNOME's keys; Cmd    */      \
  /* too, as for Ctrl-H)                                                */      \
  if ((m == NSControlKeyMask || m == NSCommandKeyMask)                           \
      && ([c isEqualToString: @"l"] || [c isEqualToString: @"d"]))               \
    {                                                                            \
      if ([c isEqualToString: @"l"])                                             \
        [_croUI showLocation: nil];                                              \
      else                                                                       \
        [_croUI pinCurrent];                                                     \
      return YES;                                                                \
    }                                                                            \
  /* hidden files: Ctrl-H (GNOME), Shift-Cmd-. (macOS), and Cmd-H: with */   \
  /* GNUstep's usual keys the physical Ctrl is Command, so GNOME's Ctrl-H */   \
  /* arrives as Cmd-H (mail-client, 2026-12-28). In the panel only. */          \
  if (([c isEqualToString: @"h"]                                                 \
       && (m == NSControlKeyMask || m == NSCommandKeyMask))                      \
      || (([c isEqualToString: @"."] || [c isEqualToString: @">"])               \
          && m == (NSCommandKeyMask | NSShiftKeyMask)))                          \
    {                                                                            \
      [_croUI toggleHidden: self];                                               \
      return YES;                                                                \
    }                                                                            \
  if (IS_SAVE && [[c lowercaseString] isEqualToString: @"n"]                     \
      && m == (NSCommandKeyMask | NSShiftKeyMask))                               \
    {                                                                            \
      [_croUI newFolder: self];                                                  \
      return YES;                                                                \
    }                                                                            \
  return [super performKeyEquivalent: e];                                        \
}                                                                                \
- (BOOL) makeFirstResponder: (NSResponder *)r                                    \
{                                                                                \
  /* Open keeps the stock name form alive but hidden; the stock code    */      \
  /* still selects its text after every folder change, which put the    */      \
  /* keyboard in an invisible field. Send that focus to the list.       */      \
  if (!IS_SAVE && r != nil && croIsHiddenFormFocus(self, r))                    \
    {                                                                            \
      NSBrowser *b = croIv(self, "_browser");                                    \
      NSMatrix *m = [b matrixInColumn: [b lastColumn]];                          \
      return [super makeFirstResponder: m ?: (NSResponder *)b];                  \
    }                                                                            \
  return [super makeFirstResponder: r];                                          \
}

@interface CromaticaSavePanel : NSSavePanel
{
  CroPanelUI *_croUI;
}
@end

@implementation CromaticaSavePanel
CRO_PANEL_BODY(YES)
@end

@interface CromaticaOpenPanel : NSOpenPanel
{
  CroPanelUI *_croUI;
}
@end

@implementation CromaticaOpenPanel
CRO_PANEL_BODY(NO)
@end

/* The stock panel creates its window with [super initWithContentRect:...]
 * from inside NSSavePanel, which a subclass can't override; NSPanel's
 * initialiser adds the unified-title bit for these two classes while the
 * theme is active, so the chrome gives them the full header. */
static IMP stockPanelInit = NULL;

static id
croPanelInit(id self, SEL _cmd, NSRect r, NSUInteger s, NSBackingStoreType b, BOOL d)
{
  if ([self isKindOfClass: [CromaticaSavePanel class]] || [self isKindOfClass: [CromaticaOpenPanel class]])
    s |= NSUnifiedTitleAndToolbarWindowMask;
  return ((id (*)(id, SEL, NSRect, NSUInteger, NSBackingStoreType, BOOL))stockPanelInit)(self, _cmd, r, s, b, d);
}

void
CromaticaFilePanelActivate(void)
{
  Method m = class_getInstanceMethod([NSPanel class], @selector(initWithContentRect:styleMask:backing:defer:));

  if (m != NULL && stockPanelInit == NULL)
    stockPanelInit = method_setImplementation(m, (IMP)croPanelInit);
}

void
CromaticaFilePanelDeactivate(void)
{
  if (stockPanelInit != NULL)
    {
      method_setImplementation(class_getInstanceMethod([NSPanel class], @selector(initWithContentRect:styleMask:backing:defer:)),
                               stockPanelInit);
      stockPanelInit = NULL;
    }
}

Class
CromaticaOpenPanelClass(void)
{
  return [CromaticaOpenPanel class];
}

Class
CromaticaSavePanelClass(void)
{
  return [CromaticaSavePanel class];
}
