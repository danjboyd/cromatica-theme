/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaPlaces: where the Open and Save panels' sidebar finds its
 * places (PLC, DLG-04). Plain data, no drawing.
 *
 * Linux / BSD: the XDG user folders (user-dirs.dirs), GNOME's pinned
 * folders (gtk-3.0/bookmarks, shared with Files), mounted drives and
 * network shares (the mount table and gvfs), and recent files
 * (recently-used.xbel).
 * Windows: the known folders, Quick Access, drive letters and mapped
 * network drives, and the Recent folder (CromaticaPlacesWin.c).
 */

#import <Foundation/Foundation.h>

/* The folder for an XDG key (DESKTOP, DOCUMENTS, DOWNLOAD, MUSIC,
 * PICTURES, VIDEOS), following user-dirs.dirs, or its usual name in the
 * home folder; nil when the user turned it off (set it to $HOME). */
NSString *CromaticaUserDir(NSString *key);

/* The sidebar's sections, in order: each @[heading, rows]; a row is
 * @[path, title, family, glyph, kind], kind one of place, recent, pin,
 * device, network. Empty sections are left out. */
NSArray *CromaticaPlacesSections(void);

/* Recent files, newest first, that still exist (at most max). */
NSArray *CromaticaRecentFiles(NSUInteger max);

/* Pin or unpin a folder (GNOME's bookmarks; Quick Access on Windows). */
BOOL CromaticaPinFolder(NSString *path);
BOOL CromaticaUnpinFolder(NSString *path);
