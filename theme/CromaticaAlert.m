/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaAlert.m: DLG-01 for GNUstep's native alert panel.
 *
 * GSAlertPanel (libs-gui NSAlert.m) lays itself out in -sizePanelToFit:
 * a 48 pt application icon, an 18 pt title beside it, a groove rule, a
 * centred 14 pt message and three equal buttons. While Cromatica is
 * active that method runs as stock and is then laid out again to DLG-01:
 *
 *   padding 20 22 18; no icon, no rule; title 21.5/500 ink; message
 *   16/400 ink 82%, left-aligned, at most about 60 characters a line;
 *   buttons H 34 at their own width (min 88), gap 12, trailing, in the
 *   host's order (the default, Return, last: ST-07 marks it).
 *
 * The header is WIN-06's 44 pt utility header (GSAlertPanel is titled,
 * not resizable). A message too tall for the screen keeps the stock
 * scrolling layout. Nothing changes when the theme is deactivated.
 */

#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import <GNUstepGUI/GSTheme.h>
#import "CromaticaWindow.h"

static IMP stockSizePanelToFit = NULL;
static IMP stockSavePanelInit = NULL;

@interface NSView (CromaticaThemeStyle)
- (void) setGSThemeStyle: (NSString *)style;
@end

static const CGFloat PadTop = 20, PadSide = 22, PadBottom = 18;
static const CGFloat TitleGap = 8, MessageGap = 20;
static const CGFloat ButtonH = 34, ButtonGap = 12, ButtonMinW = 88, ButtonPad = 18;
static const CGFloat MessageMaxW = 436;   /* ~60 characters at 16 pt */
static const CGFloat ContentMinW = 360 - 2;

static id
croIvar(id obj, const char *name)
{
  Ivar iv = class_getInstanceVariable(object_getClass(obj), name);
  return iv ? object_getIvar(obj, iv) : nil;
}

static BOOL
croShown(NSView *v)
{
  return v != nil && [v superview] != nil && ![v isHidden];
}

static NSColor *
croInkAlpha(CGFloat a)
{
  NSColor *ink = [[[GSTheme theme] colors] colorWithKey: @"croInk"] ?: [NSColor controlTextColor];
  return [ink colorWithAlphaComponent: a * [ink alphaComponent]];
}

