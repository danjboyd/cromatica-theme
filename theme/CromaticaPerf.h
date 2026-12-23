/* SPDX-License-Identifier: LGPL-2.1-or-later
 * Copyright (C) 2026 The Cromatica authors */
/* Performance Dashboard signposts (tooling/perf-dashboard.md).
 * Built in with `make signposts=yes`; otherwise every macro is empty and
 * the theme has no dependency on libgsperf. With the dynamic header the
 * calls are no-ops unless gstrace is recording. */
#ifndef CROMATICA_PERF_H
#define CROMATICA_PERF_H

#if defined(CROMATICA_SIGNPOSTS)
#  ifndef GSP_SIGNPOST_DYNAMIC
#    define GSP_SIGNPOST_DYNAMIC 1
#  endif
#  include <os/signpost.h>
os_log_t CromaticaPerfLog(void);
#  define CRO_PERF_PREPARE()            ((void)gsp_signpost_prepare())
#  define CRO_PERF_BEGIN(name, ...)     os_signpost_interval_begin(CromaticaPerfLog(), OS_SIGNPOST_ID_EXCLUSIVE, name, ##__VA_ARGS__)
#  define CRO_PERF_END(name)            os_signpost_interval_end(CromaticaPerfLog(), OS_SIGNPOST_ID_EXCLUSIVE, name)
#else
#  define CRO_PERF_PREPARE()            ((void)0)
#  define CRO_PERF_BEGIN(name, ...)     ((void)0)
#  define CRO_PERF_END(name)            ((void)0)
#endif

#endif
