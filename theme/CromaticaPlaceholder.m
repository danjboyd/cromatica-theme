/* CromaticaPlaceholder.m: the placeholder (hint) in an empty text field
 * in TOK-03.tertiary, not in the disabled-text colour.
 *
 * GNUstep draws a plain placeholder string in disabledControlTextColor
 * (NSTextFieldCell's -_drawAttributedString, which NSSearchFieldCell
 * inherits; GNUstep draws no hint in a secure field, nor in an NSForm's
 * empty cell, whose super returns an empty string). Cromatica's disabled text is ink at 40%:
 * 2.35:1 on a white field (aimanager, 2027-01-01). The spec gives hints
 * their own token, ink at 50-55% (TOK-03.tertiary); the lead's decision
 * (2027-01-01): start at 55% and raise the ink only as far as a 4.5:1
 * contrast against the field's actual fill needs (about 64% on white,
 * 55% on the dark field). In high contrast (TOK-13) the target is 7:1,
 * as for all text there. Disabled text keeps its colour.
 *
 * Left as GNUstep draws them: an attributed placeholder (the app chose
 * its colour), a disabled cell, a cell showing its own text, and any
 * placeholder whose stock colour already has more contrast (the
 * high-contrast palettes, 70%). Installed with the theme, removed on a
 * theme switch, and only where the method still holds this file's
 * implementation, so another hook installed later is not undone. */
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import <GNUstepGUI/GSTheme.h>
#import "CromaticaWindow.h"

BOOL CromaticaIsHighContrast(void);

typedef NSAttributedString *(*CroDrawStrIMP)(id, SEL);

static const char *croPHClasses[] = { "NSTextFieldCell" };
#define CroPHCount 1
static CroDrawStrIMP croPHStock[CroPHCount];
static BOOL croPHActive;   /* off: a still-chained hook of ours passes through */

static CGFloat
croLin(CGFloat c)
{
  return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}

static CGFloat
croLum(CGFloat r, CGFloat g, CGFloat b)
{
  return 0.2126 * croLin(r) + 0.7152 * croLin(g) + 0.0722 * croLin(b);
}

static CGFloat
croRatio(CGFloat l1, CGFloat l2)
{
  return (MAX(l1, l2) + 0.05) / (MIN(l1, l2) + 0.05);
}

static NSColor *
croRGB(NSColor *c)
{
  return c != nil ? [c colorUsingColorSpaceName: NSCalibratedRGBColorSpace] : nil;
}

/* Contrast of `c` composited over the opaque `fill` (r, g, b). */
static CGFloat
croOver(NSColor *c, CGFloat fr, CGFloat fg, CGFloat fb)
{
  CGFloat a = [c alphaComponent];

  return croRatio(croLum([c redComponent] * a + fr * (1 - a),
                         [c greenComponent] * a + fg * (1 - a),
                         [c blueComponent] * a + fb * (1 - a)),
                  croLum(fr, fg, fb));
}

/* The placeholder colour for a field filled with `fill`: ink at 55%, or
   as much more as 4.5:1 (7:1 in high contrast) needs; nil if the colours
   have no RGB form. theme/tools/contrast.py computes the same. */
NSColor *
CromaticaPlaceholderColour(NSColor *fill)
{
  NSColorList *l = [[GSTheme theme] colors];
  NSColor *ink = croRGB([l colorWithKey: @"croInk"] ?: [NSColor controlTextColor]);
  CGFloat a, fr, fg, fb, need = CromaticaIsHighContrast() ? 7.0 : 4.5;

  fill = croRGB(fill);
  if (ink == nil || fill == nil)
    return nil;
  fr = [fill redComponent];
  fg = [fill greenComponent];
  fb = [fill blueComponent];
  for (a = 0.55; a < 1.0; a += 0.01)
    if (croOver([ink colorWithAlphaComponent: a], fr, fg, fb) >= need)
      break;
  return [ink colorWithAlphaComponent: MIN(a, 1.0)];
}

