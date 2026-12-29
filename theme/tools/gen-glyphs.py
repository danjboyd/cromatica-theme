#!/usr/bin/env python3
# SPDX-License-Identifier: LGPL-2.1-or-later
# Copyright (C) 2026 The Cromatica authors
"""Generate Cromatica's checkbox and radio glyphs (CMP-18, CMP-19) as
multi-resolution TIFFs in Resources/ThemeImages, from the same token
ramps the painter uses (cromatica-tokens.json familyStates).

GNUstep resolves NSSwitch / NSHighlightedSwitch / NSRadioButton /
NSHighlightedRadioButton to common_SwitchOff/On and common_RadioOff/On in
the theme's ThemeImages folder. Each TIFF holds a 16 px and a 64 px rep.

Needs rsvg-convert (librsvg2-bin) and ImageMagick. Run from theme/:
    python3 -I tools/gen-glyphs.py
"""
import json, os, subprocess, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
T = json.load(open(os.path.join(HERE, "cromatica-tokens.json")))
OUT = os.path.join(ROOT, "Resources", "ThemeImages")
ON_COLOUR = "#FFFDF6"


def hex6(v):
    """Token colours may carry alpha (#RRGGBBAA); glyph ramps use RGB."""
    return v[:7]


def dark_states():
    """The dark ramps gen-tokens wrote (Resources/CromaticaStates-dark.plist)."""
    import re
    txt = open(os.path.join(ROOT, "Resources", "CromaticaStates-dark.plist")).read()
    out = {}
    for fam, body in re.findall(r"(\w+) = \{\n(.*?)\n  \};", txt, re.S):
        out[fam] = {st: dict(re.findall(r'(\w+) = "([^"]+)"', v))
                    for st, v in re.findall(r"(\w+) = \{ (.*?) \};", body)}
    return out


DARK = False
DARK_STATES = None


def ramp(fam, state="normal"):
    s = (DARK_STATES if DARK else T["familyStates"])[fam][state]
    return hex6(s["top"]), hex6(s["mid"]), hex6(s["bottom"])


def grad(gid, fam, state="normal"):
    top, mid, bot = ramp(fam, state)
    return ('<linearGradient id="%s" x1="0" y1="0" x2="0" y2="1">'
            '<stop offset="0" stop-color="%s"/><stop offset=".55" stop-color="%s"/>'
            '<stop offset="1" stop-color="%s"/></linearGradient>' % (gid, top, mid, bot))


# Shared surface treatment (SUR-01 at glyph scale): a soft drop shadow, the
# ramp, a light top band and a darker bottom band, clipped to the shape.
SHADOW = ('<filter id="sh" x="-20%" y="-20%" width="140%" height="150%">'
          '<feDropShadow dx="0" dy="0.6" stdDeviation="0.5" flood-color="#3B3024" flood-opacity=".30"/>'
          '</filter>')


def surface(shape, fam, rim):
    light = (".18" if DARK else ".70") if fam == "ivory" else ".26"
    shade = ".10" if fam == "ivory" else ".18"
    rim_colour = "#E9EEEA" if DARK else "#172C30"
    return (
        '<defs>%s%s<clipPath id="c">%s</clipPath></defs>'
        '<g filter="url(#sh)">%s</g>'
        '<g clip-path="url(#c)">'
        '<rect x="0" y="0" width="16" height="1.6" fill="#FFF6E2" fill-opacity="%s"/>'
        '<rect x="0" y="14" width="16" height="2" fill="#000" fill-opacity="%s"/>'
        '</g>%s'
    ) % (grad("g", fam), SHADOW, shape % 'fill="#000"', shape % 'fill="url(#g)"',
         light, shade,
         (shape % ('fill="none" stroke="%s" stroke-opacity=".22" stroke-width=".8"' % rim_colour)) if rim else "")


def surface_inactive(shape, fam):
    """INA-01: the family's muted inactive ramp (TOK-06f), flat: no top
    light or bottom shade band. The drop shadow stays, so the control
    keeps its place and size."""
    return ('<defs>%s%s</defs><g filter="url(#sh)">%s</g>'
            % (grad("g", fam, "inactive"), SHADOW, shape % 'fill="url(#g)"'))


