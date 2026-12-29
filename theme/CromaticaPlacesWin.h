/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaPlacesWin.h: the Windows sources of the sidebar's places, in C.
 */

#ifndef CROMATICA_PLACES_WIN_H
#define CROMATICA_PLACES_WIN_H

/* section: places (kind is the XDG key), pinned, devices, network,
 * recent; path and label are UTF-8; label may be NULL. */
typedef void (*CroPlaceSink)(void *ctx, const char *section, const char *path,
                             const char *label, const char *kind);

#ifdef _WIN32
void croWinPlaces(CroPlaceSink sink, void *ctx);
int croWinRecent(CroPlaceSink sink, void *ctx, int max);
int croWinPin(const char *path, int pin);
#endif

#endif
