/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaPlaces: the sidebar's places (see CromaticaPlaces.h).
 *
 * Everything here reads small files the desktop already keeps, so the
 * panels show what GNOME's do without linking GIO:
 *   - user-dirs.dirs for the user folders (renamed or translated ones too);
 *   - gtk-3.0/bookmarks for pinned folders (GNOME Files and GTK's file
 *     chooser read and write the same file, so pins are shared);
 *   - the mount table for drives under /media, /run/media and /mnt and
 *     for network file systems (NFS, SMB, SSHFS, WebDAV ...);
 *   - $XDG_RUNTIME_DIR/gvfs for the shares GNOME mounted (smb, sftp, dav,
 *     ftp) and phones and cameras (mtp, gphoto2);
 *   - recently-used.xbel for recent files.
 * CROMATICA_MOUNTS_FILE stands in for /proc/self/mounts in checks. */

#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#import "CromaticaPlaces.h"
#import "CromaticaPlacesWin.h"
#import "CromaticaWindow.h"

#ifdef _WIN32
/* the XDG and mount-table readers serve the other platforms only */
#pragma GCC diagnostic ignored "-Wunused-function"
#pragma GCC diagnostic ignored "-Wunused-variable"
#endif

static NSString *
croEnv(NSString *k)
{
  NSString *v = [[[NSProcessInfo processInfo] environment] objectForKey: k];
  return [v length] ? v : nil;
}

static NSString *
croHome(void)
{
  return [NSHomeDirectory() stringByStandardizingPath];
}

static NSString *
croConfigHome(void)
{
  NSString *c = croEnv(@"XDG_CONFIG_HOME");
  return [c isAbsolutePath] ? c : [croHome() stringByAppendingPathComponent: @".config"];
}

static NSString *
croDataHome(void)
{
  NSString *d = croEnv(@"XDG_DATA_HOME");
  return [d isAbsolutePath] ? d : [croHome() stringByAppendingPathComponent: @".local/share"];
}

static BOOL
croIsDir(NSString *p)
{
  BOOL dir = NO;
  return p != nil && [[NSFileManager defaultManager] fileExistsAtPath: p isDirectory: &dir] && dir;
}

/* file:// URI to a path ("file:///home/a/My%20Projects" ->
   "/home/a/My Projects"); nil for any other scheme or host. */
static NSString *
croPathFromURI(NSString *uri)
{
  NSString *rest;

  if (![uri hasPrefix: @"file://"])
    return nil;
  rest = [uri substringFromIndex: 7];
  if ([rest hasPrefix: @"localhost/"])
    rest = [rest substringFromIndex: 9];
  if (![rest hasPrefix: @"/"])
    return nil;
  rest = [rest stringByRemovingPercentEncoding];
  return [rest length] ? [rest stringByStandardizingPath] : nil;
}

/* A path as GLib writes it in a file:// URI (g_filename_to_uri). */
static NSString *
croURIFromPath(NSString *path)
{
  const unsigned char *u = (const unsigned char *)[path UTF8String];
  NSMutableString *s = [NSMutableString stringWithString: @"file://"];

  for (; u != NULL && *u; u++)
    {
      unsigned char c = *u;
      if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
          || strchr("-._~/!$&'()*+,;=:@", c) != NULL)
        [s appendFormat: @"%c", c];
      else
        [s appendFormat: @"%%%02X", c];
    }
  return s;
}

/* ---- user folders ------------------------------------------------------- */

static NSString *const croUserKeys[] = {
  @"DESKTOP", @"DOCUMENTS", @"DOWNLOAD", @"MUSIC", @"PICTURES", @"VIDEOS"
};

static NSString *
croUserDefaultName(NSString *key)
{
  NSDictionary *d = @{ @"DESKTOP": @"Desktop", @"DOCUMENTS": @"Documents",
                       @"DOWNLOAD": @"Downloads", @"MUSIC": @"Music",
                       @"PICTURES": @"Pictures", @"VIDEOS": @"Videos" };
  return [d objectForKey: key];
}