def inactive_label(fam):
    return hex6((DARK_STATES if DARK else T["familyStates"])[fam]["inactive"]["label"])


# CMP-18: 16 x 16 compact silhouette (GEO-02: equal corners, 2.6).
BOX = '<rect x="0.9" y="0.6" width="14.2" height="14.2" rx="2.6" ry="2.6" %s/>'
CHECK = ('<polyline points="3.8,8.8 6.8,11.8 12.2,5.4" fill="none" stroke="%s" '
         'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>' % ON_COLOUR)
# CMP-19: 16 x 16 circle, never the silhouette; dot radius 3.5.
DISC = '<circle cx="8" cy="7.7" r="7.1" %s/>'
DOT = '<circle cx="8" cy="7.7" r="3.5" fill="%s"/>' % ON_COLOUR

def glyphs():
  return {
    "common_SwitchOff": surface(BOX, "ivory", True),
    "common_SwitchOn": surface(BOX, "petrol", False) + CHECK,
    "common_RadioOff": surface(DISC, "ivory", True),
    "common_RadioOn": surface(DISC, "petrol", False) + DOT,
    # INA-01: checked controls in an inactive window, swapped in at draw
    # time by the theme (croButtonImage): muted, flat, ink mark.
    "common_SwitchOn-inactive": surface_inactive(BOX, "petrol")
        + CHECK.replace(ON_COLOUR, inactive_label("petrol")),
    "common_RadioOn-inactive": surface_inactive(DISC, "petrol")
        + DOT.replace(ON_COLOUR, inactive_label("petrol")),
    # CMP-10: the opener chevron is drawn by the theme on the petrol region;
    # the stock popup nibble becomes transparent, NIBBLE_W wide, so the cell
    # reserves the opener's width and a title never runs under it.
    "common_Nibble": "",
    # CMP-11: a pull-down's opener is the same theme-drawn chevron, so the
    # stock arrow becomes the same clear spacer.
    "common_3DArrowDown": "",
    # WIN-03: the toolbar's overflow mark is the "More" pull-down's icon.
    # ART-02 names `more` without a path; three dots in the glyph stroke
    # style, ink at 74% (spec-map gap, flagged for review).
    "common_ToolbarClippedItemsMark":
        '<path d="M3.5 8h.01M8 8h.01M12.5 8h.01" fill="none" stroke="%s" '
        'stroke-opacity=".74" stroke-width="2.2" stroke-linecap="round"/>'
        % ("#E9EEEA" if DARK else "#172C30"),
    # DLG-03: the file panels' Home, Mount and Unmount buttons. Home is
    # ART-02 `home`; ART-02 has no mount or eject, so these two are
    # proposals in the same stroke style (spec-map gap, flagged for review).
    "common_Home": stroke_glyph("M2.5 7.5 8 2.5l5.5 5M4 6.3v7.2h8V6.3"),
    "common_Mount": stroke_glyph("M2.5 10h11v3.5h-11zM8 2.5v5M5.5 5 8 7.5 10.5 5M11 11.75h.01"),
    "common_Unmount": stroke_glyph("M3 9.5h10L8 3.5zM3 12.5h10"),
    # CMP-15: NSSearchFieldCell's search and clear buttons. Search is
    # ART-02 `search`; the clear button uses ART-02 `wclose`, drawn smaller.
    "GSSearch": stroke_glyph("M7 2.5a4.5 4.5 0 1 0 .01 0M10.3 10.3 13.5 13.5"),
    "GSStop": stroke_glyph("M5.25 5.25l5.5 5.5M10.75 5.25l-5.5 5.5"),
    # CMP-26: the 12 pt sort chevron in a table header (NSTableHeaderCell
    # asks for NSAscendingSortIndicator / NSDescendingSortIndicator, which
    # GNUstep doesn't ship); stroke 1.6, ink 74%, centred in the 16 box
    "GSSortAscending": stroke_glyph("M2.5 10.5l5.5-5.5 5.5 5.5", 1.8),
    "GSSortDescending": stroke_glyph("M2.5 5.5l5.5 5.5 5.5-5.5", 1.8),
  }


