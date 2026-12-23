/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaMotion.h - MOT-05 window transitions (PR-01: subtle, nothing flashy).
 *
 * Fades a window's alpha with an ease-out curve. On X11 the alpha is
 * _NET_WM_WINDOW_OPACITY, applied by the compositor; without one the
 * window simply appears, which is also the reduced-motion result. The
 * timer runs in the default, modal-panel and event-tracking modes (menus
 * track in the last), and stops itself at the end (ST-08: idle stays idle).
 */
#import <AppKit/AppKit.h>

@interface CromaticaMotion : NSObject
/* YES when the user asked for no motion: the CromaticaReduceMotion
 * default, or GNOME's enable-animations off (read once, in the background). */
+ (BOOL) reduceMotion;
/* Pop-up open motion (the app menu, and the sleeve pop-up list): the fade
   length in seconds (0: instant) and how far the rows drop, in points.
   CromaticaMenuOpenDuration (ms, default 200, Daniel 2026-12-23) and
   CromaticaMenuOpenDrop (pt, default 6), both in Theme Settings. */
+ (NSTimeInterval) menuOpenDuration;
+ (CGFloat) menuOpenDrop;
/* Start reading the system setting in the background (theme activation). */
+ (void) prefetchSystemSetting;
/* Fade window from alpha 0 to 1 over ms milliseconds, ease-out. Starting
 * a new fade on a window replaces any fade already running on it. */
+ (void) fadeInWindow: (NSWindow *)window duration: (NSTimeInterval)ms;
/* The same, starting offset by `settle` and easing it to zero (MOT-05a). */
+ (void) fadeInWindow: (NSWindow *)window duration: (NSTimeInterval)ms settle: (NSSize)settle;
/* MOT-05d: a borderless snapshot of window fades out over ms and goes
 * away, so the real window can be ordered out at once (no state held). */
+ (void) fadeOutSnapshotOfWindow: (NSWindow *)window duration: (NSTimeInterval)ms;
@end
