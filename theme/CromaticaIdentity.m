/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaIdentity: the application's identity family (APP-01..06).
 *
 * Resolution order (APP-03):
 *   1. CromaticaAppColours.apps[<bundle id or process name>]
 *   2. CromaticaAppColours.categories[<category>]
 *   3. the category's default family (APP-01)
 *   4. petrol
 * The category (APP-04): the main bundle's CromaticaAppCategory key; else
 * the Categories= line of the .desktop file the app was launched from
 * (GIO_LAUNCHED_DESKTOP_FILE, set by GNOME and GLib launchers); else the
 * theme's built-in table (CromaticaAppCategories.plist); else none.
 * Settings live in the global defaults domain (APP-05); a distributed
 * CromaticaAppColoursDidChange notification re-resolves and redraws.
 * The family colours the identity plane, the app-menu rail selection and
 * the inactive plane only (APP-06): never the control accent. Cinnabar is
 * never a category default (APP-02) but a user may choose it.
 */
#import <AppKit/AppKit.h>
#import <GNUstepGUI/GSTheme.h>
#import "CromaticaWindow.h"

static NSString *croFamily;
static NSString *croCategory;

static NSString *
croValidFamily(id v)
{
  static NSSet *ok;

  if (ok == nil)
    ok = [[NSSet alloc] initWithObjects: @"petrol", @"olive", @"aubergine",
                        @"saffron", @"cinnabar", nil];
  if (![v isKindOfClass: [NSString class]])
    return nil;
  v = [v lowercaseString];
  return [ok containsObject: v] ? v : nil;
}

static NSString *
croValidCategory(id v)
{
  if (![v isKindOfClass: [NSString class]])
    return nil;
  v = [v lowercaseString];
  return [@[@"files", @"data", @"documents", @"web"] containsObject: v] ? v : nil;
}

/* APP-04 (b): freedesktop Categories= → Cromatica category */
static NSString *
croCategoryFromDesktop(void)
{
  const char *p = getenv("GIO_LAUNCHED_DESKTOP_FILE");
  NSString *file, *line;
  NSEnumerator *e;

  if (p == NULL || *p == 0)
    return nil;
  file = [NSString stringWithContentsOfFile: [NSString stringWithUTF8String: p]
                                   encoding: NSUTF8StringEncoding error: NULL];
  e = [[file componentsSeparatedByString: @"\n"] objectEnumerator];
  while ((line = [e nextObject]) != nil)
    {
      NSArray *cats;

      if (![line hasPrefix: @"Categories="])
        continue;
      cats = [[line substringFromIndex: 11] componentsSeparatedByString: @";"];
      /* most specific first */
      if ([cats containsObject: @"Spreadsheet"] || [cats containsObject: @"Database"]
          || [cats containsObject: @"Finance"])
        return @"data";
      if ([cats containsObject: @"WordProcessor"] || [cats containsObject: @"TextEditor"])
        return @"documents";
      if ([cats containsObject: @"WebBrowser"] || [cats containsObject: @"Email"]
          || [cats containsObject: @"Chat"] || [cats containsObject: @"Network"])
        return @"web";
      if ([cats containsObject: @"FileManager"] || [cats containsObject: @"System"])
        return @"files";
      return nil;
    }
  return nil;
}

static NSString *
croAppKey(void)
{
  NSString *bid = [[NSBundle mainBundle] bundleIdentifier];
  return [bid length] ? bid : [[NSProcessInfo processInfo] processName];
}

static NSString *
croResolveCategory(void)
{
  NSString *c = croValidCategory([[[NSBundle mainBundle] infoDictionary]
                                   objectForKey: @"CromaticaAppCategory"]);
  NSDictionary *table;
  NSString *path;

  if (c == nil)
    c = croCategoryFromDesktop();
  if (c == nil)
    {
      path = [[[GSTheme theme] bundle] pathForResource: @"CromaticaAppCategories" ofType: @"plist"];
      table = path ? [NSDictionary dictionaryWithContentsOfFile: path] : nil;
      c = croValidCategory([table objectForKey: [[NSBundle mainBundle] bundleIdentifier] ?: @""]);
      if (c == nil)
        c = croValidCategory([table objectForKey: [[NSProcessInfo processInfo] processName]]);
    }
  return c;
}