def stroke_glyph(d, w=1.5):
    return ('<path d="%s" fill="none" stroke="%s" stroke-opacity=".74" stroke-width="%g" '
            'stroke-linecap="round" stroke-linejoin="round"/>' % (d, "#E9EEEA" if DARK else "#172C30", w))


# ART-03 large folder (two planes) and ART-04 large file glyph, for the
# workspace icons GNUstep looks up (NSFolder -> common_Folder, the place
# folders, common_Unknown). Drawn in a 48 x 48 box from the spec's 56 x 48
# artwork (viewBox x 4..52). Not appearance-specific.
HILITE = ('<path d="M5 19.5C5 16.5 7 15 10.5 15H51" fill="none" stroke="#FFF8E6" '
          'stroke-width=".8"/>')


def folder(fam):
    _, mid, _ = ramp(fam)
    top, _, _ = ramp(fam, "normal")
    return ('<defs><linearGradient id="fr" x1="0" y1="0" x2="0" y2="1">'
            '<stop offset="0" stop-color="#F6EAD0"/><stop offset="1" stop-color="#E3CFA4"/>'
            '</linearGradient></defs>'
            '<path d="M5 8h15.5l4 4.5H51v28H5z" fill="%s"/>'
            '<path d="M5 8h15.5l4 4.5H51v3H5z" fill="%s"/>'
            '<path d="M5 19.5C5 16.5 7 15 10.5 15H51v26.5c0 1.4-1 2.5-2.5 2.5H7.5C6 44 5 43 5 41.5z" '
            'fill="url(#fr)"/>' % (mid, top)) + HILITE


def page():
    lines = "".join('<path d="M20 %.1fh%d" stroke="rgba(23,44,48,.22)" stroke-width="1.4"/>'
                    % (y, w) for y, w in ((17, 14), (21, 18), (25, 18), (40, 12)))
    return ('<path d="M15 3h19l9 9v33H15z" fill="#FFFDF8" stroke="#172C30" '
            'stroke-opacity=".28" stroke-width="1"/>'
            '<path d="M34 3v9h9" fill="#EFE8DA" stroke="#172C30" stroke-opacity=".28" '
            'stroke-width="1"/>' + lines)


def icons():
    return {
        "common_Folder": folder("petrol"),
        # Home: the petrol folder with the ART-02 home glyph on its front
        "common_HomeDirectory": folder("petrol") +
            '<path d="M2.5 7.5 8 2.5l5.5 5M4 6.3v7.2h8V6.3" transform="translate(18 20) scale(1.25)" '
            'fill="none" stroke="%s" stroke-width="1.4" stroke-linecap="round" '
            'stroke-linejoin="round"/>' % ramp("petrol")[1],
        "common_DocsFolder": folder("olive"),
        "common_DownloadFolder": folder("aubergine"),
        "common_ImageFolder": folder("saffron"),
        "common_Unknown": page(),
        # ART-04 with its kind band (28 x 11 at y 30) in the kind family
        # (CMP-31 kinds); the theme writes the extension on the band at
        # run time (CromaticaKinds in CromaticaToken.m).
        "CromaticaKind-saffron": kind_page("saffron"),
        "CromaticaKind-aubergine": kind_page("aubergine"),
        "CromaticaKind-olive": kind_page("olive"),
        "CromaticaKind-petrol": kind_page("petrol"),
        "CromaticaKind-cinnabar": kind_page("cinnabar"),
    }


def kind_page(fam):
    lines = "".join('<path d="M20 %.1fh%d" stroke="rgba(23,44,48,.22)" stroke-width="1.4"/>'
                    % (y, w) for y, w in ((17, 14), (21, 18), (25, 18)))
    return ('<path d="M15 3h19l9 9v33H15z" fill="#FFFDF8" stroke="#172C30" '
            'stroke-opacity=".28" stroke-width="1"/>'
            '<path d="M34 3v9h9" fill="#EFE8DA" stroke="#172C30" stroke-opacity=".28" '
            'stroke-width="1"/>' + lines +
            '<path d="M15 30h28v11H15z" fill="%s"/>' % ramp(fam)[1])


