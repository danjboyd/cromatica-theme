/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaWindowSystem.h: what the window chrome asks of the window system.
 * X11 answers in CromaticaWindow.m, Windows in CromaticaWindowWin.m. */
#import <AppKit/AppKit.h>

/* Hand a move or resize to the window manager; NO leaves it to GNUstep. */
BOOL croWMMoveResize(NSWindow *w, int direction);
/* 1 if the left button is down, 0 if not, -1 if nobody can say. */
int croButtonDown(void);
/* Push what was drawn to the screen before a loop waits. */
void croXFlush(void);
BOOL croWMIsMaximized(NSWindow *w);
/* NO if the window manager can't: the caller zooms the window itself. */
BOOL croWMToggleMaximized(NSWindow *w);
/* Whether a menu window's cleared corners show what's behind it. */
BOOL croMenuCanCutCorners(NSWindow *w);
/* YES if the backend draws a shadow margin around the window, with its
 * size at the left, right, top and bottom in pixels. */
BOOL croWMShadow(NSWindow *w, unsigned long extents[4]);
#ifdef _WIN32
/* A function of the program or of any library it has loaded: Windows has
 * no dlsym(RTLD_DEFAULT, ...). */
void *croFindFunction(const char *name);
#endif
