/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* Cromatica: file kinds (CMP-31 kind families on the ART-04 large file
 * glyph).
 *
 * GNUstep's NSWorkspace gives every file type no application claims the
 * same unknown-file icon. For the kinds CMP-31 names, Cromatica gives the
 * ART-04 page its kind band in the kind's family, with the lowercase
 * extension on it (8.5/500 #FFFDF6): images saffron, archives aubergine,
 * code and data olive, text petrol, PDF cinnabar. An icon an application
 * provides for a type is left alone.
 */
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import <GNUstepGUI/GSTheme.h>
#import "CromaticaWindow.h"

@interface NSWorkspace (CromaticaPrivate)
- (NSImage *) _iconForExtension: (NSString *)ext;
- (NSImage *) unknownFiletypeImage;
@end

static IMP stockIconForExtension;
static NSMutableDictionary *croKindIcons;

static NSString *
croKindFamily(NSString *ext)
{
  static NSDictionary *map;

  if (map == nil)
    {
      NSMutableDictionary *m = [NSMutableDictionary new];
      NSDictionary *fams = @{
        @"saffron":   @[@"png", @"jpg", @"jpeg", @"gif", @"tif", @"tiff", @"svg", @"webp", @"bmp", @"heic"],
        @"aubergine": @[@"zip", @"tar", @"gz", @"tgz", @"bz2", @"xz", @"7z", @"rar", @"deb", @"zst"],
        @"olive":     @[@"c", @"h", @"m", @"mm", @"cpp", @"py", @"js", @"ts", @"json", @"xml", @"csv",
                        @"sh", @"swift", @"rs", @"go", @"sql", @"yaml", @"yml", @"ods", @"xlsx"],
        @"petrol":    @[@"txt", @"md", @"rtf", @"odt", @"doc", @"docx", @"tex", @"html", @"htm"],
        @"cinnabar":  @[@"pdf"],
      };
      for (NSString *f in fams)
        for (NSString *e in [fams objectForKey: f])
          [m setObject: f forKey: e];
      map = m;
    }
  return [map objectForKey: [ext lowercaseString]];
}

NSString *
CromaticaKindFamily(NSString *ext)
{
  return croKindFamily(ext);
}

static NSImage *
croKindIcon(NSString *ext)
{
  NSString *fam = croKindFamily(ext), *key;
  NSImage *base, *icon;

  if (fam == nil)
    return nil;
  key = [ext lowercaseString];
  if ((icon = [croKindIcons objectForKey: key]) != nil)
    return icon;
  base = [NSImage imageNamed: [@"CromaticaKind-" stringByAppendingString: fam]];
  if (base == nil)
    {
      NSString *p = [[[GSTheme theme] bundle] pathForResource: [@"CromaticaKind-" stringByAppendingString: fam]
                                                       ofType: @"tiff" inDirectory: @"ThemeImages"];
      base = p ? [[NSImage alloc] initWithContentsOfFile: p] : nil;
    }
  if (base == nil)
    return nil;

  /* 48 x 48, like the base; the band is x 11..39, y 7..18 (unflipped) */
  icon = [[NSImage alloc] initWithSize: NSMakeSize(48, 48)];
  [icon lockFocus];
  [base drawInRect: NSMakeRect(0, 0, 48, 48) fromRect: NSZeroRect
         operation: NSCompositeSourceOver fraction: 1.0];
  {
    NSFont *f = [NSFont fontWithName: @"CromaticaSans-Medium" size: 8.5] ?: [NSFont boldSystemFontOfSize: 8.5];
    NSString *t = [key length] > 5 ? [key substringToIndex: 5] : key;
    NSDictionary *a = [NSDictionary dictionaryWithObjectsAndKeys:
      f, NSFontAttributeName,
      [NSColor colorWithCalibratedRed: 1.0 green: 0.992 blue: 0.965 alpha: 1.0], NSForegroundColorAttributeName, nil];
    NSSize ts = [t sizeWithAttributes: a];
    [t drawAtPoint: NSMakePoint(floor(25 - ts.width / 2), floor(12.5 - ts.height / 2)) withAttributes: a];
  }
  [icon unlockFocus];
  /* keep a bitmap, not the offscreen cache: panels resize file icons,
     and a scaled cached rep draws nothing */
  {
    NSBitmapImageRep *rep = [NSBitmapImageRep imageRepWithData: [icon TIFFRepresentation]];
    icon = [[NSImage alloc] initWithSize: NSMakeSize(48, 48)];
    [icon addRepresentation: rep];
  }
  if (croKindIcons == nil)
    croKindIcons = [NSMutableDictionary new];
  [croKindIcons setObject: icon forKey: key];
  return icon;
}

static NSImage *
croIconForExtension(id self, SEL _cmd, NSString *ext)
{
  NSImage *icon = ((NSImage *(*)(id, SEL, NSString *))stockIconForExtension)(self, _cmd, ext);

  if (icon == nil || icon == [self unknownFiletypeImage])
    {
      NSImage *k = croKindIcon(ext);
      if (k != nil)
        return k;
    }
  return icon;
}

void
CromaticaKindsActivate(void)
{
  Method m = class_getInstanceMethod([NSWorkspace class], @selector(_iconForExtension:));

  if (m != NULL && stockIconForExtension == NULL)
    stockIconForExtension = method_setImplementation(m, (IMP)croIconForExtension);
}

void
CromaticaKindsDeactivate(void)
{
  if (stockIconForExtension != NULL)
    {
      method_setImplementation(class_getInstanceMethod([NSWorkspace class], @selector(_iconForExtension:)),
                               stockIconForExtension);
      stockIconForExtension = NULL;
    }
  croKindIcons = nil;
}
