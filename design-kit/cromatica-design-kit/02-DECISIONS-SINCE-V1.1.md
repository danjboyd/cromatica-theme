# Decisions and current practice since spec v1.1

SPEC.md v1.1 became the baseline on 2026-12-18. Below are the changes since, split into the owner's own decisions and the theme's current practice.

## The owner's decisions (Daniel)

| When | Decision |
|---|---|
| 2026-12-18 (#11488) | `SPEC.md` v1.1 is the normative baseline, and the tokens JSON wins on numbers. Earlier briefs and boards are history. |
| 2026-12-18 | Dialogs should be built as close to 100% Trellis as possible, which overrides OPEN-06's "stock panels". |
| ask #12925 | **Primary actions are cinnabar.** "Suggested" (an emphasised but not primary action, or a checked toggle) is petrol, and destructive actions are cinnabar. |
| 2026-12-18 (#11592) | Cromatica must be **"silky smooth"**. Performance is part of the design. |
| 2026-12-23 | **The app menu opens with motion**, an exception to MOT-05: a fade plus a slight drop, now **200 ms and 6 pt**. It's configurable in Theme Settings (`CromaticaMenuOpenDuration`, `CromaticaMenuOpenDrop`). It opens instantly when reduced motion is on, and menu semantics stay real. |
| 2026-12-23 (#12627, #12633, #12638) | **The dropdown "sleeve":** the open list is one shape with the closed control. Its button band lies exactly over the control, and the list hangs below it. When the list is wider than the control, **only the list widens**, stepping out below the band. Dark mode uses the mockup's colours. The sleeve opens with the same 200 ms, 6 pt motion as the app menu. See `reference/mockups/dropdown-sleeve-mockup.html`. It is being built (a prototype exists). |

| 2026-12-23 (#12762) | **Banners (CMP-39) have no leading edge**: just the family tint across the window, with ink text. Under the header, the 4 pt edge read as the identity plane bleeding down. Actions in a banner may be a coloured segmented button group (CMP-07 with one family per command). |
| 2026-12-23 (ask 13726) | **Segmented controls have curved GEO-03 seams** between every pair of segments, centred on the boundaries. A command bar may colour each segment by meaning (for example, replies petrol, "needs me" saffron, done olive, move aubergine), with a seam between every pair. |
| 2026-12-23 (#12790–#12847) | **The phone look** (`mobile/`). The top of a phone screen is one junction: the identity plane and the ivory toolbar plane meet at one seam just left of the Dynamic Island, with no status-bar strip. No caret on the title. Colour once per kind (row tiles; section headings are quiet labels with a small family square). Curves only at joints. Search is revealed by pulling down. The selected tab takes the app's identity family. |
| 2026-12-23 (#12845) | **Cromatica is "unabashedly 3D".** Restraint means fewer coloured and curved things, never flatter satin, shallower gradients or smaller shadows, on any platform. |
| 2026-12-23 (#12900) | **Open/Save (OPEN-06): concept A is the preferred direction**: a cut-down Files window whose identity plane says "Open" or "Save" in the calling app's family, with the path bar, place-coloured sidebar and list header, and a preview card titled in the file's kind. Mockup: `review/dialogs/open-save-concepts.html` in the theme repo. |
| 2026-12-23 (#12556) | **The identity plane widens for its subtitle** (WIN-02 option (a)): idW = max(130, title + 70), then widened until the subtitle fits left of the S, but never past 320 pt or 40% of the window. Beyond that the subtitle ends in an ellipsis. The native theme does this; mockups must too. |

## Current practice in the theme

These aren't separate owner decisions, but the shipped theme does them, and a mockup should match.

- **Dark appearance** is implemented and chosen in Theme Settings (`CromaticaAppearance`). It uses TOK-12's values, refined, with **graphite** neutral buttons; ivory never appears on dark. High contrast exists for light and dark.
- **Toolbar buttons** are flat (transparent, radius 3, ink label) until hovered. A checked toolbar item gets the selection plane (#C9E3DF in light) with ink.
- **Pill toggles** (filter chips) are petrol when checked, with an on-colour label.
- **Avatars** are CMP-31 tiles, not circles: `border-radius: 3px 3px 12px 3px`, with colours cycling petrol, aubergine, olive and saffron. They are never cinnabar, because cinnabar means action.
- **Hover** on list rows and toolbar items is a translucent tint, so the content shows through it, never an opaque fill.
- **Menu shortcuts** name the real keys ("Alt+Q", "Ctrl+Shift+N"), never GNUstep's "#q".
- **No GNUstep app tile:** the desktop's dock is the app's icon.
- **Symbolic icons:** 16 × 16 strokes at 1.5 with round caps and no fill (ART-02), tinted to the label colour: on-colour on coloured buttons, light on graphite.
- **Status text follows the appearance:** error #A42314 in light and #FF9479 in dark, with the invalid-field border #E1482D in dark; success #3E6528 and #8DBA6E; warning #8A5200 and #DA9121. In the starter they are `--error`, `--error-border`, `--success-text` and `--warning-text`.
- **Accessible labels (TOK-11)** is a setting, off by default. When on in light, saffron takes its brighter faces with an ink label, and the petrol and cinnabar hovers darken. In the starter: `<body class="cro" data-labels="accessible">` (`starter/example-accessible-labels.png`).