#ifdef _WIN32
static void
croWinCollect(void *ctx, const char *section, const char *path, const char *label, const char *kind)
{
  NSMutableArray *a = (NSMutableArray *)ctx;
  NSString *p = [NSString stringWithUTF8String: path];
  NSString *l = label ? [NSString stringWithUTF8String: label] : nil;

  if (p != nil)
    [a addObject: @[[NSString stringWithUTF8String: section], p, l ?: [p lastPathComponent],
                    [NSString stringWithUTF8String: kind ?: ""]]];
}

static NSArray *
croWinAll(void)
{
  NSMutableArray *a = [NSMutableArray array];
  croWinPlaces(croWinCollect, a);
  return a;
}
#endif

/* user-dirs.dirs: XDG_DOCUMENTS_DIR="$HOME/Papers" lines; a value of
   $HOME (or $HOME/) turns the folder off. */
static NSDictionary *
croParseUserDirs(NSString *text)
{
  NSMutableDictionary *d = [NSMutableDictionary dictionary];
  NSString *home = croHome();

  for (NSString *raw in [text componentsSeparatedByString: @"\n"])
    {
      NSString *line = [raw stringByTrimmingCharactersInSet: [NSCharacterSet whitespaceCharacterSet]];
      NSRange eq = [line rangeOfString: @"="];
      NSString *k, *v;
      NSMutableString *u;
      NSUInteger i;

      if ([line hasPrefix: @"#"] || ![line hasPrefix: @"XDG_"] || eq.location == NSNotFound)
        continue;
      k = [line substringToIndex: eq.location];
      if (![k hasSuffix: @"_DIR"] || [k length] <= 8)
        continue;
      k = [k substringWithRange: NSMakeRange(4, [k length] - 8)];
      v = [line substringFromIndex: eq.location + 1];
      if ([v length] < 2 || ![v hasPrefix: @"\""] || ![v hasSuffix: @"\""])
        continue;
      v = [v substringWithRange: NSMakeRange(1, [v length] - 2)];
      /* shell quoting: a backslash keeps the next character */
      u = [NSMutableString string];
      for (i = 0; i < [v length]; i++)
        {
          unichar c = [v characterAtIndex: i];
          if (c == '\\' && i + 1 < [v length])
            c = [v characterAtIndex: ++i];
          [u appendFormat: @"%C", c];
        }
      v = u;
      if ([v isEqualToString: @"$HOME"] || [v isEqualToString: @"$HOME/"])
        {
          [d setObject: [NSNull null] forKey: k];
          continue;
        }
      if ([v hasPrefix: @"$HOME/"])
        v = [home stringByAppendingPathComponent: [v substringFromIndex: 6]];
      else if (![v isAbsolutePath])
        continue;
      [d setObject: [v stringByStandardizingPath] forKey: k];
    }
  return d;
}

/* Cached: the path bar asks for every segment on every draw. Looked at
   again at most once a second, and reread only when the file changed. */
static NSDictionary *
croUserDirs(void)
{
  static NSDictionary *dirs = nil;
  static NSDate *stamp = nil;
  static NSString *forFile = nil;
  static NSTimeInterval checked = 0;
  NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
#ifdef _WIN32
  if (dirs == nil || now - checked > 5)
    {
      NSMutableDictionary *d = [NSMutableDictionary dictionary];
      for (NSArray *e in croWinAll())
        if ([[e objectAtIndex: 0] isEqualToString: @"places"])
          [d setObject: [e objectAtIndex: 1] forKey: [e objectAtIndex: 3]];
      ASSIGN(dirs, d);
      checked = now;
    }
  return dirs;
#else
  NSString *file;
  NSDate *m;

  if (dirs != nil && now - checked < 1.0)
    return dirs;
  checked = now;
  file = [croConfigHome() stringByAppendingPathComponent: @"user-dirs.dirs"];
  m = [[[NSFileManager defaultManager] fileAttributesAtPath: file traverseLink: YES] fileModificationDate];
  if (dirs != nil && [file isEqualToString: forFile]
      && ((m == nil && stamp == nil) || [m isEqualToDate: stamp]))
    return dirs;
  ASSIGN(forFile, file);
  ASSIGN(stamp, m);
  {
    NSString *text = m ? [NSString stringWithContentsOfFile: file encoding: NSUTF8StringEncoding error: NULL] : nil;
    ASSIGN(dirs, text ? croParseUserDirs(text) : [NSDictionary dictionary]);
  }
  return dirs;
#endif
}