static void
croAlertSizePanelToFit(id self, SEL _cmd)
{
  NSTextField *title, *message;
  NSButton *ico, *buttons[3];
  NSScrollView *scroll;
  NSView *content;
  NSFont *tf, *mf;
  NSMutableArray *shown = [NSMutableArray array];
  CGFloat width, height, titleH = 0, msgH = 0, rowW = 0, x, y;
  NSRect r;
  int i;

  ((void (*)(id, SEL))stockSizePanelToFit)(self, _cmd);

  title = croIvar(self, "titleField");
  message = croIvar(self, "messageField");
  ico = croIvar(self, "icoButton");
  scroll = croIvar(self, "scroll");
  buttons[0] = croIvar(self, "othButton");   /* leading */
  buttons[1] = croIvar(self, "altButton");
  buttons[2] = croIvar(self, "defButton");   /* trailing: the default */
  content = [self contentView];
  if (content == nil || croShown(scroll))
    return;                                   /* stock scrolling layout */

  tf = [NSFont fontWithName: @"CromaticaSans-Medium" size: 21.5] ?: [NSFont boldSystemFontOfSize: 21.5];
  mf = [NSFont fontWithName: @"CromaticaSans-Regular" size: 16] ?: [NSFont systemFontOfSize: 16];

  /* TOK-02.sheet: sheets and alerts sit on the ivory sheet surface */
  {
    NSColor *sheet = [[[GSTheme theme] colors] colorWithKey: @"croSheet"];
    if (sheet != nil)
      [self setBackgroundColor: sheet];
  }

  /* no icon, no groove rule */
  [ico setHidden: YES];
  for (NSView *v in [content subviews])
    if ([v isKindOfClass: [NSBox class]])
      [v setHidden: YES];

  /* buttons: their own width, H 34 */
  for (i = 0; i < 3; i++)
    if (croShown(buttons[i]))
      {
        NSDictionary *a = [NSDictionary dictionaryWithObject: [buttons[i] font] ?: mf
                                                      forKey: NSFontAttributeName];
        CGFloat w = MAX(ButtonMinW, ceil([[buttons[i] title] sizeWithAttributes: a].width) + 2 * ButtonPad);
        [buttons[i] setFrameSize: NSMakeSize(w, ButtonH)];
        [shown addObject: buttons[i]];
        rowW += w + ([shown count] > 1 ? ButtonGap : 0);
      }

  /* DLG-01: Escape triggers Cancel (or the only, safe, button) only;
     Cocoa's NSAlert does the same for a button titled Cancel. The panel's
     buttons are reused, so the key is set or cleared every time. */
  {
    NSButton *esc = nil;
    NSString *cancel = [[NSBundle bundleForClass: [NSAlert class]] localizedStringForKey: @"Cancel"
                                                                                    value: @"Cancel"
                                                                                    table: nil];
    for (NSButton *b in shown)
      if ([[b title] isEqualToString: @"Cancel"] || [[b title] isEqualToString: cancel])
        esc = b;
    if (esc == nil && [shown count] == 1)
      esc = [shown objectAtIndex: 0];
    for (NSButton *b in shown)
      if (b != esc && [[b keyEquivalent] isEqualToString: @"\e"])
        [b setKeyEquivalent: @""];
    if (esc != nil && [[esc keyEquivalent] length] == 0)
      [esc setKeyEquivalent: @"\e"];
  }

  width = MAX(ContentMinW, MAX(rowW, 0) + 2 * PadSide);
  if (croShown(message))
    {
      NSDictionary *a = [NSDictionary dictionaryWithObject: mf forKey: NSFontAttributeName];
      CGFloat natural = ceil([[message stringValue] sizeWithAttributes: a].width) + 4;
      width = MAX(width, MIN(natural, MessageMaxW) + 2 * PadSide);
    }
  if (croShown(title))
    {
      NSDictionary *a = [NSDictionary dictionaryWithObject: tf forKey: NSFontAttributeName];
      CGFloat natural = ceil([[title stringValue] sizeWithAttributes: a].width) + 4;
      width = MAX(width, MIN(natural, MessageMaxW) + 2 * PadSide);
    }

  /* text heights at the final width */
  if (croShown(title))
    {
      NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString: [title stringValue]
                                        attributes: [NSDictionary dictionaryWithObject: tf forKey: NSFontAttributeName]];
      [title setFont: tf];
      [title setTextColor: croInkAlpha(1.0)];
      [title setAlignment: NSLeftTextAlignment];
      titleH = ceil([s boundingRectWithSize: NSMakeSize(width - 2 * PadSide, 1e6) options: 0].size.height);
      RELEASE(s);
    }
  if (croShown(message))
    {
      NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString: [message stringValue]
                                        attributes: [NSDictionary dictionaryWithObject: mf forKey: NSFontAttributeName]];
      [message setFont: mf];
      [message setTextColor: croInkAlpha(0.82)];
      [message setAlignment: NSLeftTextAlignment];
      msgH = ceil([s boundingRectWithSize: NSMakeSize(width - 2 * PadSide, 1e6) options: 0].size.height);
      RELEASE(s);
    }

  height = PadTop + titleH + (titleH > 0 && msgH > 0 ? TitleGap : 0) + msgH
    + ([shown count] ? MessageGap + ButtonH : 0) + PadBottom;

  {
    NSRect f = [NSWindow frameRectForContentRect: NSMakeRect(0, 0, width, height)
                                       styleMask: [self styleMask]];
    [self setMinSize: f.size];
    [self setMaxSize: f.size];
    [self setContentSize: NSMakeSize(width, height)];
  }

  /* place top-down (content is not flipped) */
  y = height - PadTop;
  if (titleH > 0)
    {
      y -= titleH;
      [title setFrame: NSMakeRect(PadSide, y, width - 2 * PadSide, titleH)];
      y -= TitleGap;
    }
  if (msgH > 0)
    {
      y -= msgH;
      [message setFrame: NSMakeRect(PadSide, y, width - 2 * PadSide, msgH)];
    }
  x = width - PadSide;
  for (i = (int)[shown count] - 1; i >= 0; i--)
    {
      NSButton *b = [shown objectAtIndex: i];
      r = [b frame];
      x -= NSWidth(r);
      [b setFrameOrigin: NSMakePoint(x, PadBottom)];
      x -= ButtonGap;
    }
  [content setNeedsDisplay: YES];
}

