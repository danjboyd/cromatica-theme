#!/usr/bin/env python3
# SPDX-License-Identifier: LGPL-2.1-or-later
# Copyright (C) 2026 The Cromatica authors
"""VER-30 / VER-31 contrast audit for Cromatica, light and dark.

Reads the generated colour lists (Resources/CromaticaColors*.plist) and
surface states (Resources/CromaticaStates*.plist), measures WCAG 2 contrast
for every label-on-plane and text-on-surface pair the theme draws, and writes
review/contrast.md. Colours with alpha are composited over their background.

Thresholds (SPEC VER-30): text >= 4.5:1, non-text (focus ring, field border)
>= 3:1. VER-31: light labels on saffron normal/selected and on hover planes
are the owner's choice (CON-01): reported, not failed.

Exit status 1 if any dark pair, or any light pair outside CON-01, fails.
Run from theme/: python3 -I tools/contrast.py
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
REPO = os.path.dirname(ROOT)


def parse_colors(name):
    txt = open(os.path.join(ROOT, "Resources", name)).read()
    return dict(re.findall(r'(\w+) = "(#[0-9A-Fa-f]+)";', txt))


def parse_states(name):
    txt = open(os.path.join(ROOT, "Resources", name)).read()
    out = {}
    for fam, body in re.findall(r"(\w+) = \{\n(.*?)\n  \};", txt, re.S):
        out[fam] = {st: dict(re.findall(r'(\w+) = "([^"]+)"', v))
                    for st, v in re.findall(r"(\w+) = \{ (.*?) \};", body)}
    return out


def rgba(h):
    h = h.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    a = int(h[6:8], 16) / 255 if len(h) == 8 else 1.0
    return r, g, b, a


def over(fg, bg):
    r, g, b, a = rgba(fg)
    R, G, B, _ = rgba(bg)
    return (r * a + R * (1 - a), g * a + G * (1 - a), b * a + B * (1 - a))


def lum(c):
    def ch(v):
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(v) for v in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def ratio(fg, bg):
    a, b = lum(over(fg, bg)), lum(over(bg, "#000000"))
    hi, lo = max(a, b), min(a, b)
    return (hi + 0.05) / (lo + 0.05)


# Light labels the owner chose despite contrast (CON-01, INT-03d): reported only.
CON01 = {("saffron", "normal"), ("saffron", "selected"), ("petrol", "hover"),
         ("olive", "hover"), ("cinnabar", "hover")}

TEXT_PAIRS = [  # (label, foreground key, background key, minimum)
    ("body text on content", "croInk", "croContent", 4.5),
    ("body text on canvas", "croInk", "croCanvas", 4.5),
    ("body text on window chrome", "croInk", "croWindow", 4.5),
    ("body text on sidebar", "croInk", "croSidebar", 4.5),
    ("text in a field", "croInk", "croField", 4.5),
    ("text in a read-only field", "croInk", "croFieldReadOnly", 4.5),
    ("menu item text", "croInk", "croMenu", 4.5),
    ("menu item text, hot row", "selectedMenuItemTextColor", "croMenuHot", 4.5),
    ("selected row text", "croHighlightText", "croHighlight", 4.5),
    # a selected list row's subtitle and meta (the pack's
    # --tr-cro-highlight-secondary): 4.47 light, 4.19 dark before 2026-12-30
    ("secondary text on the selection", "croHighlightSecondary", "croHighlight", 4.5),
    ("secondary text on content", "secondaryLabelColor", "croContent", 4.5),
    ("secondary text on window chrome", "secondaryLabelColor", "croWindow", 4.5),
    ("muted text on content", "croMuted", "croContent", 4.5),
    # small muted captions on tinted surfaces (Vault's sign-in names on the
    # sidebar, password-manager 2026-12-29): 4.21 on the sidebar at #5E6C6E
    ("muted text on sidebar", "croMuted", "croSidebar", 4.5),
    ("muted text on window chrome", "croMuted", "croWindow", 4.5),
    ("muted text on petrol tint", "croMuted", "croPetrolTint", 4.5),
    ("muted text on card head", "croMuted", "croCardHead", 4.5),
    ("muted text on inspector", "croMuted", "croInspector", 4.5),
    ("secondary text on sidebar", "secondaryLabelColor", "croSidebar", 4.5),
    ("link on content", "croLink", "croContent", 4.5),
    ("error text on content", "croErrorText", "croContent", 4.5),
    ("error text on chrome", "croErrorText", "croWindow", 4.5),
    ("success text on content", "croSuccessText", "croContent", 4.5),
    ("success text on chrome", "croSuccessText", "croWindow", 4.5),
    ("warning text on content", "croWarningText", "croContent", 4.5),
    ("error border on content", "croErrorBorder", "croContent", 3.0),
    ("tooltip text", "toolTipTextColor", "toolTipColor", 4.5),
    ("header text", "headerTextColor", "headerColor", 4.5),
    ("focus ring against content (non-text)", "croFocus", "croContent", 3.0),
    ("focus ring against window chrome (non-text)", "croFocus", "croWindow", 3.0),
]


# surfaces a transparent Trellis <tokens> field's hint can sit on; keep in
# step with gen-tokens.py's HINT_SURFACES
HINT_SURFACES = ("croField", "croContent", "croWindow", "croSheet", "croSidebar", "croInspector",
                 "croHeaderTop", "croHeaderBottom", "croToolbarTop", "croToolbarBottom")


def placeholder(colors, need):
    """The field hint as CromaticaPlaceholder.m draws it: ink from 55% up
    in 1% steps until `need` over the field, unless the stock placeholder
    colour (disabledControlTextColor) already has more."""
    ink, field = colors["croInk"][:7], colors["croField"]
    a = 0.55
    while a < 1.0 and ratio("%s%02X" % (ink, round(a * 255)), field) < need:
        a += 0.01
    mine = "%s%02X" % (ink, round(min(a, 1.0) * 255))
    stock = colors.get("disabledControlTextColor")
    if stock and ratio(stock, field) >= ratio(mine, field):
        return stock
    return mine


def audit(appearance, colors, states, text_need=4.5):
    """text_need: 4.5 normally, 7 for TOK-13 high contrast (item 3), where
    every miss is a FAIL: the high-contrast sets are generated, not normative."""
    rows, fails, reported, findings = [], [], [], []
    # the hint in an empty field: raised above TOK-03.tertiary's 50-55%
    # where the field needs it (the lead, 2027-01-01, aimanager's 2.35:1)
    drawn = placeholder(colors, text_need)
    colors = dict(colors, croPlaceholder=drawn)
    # placeholderTextColor in the colour list (Trellis 0.14.10's hints): the
    # hook's ink, never lighter than the hook draws, and at text_need over
    # the field and every surface a transparent Trellis <tokens> field can
    # sit on (gen-tokens.py's HINT_SURFACES). Generated, so a miss is a
    # FAIL in every appearance, light included, and so is a missing key.
    key = colors.get("placeholderTextColor")
    if key is None:
        fails.append("placeholderTextColor missing")
    else:
        if key[:7].upper() != drawn[:7].upper() or int((key + "FF")[7:9], 16) < int((drawn + "FF")[7:9], 16):
            fails.append("placeholderTextColor %s is lighter than, or not, the drawn hint %s" % (key, drawn))
        for bg in HINT_SURFACES:
            r = ratio(key, colors[bg])
            ok = r >= text_need
            rows.append(("Trellis hint (placeholderTextColor) on %s" % bg, key, colors[bg], r, text_need,
                         "pass" if ok else "FAIL"))
            if not ok:
                fails.append("Trellis hint on %s (%.2f)" % (bg, r))
    for label, fg, bg, need in TEXT_PAIRS + [("placeholder (hint) in a field", "croPlaceholder", "croField", 4.5)]:
        need = text_need if need >= 4.5 else need
        r = ratio(colors[fg], colors[bg])
        ok = r >= need
        light_token = appearance == "light"
        rows.append((label, colors[fg], colors[bg], r, need,
                     "pass" if ok else ("FINDING (normative token)" if light_token else "FAIL")))
        if not ok and light_token:
            findings.append("%s (%.2f)" % (label, r))
        elif not ok:
            fails.append(label)
    for fam, sts in states.items():
        for st, v in sts.items():
            if st == "disabled":
                continue   # disabled labels are exempt (WCAG 1.4.3)
            worst = min(ratio(v["label"], v[k]) for k in ("top", "mid", "bottom"))
            con01 = appearance == "light" and (fam, st) in CON01
            ok = worst >= text_need
            status = "pass" if ok else ("CON-01 (owner's choice)" if con01
                                        else ("FINDING (normative token)" if appearance == "light" else "FAIL"))
            rows.append(("label on %s %s (worst stop)" % (fam, st), v["label"], v["mid"], worst, text_need, status))
            if not ok and con01:
                reported.append("%s %s" % (fam, st))
            elif not ok and appearance == "light":
                findings.append("label on %s %s (%.2f)" % (fam, st, worst))
            elif not ok:
                fails.append("label on %s %s" % (fam, st))
    return rows, fails, reported, findings


def main():
    out = ["# Cromatica contrast audit (VER-30 / VER-31)", "",
           "Generated by `theme/tools/contrast.py` from the generated colour lists and surface states. "
           "WCAG 2 contrast; colours with alpha are composited over their background. "
           "Text needs 4.5:1 (7:1 in high contrast, TOK-13), non-text 3:1. Disabled labels are exempt.", ""]
    total_fail = 0
    for appearance, cfile, sfile, hcfile in (
            ("light", "CromaticaColors.plist", "CromaticaStates.plist", None),
            ("dark", "CromaticaColors-dark.plist", "CromaticaStates-dark.plist", None),
            ("light, accessible labels (TOK-11)", "CromaticaColors.plist", "CromaticaStates-a11y.plist",
             "CromaticaColors-a11y.plist"),
            ("high contrast light", "CromaticaColors.plist", "CromaticaStates-hc.plist", "CromaticaColors-hc.plist"),
            ("high contrast dark", "CromaticaColors-dark.plist", "CromaticaStates-hc-dark.plist",
             "CromaticaColors-hc-dark.plist")):
        colors = parse_colors(cfile)
        if hcfile:
            colors.update(parse_colors(hcfile))
        rows, fails, reported, findings = audit(appearance, colors, parse_states(sfile),
                                                7.0 if hcfile and "high" in appearance else 4.5)
        total_fail += len(fails)
        out += ["## %s" % appearance[0].upper() + appearance[1:], "",
                "**%d pairs, %d fail%s.**" % (len(rows), len(fails),
                                              "" if not reported else
                                              "; %d below 4.5:1 by the owner's CON-01 label rule (reported; the TOK-11 accessible labels setting fixes them)" % len(reported)),
                "", "| Pair | Foreground | Background | Ratio | Needs | Result |", "|---|---|---|---|---|---|"]
        for label, fg, bg, r, need, status in rows:
            out.append("| %s | `%s` | `%s` | %.2f | %.1f | %s |" % (label, fg, bg, r, need, status))
        if findings:
            out += ["", "**Findings for the owner** (light values come from the normative token JSON, "
                    "so they are not changed here):", ""] + ["- %s" % f for f in findings]
        out.append("")
        for f in findings:
            print("  FINDING", f)
        print("%s: %d pairs, %d fail, %d CON-01" % (appearance, len(rows), len(fails), len(reported)))
        for f in fails:
            print("  FAIL", f)
    os.makedirs(os.path.join(REPO, "review"), exist_ok=True)
    open(os.path.join(REPO, "review", "contrast.md"), "w").write("\n".join(out))
    return 1 if total_fail else 0


sys.exit(main())