NSString *
CromaticaUserDir(NSString *key)
{
  id v = [croUserDirs() objectForKey: key];

  if (v == [NSNull null])
    return nil;
  if (v != nil)
    return v;
  if (croUserDefaultName(key) == nil)
    return nil;
  return [croHome() stringByAppendingPathComponent: croUserDefaultName(key)];
}

/* ---- pinned folders ------------------------------------------------------ */

static NSString *
croBookmarksFile(void)
{
  return [croConfigHome() stringByAppendingPathComponent: @"gtk-3.0/bookmarks"];
}

/* Each line: a URI, then optionally a space and a label. */
static NSArray *
croBookmarkLines(void)
{
  NSString *text = [NSString stringWithContentsOfFile: croBookmarksFile()
                                             encoding: NSUTF8StringEncoding error: NULL];
  return text ? [text componentsSeparatedByString: @"\n"] : @[];
}

static NSString *
croBookmarkPath(NSString *line, NSString **label)
{
  NSRange sp = [line rangeOfString: @" "];
  NSString *uri = sp.location == NSNotFound ? line : [line substringToIndex: sp.location];

  if (label != NULL)
    *label = sp.location == NSNotFound ? nil : [line substringFromIndex: sp.location + 1];
  return croPathFromURI(uri);
}

static NSArray *
croPinned(void)
{
  NSMutableArray *a = [NSMutableArray array];
#ifdef _WIN32
  for (NSArray *e in croWinAll())
    if ([[e objectAtIndex: 0] isEqualToString: @"pinned"])
      [a addObject: @[[e objectAtIndex: 1], [e objectAtIndex: 2]]];
#else
  for (NSString *line in croBookmarkLines())
    {
      NSString *label = nil, *p = croBookmarkPath(line, &label);
      /* GNOME greys out pins it can't reach; here they wait until the
         folder is back */
      if (p != nil && croIsDir(p))
        [a addObject: @[p, [label length] ? label : [p lastPathComponent]]];
    }
#endif
  return a;
}

static BOOL
croWriteBookmarks(NSArray *lines)
{
  NSString *file = croBookmarksFile();
  NSMutableArray *keep = [NSMutableArray array];

  for (NSString *l in lines)
    if ([l length])
      [keep addObject: l];
  [[NSFileManager defaultManager] createDirectoryAtPath: [file stringByDeletingLastPathComponent]
                            withIntermediateDirectories: YES attributes: nil error: NULL];
  return [[[keep componentsJoinedByString: @"\n"] stringByAppendingString: @"\n"]
           writeToFile: file atomically: YES encoding: NSUTF8StringEncoding error: NULL];
}

BOOL
CromaticaPinFolder(NSString *path)
{
  path = [path stringByStandardizingPath];
  if (!croIsDir(path))
    return NO;
#ifdef _WIN32
  return croWinPin([path UTF8String], 1) != 0;
#else
  {
    NSMutableArray *lines = [NSMutableArray arrayWithArray: croBookmarkLines()];
    for (NSString *l in lines)
      if ([croBookmarkPath(l, NULL) isEqualToString: path])
        return YES;
    [lines addObject: croURIFromPath(path)];
    return croWriteBookmarks(lines);
  }
#endif
}

BOOL
CromaticaUnpinFolder(NSString *path)
{
  path = [path stringByStandardizingPath];
#ifdef _WIN32
  return croWinPin([path UTF8String], 0) != 0;
#else
  {
    NSMutableArray *lines = [NSMutableArray array];
    BOOL found = NO;
    for (NSString *l in croBookmarkLines())
      {
        if ([croBookmarkPath(l, NULL) isEqualToString: path])
          found = YES;
        else
          [lines addObject: l];
      }
    return found && croWriteBookmarks(lines);
  }
#endif
}

