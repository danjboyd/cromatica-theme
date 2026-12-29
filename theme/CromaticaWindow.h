/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaWindow: the window chrome (WIN-01..06); see CromaticaWindow.m. */
#import <Foundation/Foundation.h>

/* YES where GNUstep draws its own decorations and the chrome isn't
 * switched off (-CromaticaStockWindowChrome YES). */
BOOL CromaticaUsesOwnDecorations(void);
Class CromaticaWindowDecoratorClass(void);
/* The same decision from the defaults alone, for use before the display
 * server exists (the theme's GSThemeDomain). */
BOOL CromaticaChromeExpected(void);

/* Theme activation: F10 opens the application menu (MNU-01). */
void CromaticaWindowActivate(void);
/* Before a menu window maps: tell the WM it is a menu ("dropdown" for
 * lists that hang from a control or the plane, "popup" for context
 * menus). libs-back types every NSPopUpMenuWindowLevel window as a
 * dialog, which GNOME Shell scales open from its centre. */
void CromaticaMarkMenuWindow(NSWindow *w, BOOL dropdown);
/* MNU-01/02: cut a menu view's corners (radius 3; the top-left square
 * for attached lists) and draw its 1 pt border, or a square border where
 * cut corners can't show (no compositor, or no alpha). openTop: no
 * border along the top (the app menu, attached to the plane). */
void CromaticaMenuShape(NSView *v, BOOL squareTopLeft, NSColor *border, BOOL openTop);
void CromaticaWindowDeactivate(void);

/* CMP-09 path bar (CromaticaPath.m). */
void CromaticaPathActivate(void);
void CromaticaPathDeactivate(void);
BOOL CromaticaPathHitsSegment(NSPathControl *pcv, NSPoint p);
/* An ART-02 glyph (16 x 16 viewBox) centred at c; a folder for unknown
 * names. The place family of a folder (PLC: Home petrol, Documents olive,
 * Downloads aubergine, Pictures saffron, Trash cinnabar), or nil. */
void CromaticaDrawGlyph(NSString *name, NSPoint c, BOOL flipped, NSColor *colour);
NSString *CromaticaPlaceFamily(NSString *path, NSString **label, NSString **glyph);
/* CMP-31: the family of a file kind by extension, or nil. */
NSString *CromaticaKindFamily(NSString *ext);
/* OPEN-06 / DLG-03: the Cromatica Open and Save panels. */
Class CromaticaOpenPanelClass(void);
Class CromaticaSavePanelClass(void);
void CromaticaFilePanelActivate(void);
void CromaticaFilePanelDeactivate(void);
void CromaticaAlertActivate(void);
void CromaticaAlertDeactivate(void);
void CromaticaTokenActivate(void);
/* APP-01..06: the application's identity family ("petrol", ...) and its
   capitalised colour-name form ("Petrol") */
NSString *CromaticaAppFamily(void);
NSString *CromaticaAppFamilyKey(void);
NSString *CromaticaContentFamily(void);
NSString *CromaticaAppCategory(void);
void CromaticaIdentityActivate(void);
void CromaticaIdentityDeactivate(void);
void CromaticaTokenDeactivate(void);
void CromaticaKindsActivate(void);
void CromaticaKindsDeactivate(void);
