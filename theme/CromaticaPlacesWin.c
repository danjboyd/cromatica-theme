/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* CromaticaPlacesWin.c: the sidebar's places on Windows, in plain C so
 * <windows.h> never meets Objective-C's BOOL. Compiled everywhere; empty
 * outside Windows. CromaticaPlaces.m calls these through the sink.
 *
 *   places   the known folders (Desktop, Documents, Downloads, Music,
 *            Pictures, Videos)
 *   pinned   Quick Access folders
 *   devices  local drive letters, with their volume labels
 *   network  mapped network drives (and their \\server\share)
 *   recent   the Recent folder's shortcuts, resolved
 */

#include "CromaticaPlacesWin.h"

#ifdef _WIN32

#define COBJMACROS
#include <windows.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <knownfolders.h>
#include <winnetwk.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

static char *
croUTF8(const wchar_t *w)
{
  int n;
  char *s;

  if (w == NULL)
    return NULL;
  n = WideCharToMultiByte(CP_UTF8, 0, w, -1, NULL, 0, NULL, NULL);
  if (n <= 0)
    return NULL;
  s = malloc(n);
  if (s != NULL)
    WideCharToMultiByte(CP_UTF8, 0, w, -1, s, n, NULL, NULL);
  return s;
}

static wchar_t *
croWide(const char *s)
{
  int n;
  wchar_t *w;

  if (s == NULL)
    return NULL;
  n = MultiByteToWideChar(CP_UTF8, 0, s, -1, NULL, 0);
  if (n <= 0)
    return NULL;
  w = malloc(n * sizeof(wchar_t));
  if (w != NULL)
    MultiByteToWideChar(CP_UTF8, 0, s, -1, w, n);
  return w;
}

static void
croEmitW(CroPlaceSink sink, void *ctx, const char *section, const wchar_t *path,
         const wchar_t *label, const char *kind)
{
  char *p = croUTF8(path), *l = croUTF8(label);

  if (p != NULL)
    sink(ctx, section, p, l, kind);
  free(p);
  free(l);
}

/* COM for this call only; leave it alone if the thread already chose. */
static int
croCOMBegin(void)
{
  HRESULT hr = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED);
  return hr == S_OK || hr == S_FALSE;
}

static void
croKnownFolders(CroPlaceSink sink, void *ctx)
{
  static const struct { const KNOWNFOLDERID *id; const char *key; } kf[] = {
    { &FOLDERID_Desktop, "DESKTOP" },
    { &FOLDERID_Documents, "DOCUMENTS" },
    { &FOLDERID_Downloads, "DOWNLOAD" },
    { &FOLDERID_Music, "MUSIC" },
    { &FOLDERID_Pictures, "PICTURES" },
    { &FOLDERID_Videos, "VIDEOS" },
  };
  unsigned i;

  for (i = 0; i < sizeof(kf) / sizeof(kf[0]); i++)
    {
      PWSTR p = NULL;
      if (SUCCEEDED(SHGetKnownFolderPath(kf[i].id, KF_FLAG_DEFAULT, NULL, &p)) && p != NULL)
        {
          char *u = croUTF8(p);
          if (u != NULL)
            sink(ctx, "places", u, NULL, kf[i].key);
          free(u);
        }
      CoTaskMemFree(p);
    }
}

static void
croQuickAccess(CroPlaceSink sink, void *ctx)
{
  IShellItem *qa = NULL;
  IEnumShellItems *en = NULL;
  IShellItem *it = NULL;
  ULONG got = 0;

  if (FAILED(SHCreateItemFromParsingName(L"shell:::{679f85cb-0220-4080-b29b-5540cc05aab6}",
                                         NULL, &IID_IShellItem, (void **)&qa)))
    return;
  if (SUCCEEDED(IShellItem_BindToHandler(qa, NULL, &BHID_EnumItems, &IID_IEnumShellItems, (void **)&en)))
    {
      while (IEnumShellItems_Next(en, 1, &it, &got) == S_OK && got == 1)
        {
          SFGAOF a = 0;
          IShellItem_GetAttributes(it, SFGAO_FOLDER | SFGAO_FILESYSTEM, &a);
          if ((a & (SFGAO_FOLDER | SFGAO_FILESYSTEM)) == (SFGAO_FOLDER | SFGAO_FILESYSTEM))
            {
              PWSTR p = NULL, n = NULL;
              if (SUCCEEDED(IShellItem_GetDisplayName(it, SIGDN_FILESYSPATH, &p)))
                {
                  IShellItem_GetDisplayName(it, SIGDN_NORMALDISPLAY, &n);
                  croEmitW(sink, ctx, "pinned", p, n, "pin");
                }
              CoTaskMemFree(p);
              CoTaskMemFree(n);
            }
          IShellItem_Release(it);
          it = NULL;
        }
      IEnumShellItems_Release(en);
    }
  IShellItem_Release(qa);
}