/* DLG-03 (v1.0: the stock panels with Cromatica controls). The stock
 * layout stays; its NeXT furniture goes: the application icon and the
 * groove rule are hidden, the title is 21.5/500 at the content inset,
 * and OK is the CMP-02 primary (cinnabar, DEC #12925) with the ST-07
 * marker. Home and the mount buttons get ART-02 glyphs by image name. */
static id
croSavePanelInit(id self, SEL _cmd)
{
  NSView *top;
  NSTextField *title;
  NSButton *ok;

  self = ((id (*)(id, SEL))stockSavePanelInit)(self, _cmd);
  if (self == nil)
    return nil;
  top = croIvar(self, "_topView");
  title = croIvar(self, "_titleField");
  ok = croIvar(self, "_okButton");
  for (NSView *v in [top subviews])
    if ([v isKindOfClass: [NSImageView class]] || [v isKindOfClass: [NSBox class]])
      [v setHidden: YES];
  if (title != nil)
    {
      NSFont *tf = [NSFont fontWithName: @"CromaticaSans-Medium" size: 21.5]
        ?: [NSFont boldSystemFontOfSize: 21.5];
      NSRect r = [title frame];
      [title setFont: tf];
      [title setTextColor: croInkAlpha(1.0)];
      r.origin.x = 16;
      r.size.height = ceil([tf ascender] - [tf descender]) + 4;
      r.origin.y -= 6;
      [title setFrame: r];
    }
  if ([ok respondsToSelector: @selector(setGSThemeStyle:)])
    [ok setGSThemeStyle: @"CromaticaPrimary"];
  return self;
}

/* CMP-38 tooltip: TOK-02.tooltip with a 1 pt ink-14% edge instead of
 * GNUstep's black box. The tooltip window is a plain rectangle, so the
 * radius 3 and the shadow can't show, and it keeps GNUstep's size (a
 * 2 pt text inset, not 6 8): spec-map partial. Text as stock, 15 pt. */
static IMP stockTipDraw = NULL;

static void
croTipDraw(id self, SEL _cmd, NSRect dirty)
{
  NSAttributedString *text = croIvar(self, "_text");
  NSRect b = [self bounds];

  if (text == nil)
    return;
  [([[[GSTheme theme] colors] colorWithKey: @"toolTipColor"] ?: [NSColor toolTipColor]) setFill];
  NSRectFill(b);
  [croInkAlpha(0.14) setStroke];
  [NSBezierPath setDefaultLineWidth: 1];
  [NSBezierPath strokeRect: NSInsetRect(b, 0.5, 0.5)];
  [text drawInRect: NSInsetRect(b, 2, 2)];
}

void
CromaticaAlertActivate(void)
{
  Class c = NSClassFromString(@"GSAlertPanel");
  Method m = c ? class_getInstanceMethod(c, @selector(sizePanelToFit)) : NULL;

  if (m != NULL && stockSizePanelToFit == NULL)
    stockSizePanelToFit = method_setImplementation(m, (IMP)croAlertSizePanelToFit);
  c = NSClassFromString(@"GSTTView");
  m = c ? class_getInstanceMethod(c, @selector(drawRect:)) : NULL;
  if (m != NULL && stockTipDraw == NULL)
    stockTipDraw = method_setImplementation(m, (IMP)croTipDraw);
  m = class_getInstanceMethod([NSSavePanel class], NSSelectorFromString(@"_initWithoutGModel"));
  if (m != NULL && stockSavePanelInit == NULL)
    stockSavePanelInit = method_setImplementation(m, (IMP)croSavePanelInit);
}

void
CromaticaAlertDeactivate(void)
{
  Class c = NSClassFromString(@"GSAlertPanel");

  if (c != Nil && stockSizePanelToFit != NULL)
    {
      method_setImplementation(class_getInstanceMethod(c, @selector(sizePanelToFit)), stockSizePanelToFit);
      stockSizePanelToFit = NULL;
    }
  if (stockTipDraw != NULL && NSClassFromString(@"GSTTView") != Nil)
    {
      method_setImplementation(class_getInstanceMethod(NSClassFromString(@"GSTTView"), @selector(drawRect:)),
                               stockTipDraw);
      stockTipDraw = NULL;
    }
  if (stockSavePanelInit != NULL)
    {
      method_setImplementation(class_getInstanceMethod([NSSavePanel class], NSSelectorFromString(@"_initWithoutGModel")),
                               stockSavePanelInit);
      stockSavePanelInit = NULL;
    }
}