static NSColor *
croFieldFill(NSCell *cell)
{
  NSColorList *l = [[GSTheme theme] colors];

  if ([cell respondsToSelector: @selector(drawsBackground)]
      && [(NSTextFieldCell *)cell drawsBackground]
      && [(NSTextFieldCell *)cell backgroundColor] != nil
      && [[(NSTextFieldCell *)cell backgroundColor] alphaComponent] >= 1.0)
    return [(NSTextFieldCell *)cell backgroundColor];
  return [l colorWithKey: @"croField"] ?: [NSColor textBackgroundColor];
}

static NSAttributedString *
croPHDraw(id cell, SEL sel, int k)
{
  NSAttributedString *s = croPHStock[k](cell, sel);
  NSString *ph;
  NSColor *stock, *mine, *fill;
  NSMutableAttributedString *m;

  if (!croPHActive || s == nil || [s length] == 0 || ![cell isEnabled]
      || [[cell stringValue] length] > 0
      || ![cell respondsToSelector: @selector(placeholderAttributedString)]
      || [cell placeholderAttributedString] != nil)
    return s;
  ph = [cell placeholderString];
  if (ph == nil || ![[s string] isEqualToString: ph])
    return s;
  fill = croRGB(croFieldFill(cell));
  mine = CromaticaPlaceholderColour(fill);
  stock = croRGB([s attribute: NSForegroundColorAttributeName atIndex: 0 effectiveRange: NULL]);
  if (mine == nil || fill == nil)
    return s;
  if (stock != nil
      && croOver(stock, [fill redComponent], [fill greenComponent], [fill blueComponent])
         >= croOver(mine, [fill redComponent], [fill greenComponent], [fill blueComponent]))
    return s;
  m = [s mutableCopy];
  [m addAttribute: NSForegroundColorAttributeName value: mine range: NSMakeRange(0, [m length])];
  return AUTORELEASE(m);
}

static NSAttributedString *croPH0(id c, SEL s) { return croPHDraw(c, s, 0); }
static IMP croPHMine[CroPHCount] = { (IMP)croPH0 };

/* The class's own method, not one it inherits: replacing an inherited
   one would change its superclass too. */
static Method
croOwnMethod(Class c, SEL sel)
{
  unsigned int n, i;
  Method *ms = class_copyMethodList(c, &n), found = NULL;

  for (i = 0; i < n && found == NULL; i++)
    if (sel_isEqual(method_getName(ms[i]), sel))
      found = ms[i];
  free(ms);
  return found;
}

void
CromaticaPlaceholderActivate(void)
{
  SEL sel = NSSelectorFromString(@"_drawAttributedString");
  int k;

  for (k = 0; k < CroPHCount; k++)
    {
      Class c = objc_getClass(croPHClasses[k]);
      Method m = c != Nil ? croOwnMethod(c, sel) : NULL;

      /* the original we saved is back (someone else put it back): ours
         has left the chain, so install it again */
      if (m != NULL && croPHStock[k] != NULL
          && method_getImplementation(m) == (IMP)croPHStock[k])
        croPHStock[k] = NULL;
      if (m != NULL && croPHStock[k] == NULL)
        croPHStock[k] = (CroDrawStrIMP)method_setImplementation(m, croPHMine[k]);
    }
  croPHActive = YES;
}

void
CromaticaPlaceholderDeactivate(void)
{
  SEL sel = NSSelectorFromString(@"_drawAttributedString");
  int k;

  for (k = 0; k < CroPHCount; k++)
    {
      Class c = objc_getClass(croPHClasses[k]);
      Method m = c != Nil ? croOwnMethod(c, sel) : NULL;

      if (croPHStock[k] == NULL)
        continue;
      /* Only where ours is still the method's. If another hook was
         installed after ours it calls ours: keep the stock pointer, and
         ours passes through while the theme is off. */
      if (m != NULL && method_getImplementation(m) == croPHMine[k])
        {
          method_setImplementation(m, (IMP)croPHStock[k]);
          croPHStock[k] = NULL;
        }
    }
  croPHActive = NO;
}

BOOL
CromaticaPlaceholderInstalled(void)
{
  SEL sel = NSSelectorFromString(@"_drawAttributedString");
  Method m = croOwnMethod([NSTextFieldCell class], sel);

  return croPHActive && m != NULL && method_getImplementation(m) == croPHMine[0];
}