def render_icons():
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in icons().items():
            svg = os.path.join(tmp, name + ".svg")
            with open(svg, "w") as f:
                f.write('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" '
                        'viewBox="4 0 48 48">%s</svg>' % body)
            reps = []
            for scale in (1, 2):
                png = os.path.join(tmp, "%s-%d.png" % (name, scale))
                subprocess.run(["rsvg-convert", "-w", str(48 * scale), "-h", str(48 * scale),
                                svg, "-o", png], check=True)
                reps.append(png)
            subprocess.run(["convert"] + reps + ["-alpha", "on", "-compress", "lzw",
                            os.path.join(OUT, name + ".tiff")], check=True)
            print("wrote", name + ".tiff")


NIBBLE_W = 34   # the 38 pt opener less the cell's own right inset
CLEAR = ("common_Nibble", "common_3DArrowDown")   # clear spacers, NIBBLE_W wide


# Symbolic icons Trellis asks the theme for (TRIcon.m kTRIconSymbolic;
# Mail asks for most of them). Trellis tints a theme's symbolic image to
# the label colour, so each is a one-colour ART-02 shape (16 x 16 viewBox,
# stroke 1.5, round caps and joins, no fill). Without them every lookup
# is a miss: a disk search of ~12 ms each time (mail-client, 2026-12-23).
ART = {
    "back": "M10 3 5 8l5 5", "fwd": "M6 3l5 5-5 5", "up": "M3 10l5-5 5 5",
    "chevdown": "M4 6l4 4 4-4", "search": "M7 2.5a4.5 4.5 0 1 0 .01 0M10.3 10.3 13.5 13.5",
    "plus": "M8 3v10M3 8h10", "check": "M3.5 8.5l3 3 6-7", "wclose": "M4.5 4.5l7 7M11.5 4.5l-7 7",
    "grid": "M3 3h4v4H3zM9 3h4v4H9zM3 9h4v4H3zM9 9h4v4H9z",
    "list": "M5.5 4h8M5.5 8h8M5.5 12h8M2.5 4h.01M2.5 8h.01M2.5 12h.01",
    "image": "M2.5 3h11v10h-11zM2.5 11l3.5-3.5 3 3 2-2 2.5 2.5M10.5 5.2a1 1 0 1 0 .01 0",
}
SYMBOLIC = {
    "window-close-symbolic": ART["wclose"],
    "window-new-symbolic": "M9 2.5h4.5V7M13.5 2.5 8 8M11.5 9.5v4h-9v-9h4",
    "go-previous-symbolic": ART["back"],
    "go-next-symbolic": ART["fwd"],
    "pan-up-symbolic": ART["up"],
    "pan-down-symbolic": ART["chevdown"],
    "pan-start-symbolic": "M10 4 6 8l4 4",
    "pan-end-symbolic": "M6 4l4 4-4 4",
    "edit-find-symbolic": ART["search"],
    "view-more-symbolic": ("M3.5 8h.01M8 8h.01M12.5 8h.01", 2.2),
    "object-select-symbolic": ART["check"],
    "list-add-symbolic": ART["plus"],
    "list-remove-symbolic": "M3 8h10",
    "mail-attachment-symbolic": "M10.5 5.5 6 10a1.4 1.4 0 0 0 2 2l5-5a2.8 2.8 0 0 0-4-4L3.8 8.2a4.2 4.2 0 0 0 6 6l3.7-3.7",
    "sidebar-show-symbolic": "M2.5 3h11v10h-11zM6.5 3v10",
    "format-text-bold-symbolic": ("M4.5 2.5h4a2.6 2.6 0 0 1 0 5.2h-4zM4.5 7.7h4.8a2.9 2.9 0 0 1 0 5.8H4.5z", 1.8),
    "format-text-italic-symbolic": "M7 2.5h5M4 13.5h5M10 2.5 7 13.5",
    "format-text-underline-symbolic": "M4.5 2.5v5a3.5 3.5 0 0 0 7 0v-5M3.5 14h9",
    "view-list-bullet-symbolic": ART["list"],
    "view-list-ordered-symbolic": "M6.5 4h7M6.5 8h7M6.5 12h7M2.6 2.8l1-.4v3.2M2.4 8.4c.2-.9 2-.9 2 .2 0 .8-2 1.6-2 2.6h2.1",
    "insert-link-symbolic": "M7 9a2.5 2.5 0 0 0 3.5 0l2.3-2.3a2.5 2.5 0 0 0-3.5-3.5L8.2 4.3M9 7a2.5 2.5 0 0 0-3.5 0L3.2 9.3a2.5 2.5 0 0 0 3.5 3.5l1.1-1.1",
    "format-indent-more-symbolic": "M2.5 3h11M7 6.5h6.5M7 10h6.5M2.5 13.5h11M2.5 6l2.5 2.2L2.5 10.4",
    "view-grid-symbolic": ART["grid"],
    "view-list-symbolic": ART["list"],
    "funnel-symbolic": "M2.5 3h11l-4.2 5.2v4.8l-2.6 1.3V8.2z",
    "image-x-generic-symbolic": ART["image"],
    "open-menu-symbolic": "M3 4h10M3 8h10M3 12h10",
    "flag-outline-thin-symbolic": "M4 14V2.5M4 3h8l-1.8 3L12 9H4",
}