/* ---- drives and network shares ------------------------------------------ */

/* The mount table escapes space, tab, newline and backslash as \ooo. */
static NSString *
croUnescapeMount(NSString *s)
{
  const char *c = [s UTF8String];
  NSMutableData *d = [NSMutableData data];

  for (; c != NULL && *c; c++)
    {
      char b = *c;
      if (b == '\\' && c[1] >= '0' && c[1] <= '7' && c[2] >= '0' && c[2] <= '7' && c[3] >= '0' && c[3] <= '7')
        {
          b = (char)((c[1] - '0') * 64 + (c[2] - '0') * 8 + (c[3] - '0'));
          c += 3;
        }
      [d appendBytes: &b length: 1];
    }
  return AUTORELEASE([[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding]);
}

static BOOL
croNetworkFS(NSString *t)
{
  static NSSet *net = nil;
  if (net == nil)
    net = RETAIN(([NSSet setWithObjects: @"nfs", @"nfs4", @"cifs", @"smb3", @"smbfs",
                   @"fuse.sshfs", @"sshfs", @"davfs", @"fuse.davfs2", @"fuse.rclone",
                   @"afs", @"ceph", @"fuse.glusterfs", @"glusterfs", @"9p", nil]));
  return [net containsObject: t];
}

/* gvfs names its mounts by their URI's parts:
     smb-share:server=nas,share=media  ->  media on nas
     sftp:host=box,user=dan            ->  box
     mtp:host=Google_Pixel_7           ->  Google Pixel 7 */
static NSString *
croGvfsLabel(NSString *name, NSString **scheme)
{
  NSRange colon = [name rangeOfString: @":"];
  NSMutableDictionary *kv = [NSMutableDictionary dictionary];
  NSString *share, *host;

  if (colon.location == NSNotFound)
    {
      *scheme = @"";
      return name;
    }
  *scheme = [name substringToIndex: colon.location];
  for (NSString *pair in [[name substringFromIndex: colon.location + 1] componentsSeparatedByString: @","])
    {
      NSRange eq = [pair rangeOfString: @"="];
      if (eq.location != NSNotFound)
        [kv setObject: [[pair substringFromIndex: eq.location + 1] stringByRemovingPercentEncoding] ?: @""
               forKey: [pair substringToIndex: eq.location]];
    }
  share = [kv objectForKey: @"share"] ?: [kv objectForKey: @"volume"];
  host = [kv objectForKey: @"server"] ?: [kv objectForKey: @"host"];
  host = [host stringByReplacingOccurrencesOfString: @"_" withString: @" "];
  if ([share length] && [host length])
    return [NSString stringWithFormat: @"%@ on %@", share, host];
  return [host length] ? host : name;
}

static void
croMounts(NSMutableArray *devices, NSMutableArray *network)
{
#ifdef _WIN32
  for (NSArray *e in croWinAll())
    {
      NSString *sec = [e objectAtIndex: 0];
      if ([sec isEqualToString: @"devices"])
        [devices addObject: @[[e objectAtIndex: 1], [e objectAtIndex: 2]]];
      else if ([sec isEqualToString: @"network"])
        [network addObject: @[[e objectAtIndex: 1], [e objectAtIndex: 2]]];
    }
#else
  NSString *table = croEnv(@"CROMATICA_MOUNTS_FILE") ?: @"/proc/self/mounts";
  NSString *text = [NSString stringWithContentsOfFile: table encoding: NSUTF8StringEncoding error: NULL];
  NSMutableSet *seen = [NSMutableSet set];
  NSString *run = croEnv(@"XDG_RUNTIME_DIR");

  if (text == nil)
    {
      /* not Linux: what GNUstep knows */
      for (NSString *m in [[NSWorkspace sharedWorkspace] mountedRemovableMedia])
        if (![m isEqualToString: @"/"])
          [devices addObject: @[m, [m lastPathComponent]]];
    }
  for (NSString *line in [text componentsSeparatedByString: @"\n"])
    {
      NSArray *f = [line componentsSeparatedByString: @" "];
      NSString *dev, *mp, *type;

      if ([f count] < 3)
        continue;
      dev = [f objectAtIndex: 0];
      mp = croUnescapeMount([f objectAtIndex: 1]);
      type = [f objectAtIndex: 2];
      if (mp == nil || [mp isEqualToString: @"/"] || [seen containsObject: mp])
        continue;
      if (croNetworkFS(type))
        {
          [seen addObject: mp];
          [network addObject: @[mp, [mp lastPathComponent]]];
        }
      else if ([dev hasPrefix: @"/dev/"]
               && ([mp hasPrefix: @"/media/"] || [mp hasPrefix: @"/run/media/"] || [mp hasPrefix: @"/mnt/"]))
        {
          [seen addObject: mp];
          [devices addObject: @[mp, [mp lastPathComponent]]];
        }
    }
  /* gvfs keeps one FUSE mount; each share is a folder inside it */
  if (run == nil)
    run = [NSString stringWithFormat: @"/run/user/%u", (unsigned)getuid()];
  {
    NSString *gvfs = [run stringByAppendingPathComponent: @"gvfs"];
    NSArray *names = [[[NSFileManager defaultManager] contentsOfDirectoryAtPath: gvfs error: NULL]
                       sortedArrayUsingSelector: @selector(caseInsensitiveCompare:)];
    for (NSString *n in names)
      {
        NSString *scheme = nil, *label = croGvfsLabel(n, &scheme);
        NSString *p = [gvfs stringByAppendingPathComponent: n];
        BOOL local = [scheme isEqualToString: @"mtp"] || [scheme isEqualToString: @"gphoto2"]
          || [scheme isEqualToString: @"afc"];
        [(local ? devices : network) addObject: @[p, label]];
      }
  }
#endif
}

/* ---- recent files -------------------------------------------------------- */

static NSString *
croXMLUnescape(NSString *s)
{
  s = [s stringByReplacingOccurrencesOfString: @"&quot;" withString: @"\""];
  s = [s stringByReplacingOccurrencesOfString: @"&apos;" withString: @"'"];
  s = [s stringByReplacingOccurrencesOfString: @"&lt;" withString: @"<"];
  s = [s stringByReplacingOccurrencesOfString: @"&gt;" withString: @">"];
  return [s stringByReplacingOccurrencesOfString: @"&amp;" withString: @"&"];
}

static NSString *
croAttr(NSString *tag, NSString *name)
{
  NSString *key = [NSString stringWithFormat: @" %@=\"", name];
  NSRange r = [tag rangeOfString: key], e;

  if (r.location == NSNotFound)
    return nil;
  e = [tag rangeOfString: @"\"" options: 0
                   range: NSMakeRange(NSMaxRange(r), [tag length] - NSMaxRange(r))];
  if (e.location == NSNotFound)
    return nil;
  return [tag substringWithRange: NSMakeRange(NSMaxRange(r), e.location - NSMaxRange(r))];
}

#ifdef _WIN32
static void
croWinRecentCollect(void *ctx, const char *section, const char *path, const char *label, const char *kind)
{
  NSString *p = [NSString stringWithUTF8String: path];
  if (p != nil)
    [(NSMutableArray *)ctx addObject: p];
}
#endif

NSArray *
CromaticaRecentFiles(NSUInteger max)
{
  NSMutableArray *out = [NSMutableArray array];
#ifdef _WIN32
  croWinRecent(croWinRecentCollect, out, (int)max);
#else
  NSString *file = [croDataHome() stringByAppendingPathComponent: @"recently-used.xbel"];
  NSString *text = [NSString stringWithContentsOfFile: file encoding: NSUTF8StringEncoding error: NULL];
  NSMutableArray *all = [NSMutableArray array];
  NSArray *parts = [text componentsSeparatedByString: @"<bookmark "];
  NSFileManager *fm = [NSFileManager defaultManager];
  NSUInteger i;

  for (i = 1; i < [parts count]; i++)
    {
      NSString *chunk = [parts objectAtIndex: i];
      NSRange close = [chunk rangeOfString: @">"];
      NSString *tag = [@" " stringByAppendingString: close.location == NSNotFound ? chunk
                                                    : [chunk substringToIndex: close.location]];
      NSString *href = croAttr(tag, @"href");
      NSString *when = croAttr(tag, @"visited") ?: croAttr(tag, @"modified") ?: croAttr(tag, @"added") ?: @"";
      NSString *p = href ? croPathFromURI(croXMLUnescape(href)) : nil;

      if (p != nil)
        [all addObject: @[when, p]];
    }
  /* ISO 8601 times sort as text */
  [all sortUsingComparator: ^NSComparisonResult(NSArray *a, NSArray *b) {
      return [[b objectAtIndex: 0] compare: [a objectAtIndex: 0]];
    }];
  for (NSArray *e in all)
    {
      NSString *p = [e objectAtIndex: 1];
      BOOL dir = NO;
      if ([out count] >= max)
        break;
      if ([out containsObject: p] || ![fm fileExistsAtPath: p isDirectory: &dir] || dir)
        continue;
      [out addObject: p];
    }
#endif
  return out;
}

/* ---- the sections -------------------------------------------------------- */

NSArray *
CromaticaPlacesSections(void)
{
  NSMutableArray *sections = [NSMutableArray array];
  NSMutableArray *places = [NSMutableArray array], *pins = [NSMutableArray array];
  NSMutableArray *devs = [NSMutableArray array], *nets = [NSMutableArray array];
  NSMutableArray *devRows = [NSMutableArray array], *netRows = [NSMutableArray array];
  NSMutableSet *shown = [NSMutableSet set];
  NSString *home = croHome();
  NSDictionary *glyphs = @{ @"DESKTOP": @"desktop", @"DOCUMENTS": @"doc", @"DOWNLOAD": @"download",
                            @"MUSIC": @"music", @"PICTURES": @"image", @"VIDEOS": @"video" };
  unsigned i;

  if ([CromaticaRecentFiles(1) count])
    [places addObject: @[@"", @"Recent", @"ivory", @"clock", @"recent"]];
  [places addObject: @[home, @"Home", @"petrol", @"home", @"place"]];
  [shown addObject: home];
  for (i = 0; i < sizeof(croUserKeys) / sizeof(croUserKeys[0]); i++)
    {
      NSString *k = croUserKeys[i], *p = CromaticaUserDir(k), *label = nil, *glyph = nil, *fam;

      if (p == nil || [p isEqualToString: home] || [shown containsObject: p] || !croIsDir(p))
        continue;
      fam = CromaticaPlaceFamily(p, &label, &glyph);
      [places addObject: @[p, [p lastPathComponent], fam ?: @"ivory", [glyphs objectForKey: k], @"place"]];
      [shown addObject: p];
    }
  [sections addObject: @[@"Places", places]];

  for (NSArray *pin in croPinned())
    {
      NSString *p = [pin objectAtIndex: 0];
      if ([shown containsObject: p])
        continue;
      [shown addObject: p];
      [pins addObject: @[p, [pin objectAtIndex: 1], @"ivory", @"pin", @"pin"]];
    }
  if ([pins count])
    [sections addObject: @[@"Pinned", pins]];

  croMounts(devs, nets);
#ifndef _WIN32
  [devRows addObject: @[@"/", @"Computer", @"ivory", @"drive", @"device"]];
#endif
  for (NSArray *d in devs)
    [devRows addObject: @[[d objectAtIndex: 0], [d objectAtIndex: 1], @"ivory", @"drive", @"device"]];
  if ([devRows count])
    [sections addObject: @[@"Devices", devRows]];
  for (NSArray *n in nets)
    [netRows addObject: @[[n objectAtIndex: 0], [n objectAtIndex: 1], @"ivory", @"network", @"network"]];
  if ([netRows count])
    [sections addObject: @[@"Network", netRows]];
  return sections;
}