static void
croDrives(CroPlaceSink sink, void *ctx)
{
  wchar_t buf[512], *d;
  DWORD n = GetLogicalDriveStringsW(sizeof(buf) / sizeof(buf[0]) - 1, buf);

  if (n == 0 || n >= sizeof(buf) / sizeof(buf[0]))
    return;
  for (d = buf; *d; d += wcslen(d) + 1)
    {
      UINT t = GetDriveTypeW(d);
      wchar_t label[MAX_PATH + 1] = L"", title[MAX_PATH + 8];

      if (t == DRIVE_REMOTE)
        {
          wchar_t local[3] = { d[0], L':', 0 }, remote[MAX_PATH + 1];
          DWORD rl = MAX_PATH;
          if (WNetGetConnectionW(local, remote, &rl) == NO_ERROR)
            _snwprintf(title, sizeof(title) / sizeof(title[0]), L"%ls (%lc:)", remote, d[0]);
          else
            _snwprintf(title, sizeof(title) / sizeof(title[0]), L"%lc:", d[0]);
          title[sizeof(title) / sizeof(title[0]) - 1] = 0;
          croEmitW(sink, ctx, "network", d, title, "network");
          continue;
        }
      if (t != DRIVE_FIXED && t != DRIVE_REMOVABLE && t != DRIVE_CDROM && t != DRIVE_RAMDISK)
        continue;
      /* an empty card reader or DVD drive has no volume: skip it rather
         than wait on it */
      if (!GetVolumeInformationW(d, label, MAX_PATH + 1, NULL, NULL, NULL, NULL, 0))
        {
          if (t != DRIVE_FIXED)
            continue;
          label[0] = 0;
        }
      if (label[0])
        _snwprintf(title, sizeof(title) / sizeof(title[0]), L"%ls (%lc:)", label, d[0]);
      else
        _snwprintf(title, sizeof(title) / sizeof(title[0]), L"%lc:", d[0]);
      title[sizeof(title) / sizeof(title[0]) - 1] = 0;
      croEmitW(sink, ctx, "devices", d, title, "device");
    }
}

void
croWinPlaces(CroPlaceSink sink, void *ctx)
{
  int com = croCOMBegin();

  croKnownFolders(sink, ctx);
  croQuickAccess(sink, ctx);
  croDrives(sink, ctx);
  if (com)
    CoUninitialize();
}

/* The Recent folder holds shortcuts; resolve each, newest first. */
typedef struct { FILETIME t; wchar_t *path; } CroRecent;

static int
croRecentCmp(const void *a, const void *b)
{
  return -CompareFileTime(&((const CroRecent *)a)->t, &((const CroRecent *)b)->t);
}

int
croWinRecent(CroPlaceSink sink, void *ctx, int max)
{
  PWSTR dir = NULL;
  wchar_t pat[MAX_PATH + 8];
  WIN32_FIND_DATAW fd;
  HANDLE h;
  CroRecent *all = NULL;
  int n = 0, cap = 0, emitted = 0, i, com = croCOMBegin();
  IShellLinkW *sl = NULL;
  IPersistFile *pf = NULL;

  if (FAILED(SHGetKnownFolderPath(&FOLDERID_Recent, KF_FLAG_DEFAULT, NULL, &dir)) || dir == NULL)
    goto done;
  _snwprintf(pat, sizeof(pat) / sizeof(pat[0]), L"%ls\\*.lnk", dir);
  pat[sizeof(pat) / sizeof(pat[0]) - 1] = 0;
  h = FindFirstFileW(pat, &fd);
  if (h == INVALID_HANDLE_VALUE)
    goto done;
  do
    {
      size_t len = wcslen(dir) + wcslen(fd.cFileName) + 2;
      if (n == cap)
        {
          CroRecent *grown;
          cap = cap ? cap * 2 : 64;
          grown = realloc(all, cap * sizeof(CroRecent));
          if (grown == NULL)
            break;
          all = grown;
        }
      all[n].t = fd.ftLastWriteTime;
      all[n].path = malloc(len * sizeof(wchar_t));
      if (all[n].path == NULL)
        break;
      _snwprintf(all[n].path, len, L"%ls\\%ls", dir, fd.cFileName);
      all[n].path[len - 1] = 0;
      n++;
    }
  while (FindNextFileW(h, &fd));
  FindClose(h);
  qsort(all, n, sizeof(CroRecent), croRecentCmp);
  if (FAILED(CoCreateInstance(&CLSID_ShellLink, NULL, CLSCTX_INPROC_SERVER, &IID_IShellLinkW, (void **)&sl))
      || FAILED(IShellLinkW_QueryInterface(sl, &IID_IPersistFile, (void **)&pf)))
    goto done;
  for (i = 0; i < n && emitted < max; i++)
    {
      wchar_t target[MAX_PATH + 1];
      DWORD at;

      if (FAILED(IPersistFile_Load(pf, all[i].path, STGM_READ)))
        continue;
      if (IShellLinkW_GetPath(sl, target, MAX_PATH + 1, NULL, SLGP_RAWPATH) != S_OK)
        continue;
      /* files only (Recent lists folders too), and only ones still there */
      at = GetFileAttributesW(target);
      if (at == INVALID_FILE_ATTRIBUTES || (at & FILE_ATTRIBUTE_DIRECTORY))
        continue;
      croEmitW(sink, ctx, "recent", target, NULL, "recent");
      emitted++;
    }
done:
  if (pf != NULL)
    IPersistFile_Release(pf);
  if (sl != NULL)
    IShellLinkW_Release(sl);
  for (i = 0; i < n; i++)
    free(all[i].path);
  free(all);
  CoTaskMemFree(dir);
  if (com)
    CoUninitialize();
  return emitted;
}

/* Explorer's own verbs: pin to and unpin from Quick Access. */
int
croWinPin(const char *path, int pin)
{
  wchar_t *w = croWide(path);
  SHELLEXECUTEINFOW sei;
  int ok, com = croCOMBegin();

  if (w == NULL)
    return 0;
  memset(&sei, 0, sizeof(sei));
  sei.cbSize = sizeof(sei);
  sei.fMask = SEE_MASK_INVOKEIDLIST | SEE_MASK_FLAG_NO_UI;
  sei.lpVerb = pin ? L"pintohome" : L"unpinfromhome";
  sei.lpFile = w;
  sei.nShow = SW_HIDE;
  ok = ShellExecuteExW(&sei) ? 1 : 0;
  free(w);
  if (com)
    CoUninitialize();
  return ok;
}

#else

/* a translation unit must declare something */
int croPlacesWinUnused;

#endif