def render_symbolic():
    with tempfile.TemporaryDirectory() as tmp:
        for name, spec in SYMBOLIC.items():
            d, w = spec if isinstance(spec, tuple) else (spec, 1.5)
            svg = os.path.join(tmp, name + ".svg")
            with open(svg, "w") as f:
                f.write('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" '
                        'viewBox="0 0 16 16"><path d="%s" fill="none" stroke="#172C30" '
                        'stroke-width="%g" stroke-linecap="round" stroke-linejoin="round"/></svg>'
                        % (d, w))
            reps = []
            for scale in (1, 2, 4):
                png = os.path.join(tmp, "%s-%d.png" % (name, scale))
                subprocess.run(["rsvg-convert", "-w", str(16 * scale), "-h", str(16 * scale),
                                svg, "-o", png], check=True)
                reps.append(png)
            subprocess.run(["convert"] + reps + ["-alpha", "on", "-compress", "lzw",
                            os.path.join(OUT, name + ".tiff")], check=True)
            print("wrote", name + ".tiff")


def main():
    global DARK, DARK_STATES
    os.makedirs(OUT, exist_ok=True)
    DARK_STATES = dark_states()
    for DARK in (False, True):
        render_all("-dark" if DARK else "")
    DARK = False
    render_icons()
    render_symbolic()


def render_all(suffix):
    with tempfile.TemporaryDirectory() as tmp:
        for name, body in glyphs().items():
            if suffix and name in CLEAR:
                continue
            name = name + suffix
            svg = os.path.join(tmp, name + ".svg")
            with open(svg, "w") as f:
                f.write('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" '
                        'viewBox="0 0 16 16">%s</svg>' % body)
            reps = []
            w = NIBBLE_W if name in CLEAR else 16
            for scale in (1, 4):
                png = os.path.join(tmp, "%s-%d.png" % (name, scale))
                if name in CLEAR:
                    subprocess.run(["convert", "-size", "%dx%d" % (w * scale, 16 * scale),
                                    "xc:none", png], check=True)
                else:
                    subprocess.run(["rsvg-convert", "-w", str(16 * scale), "-h", str(16 * scale),
                                    svg, "-o", png], check=True)
                reps.append(png)
            # An all-clear image would otherwise be written 1-bit, whose row
            # padding leaves the last column opaque.
            depth = ["-type", "GrayscaleAlpha", "-depth", "8"] if name in CLEAR else []
            subprocess.run(["convert"] + reps + ["-alpha", "on"] + depth + ["-compress", "lzw",
                            os.path.join(OUT, name + ".tiff")], check=True)
            print("wrote", name + ".tiff")


main()
