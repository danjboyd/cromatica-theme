/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaWindowWin.m: CromaticaWindowSystem.h for GNUstep's Windows
 * backend. Compiled everywhere; empty outside Windows.
 *
 * Known limits: menu corners are square, since the backend's windows have
 * no alpha channel, and there's no shadow margin to resize from. */
#import "CromaticaWindowSystem.h"
#import "CromaticaWindow.h"

#ifdef _WIN32

#import <GNUstepGUI/GSDisplayServer.h>
#include <windows.h>
#include <psapi.h>

BOOL
croMenuCanCutCorners(NSWindow *w)
{
  (void)w;
  return NO;
}

BOOL
croWMShadow(NSWindow *w, unsigned long extents[4])
{
  (void)w;
  (void)extents;
  return NO;
}

/* The backend knows a menu window by its level. */
void
CromaticaMarkMenuWindow(NSWindow *w, BOOL dropdown)
{
  (void)w;
  (void)dropdown;
}

/* GNUstep's own loops do it: Windows' would need a frame of its own. */
BOOL
croWMMoveResize(NSWindow *w, int direction)
{
  (void)w;
  (void)direction;
  return NO;
}

int
croButtonDown(void)
{
  /* It asks about the real button, before left and right are swapped. */
  int button = GetSystemMetrics(SM_SWAPBUTTON) ? VK_RBUTTON : VK_LBUTTON;

  return (GetAsyncKeyState(button) & 0x8000) != 0;
}

void
croXFlush(void)
{
  GdiFlush();
}

BOOL
croWMIsMaximized(NSWindow *w)
{
  if (w == nil || [w windowNumber] <= 0)
    return NO;
  return IsZoomed((HWND)[GSCurrentServer() windowDevice: [w windowNumber]]) != 0;
}

BOOL
croWMToggleMaximized(NSWindow *w)
{
  (void)w;
  return NO;
}

void *
croFindFunction(const char *name)
{
  HMODULE all[512];
  DWORD size = 0;
  void *f = NULL;

  /* K32EnumProcessModules in kernel32 since Windows 7, so no psapi.dll. */
  if (EnumProcessModules(GetCurrentProcess(), all, sizeof all, &size))
    for (DWORD i = 0; f == NULL && i < size / sizeof *all && i < 512; i++)
      f = (void *)GetProcAddress(all[i], name);
  return f;
}

#endif