NSString *
CromaticaAppCategory(void)
{
  if (croFamily == nil)
    (void)CromaticaAppFamily();
  return croCategory;
}

NSString *
CromaticaAppFamily(void)
{
  if (croFamily == nil)
    {
      NSDictionary *prefs = [[NSUserDefaults standardUserDefaults] dictionaryForKey: @"CromaticaAppColours"];
      NSDictionary *apps = [prefs objectForKey: @"apps"];
      NSDictionary *cats = [prefs objectForKey: @"categories"];
      NSDictionary *defaults = @{ @"files": @"petrol", @"data": @"olive",
                                  @"documents": @"aubergine", @"web": @"saffron" };
      NSString *f = nil;

      ASSIGN(croCategory, croResolveCategory());
      if ([apps isKindOfClass: [NSDictionary class]])
        f = croValidFamily([apps objectForKey: croAppKey()]);
      if (f == nil && croCategory && [cats isKindOfClass: [NSDictionary class]])
        f = croValidFamily([cats objectForKey: croCategory]);
      if (f == nil && croCategory)
        f = [defaults objectForKey: croCategory];
      ASSIGN(croFamily, f ?: @"petrol");
    }
  return croFamily;
}

/* LAY-03: the content family for structural title planes inside the app
 * (card titles, section bands): the first of olive, petrol, aubergine,
 * saffron that differs from the identity family (cinnabar excluded). */
NSString *
CromaticaContentFamily(void)
{
  NSString *app = CromaticaAppFamily();
  NSEnumerator *e = [[NSArray arrayWithObjects: @"olive", @"petrol", @"aubergine", @"saffron", nil]
                      objectEnumerator];
  NSString *f;

  while ((f = [e nextObject]) != nil)
    if (![f isEqualToString: app])
      return f;
  return @"petrol";
}

/* "petrol" -> "Petrol", for the croPetrolFace style colour names */
NSString *
CromaticaAppFamilyKey(void)
{
  NSString *f = CromaticaAppFamily();
  return [[[f substringToIndex: 1] uppercaseString] stringByAppendingString: [f substringFromIndex: 1]];
}

@interface CromaticaIdentityObserver : NSObject
@end

@implementation CromaticaIdentityObserver
- (void) listen: (NSNotification *)n
{
  [[NSNotificationCenter defaultCenter] removeObserver: self
                                                  name: NSApplicationDidFinishLaunchingNotification object: nil];
  [[NSDistributedNotificationCenter defaultCenter]
    addObserver: self selector: @selector(coloursChanged:)
           name: @"CromaticaAppColoursDidChange" object: nil];
}

- (void) coloursChanged: (NSNotification *)n
{
  NSEnumerator *e = [[NSApp windows] objectEnumerator];
  NSWindow *w;

  [[NSUserDefaults standardUserDefaults] synchronize];
  DESTROY(croFamily);
  DESTROY(croCategory);
  /* SUR-04: only identity drawing depends on this; the frames repaint */
  while ((w = [e nextObject]) != nil)
    [[[w contentView] superview] setNeedsDisplay: YES];
}
@end

static CromaticaIdentityObserver *croObserver;

void
CromaticaIdentityActivate(void)
{
  DESTROY(croFamily);
  DESTROY(croCategory);
  if (croObserver == nil)
    {
      /* The distributed centre connects to gdnc (about 1.7 ms): off the
         path to the first frame, once the app has finished launching. A
         colour change in that moment is picked up at the next read. */
      croObserver = [CromaticaIdentityObserver new];
      if ([NSApp isRunning])
        [croObserver listen: nil];
      else
        [[NSNotificationCenter defaultCenter]
          addObserver: croObserver selector: @selector(listen:)
                 name: NSApplicationDidFinishLaunchingNotification object: nil];
    }
}

void
CromaticaIdentityDeactivate(void)
{
  if (croObserver != nil)
    {
      [[NSDistributedNotificationCenter defaultCenter] removeObserver: croObserver];
      [[NSNotificationCenter defaultCenter] removeObserver: croObserver];
      DESTROY(croObserver);
    }
  DESTROY(croFamily);
  DESTROY(croCategory);
}
