#!/usr/bin/env python3
# SPDX-License-Identifier: LGPL-2.1-or-later
# Copyright (C) 2026 The Cromatica authors
"""splice-pending.py PACK FRAGMENT OUT: a test pack with a pending fragment
(Resources/Trellis/pending/*.trellis.in) spliced in: its CSS before the
first `  .tr-row-list {` rule, its components before <component name="badge">."""
import sys
pack, frag, out = sys.argv[1:4]
s = open(pack).read(); f = open(frag).read()
css = f.split("<!-- CSS -->", 1)[1].split("<!-- COMPONENT -->", 1)[0]
comp = f.split("<!-- COMPONENT -->", 1)[1]
a = "  .tr-row-list {"; b = '<component name="badge"'
assert a in s and b in s
s = s.replace(a, css.rstrip("\n") + "\n" + a, 1).replace(b, comp.strip() + "\n" + b, 1)
open(out, "w").write(s)
