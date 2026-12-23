# Cromatica design log

Chronological record of the design passes that produced SPEC.md. It explains *why*; SPEC.md is binding. Where they disagree, SPEC.md wins (later passes superseded earlier ones — e.g. surface models A/B were replaced by model C, the horizontal menubar by the two-column app menu).


## Hypothesis
The original's richness comes from two coloured planes meeting, not from lighting effects.
Model B (chromatic plane: satin face + hue-shifted lip/plinth + one soft edge light, no rim, no crown gloss)
will sit closer to 01-original than Model A (v0.12 height field) with fewer parameters.

## Construction tokens (new in B)
Each family gets three colours instead of one:
| Family | Face | Lip (top-left crescent, lit) | Shade (bottom-right plinth) |
|---|---|---|---|
| Cinnabar | #C83210 | #E8571E | #7E1A08 |
| Petrol | #08616D | #2B95A3 | #033C45 |
| Saffron | #E4A009 | #F9C62A | #9C6300 |
| Olive | #52732D | #7FA552 | #2F4719 |
| Aubergine | #74436F | #A6739F | #452442 |
| Ivory (neutral) | #EFE7D5 | #FBF7EE | #C9BCA2 |
The lip is a hue shift towards the next-lighter, warmer neighbour, as in the original's colour-structure swatches.
Lip strength is a lab parameter (0 = v0.12-like same-hue, 1 = full swatch).

## Type
Lab chrome and control labels: Source Sans 3 (candidate) with a live switch to Lato. Labels 13pt/600 on actions,
13pt/400 on neutral controls. No tracked caps, no mono labels in the lab chrome.

## Surfaces
Lab ground is switchable: Chrome #E9E4D7, Canvas #F8F7F2, Mineral #DCE3DA, plus a cooler test neutral #E6E8E3
so warm ivory is a decision, not a default.

## Layout
```
[ title + hypothesis line                                   ]
[ COMPARE  original | A | B   (family, state, zoom 1/2/4)   ]  <- the picture
[ parameters (B / A / geometry)  |  live controls atlas     ]
[ junctions: dropdown+menu, segments, tabs, action pair     ]
[ export JSON + notes on what's tested                      ]
```
Left-aligned, quiet lab chrome in ink on the chosen ground; the only colour on the page belongs to the controls.

## Principle
Spend boldness only on the plane relationship (crescent + junction). Everything around it — face, text,
shadow, lab chrome — stays quiet.

## Review against defaults
- Lab chrome would default to tracked caps section labels (as in the AI boards) → use sentence-case headings.
- Warm cream ground is a known generated-UI default → kept because the brief chose ivory chrome, but ground is switchable.
- Gloss/rim highlight is the "button" default → removed in B, kept only in A for comparison.

## Pass 1 log (lab created 17 Dec 2026)
- Sampled the original: faces are deeper than the brief primitives (cinnabar #A42314 vs #C83210, saffron #CD8502 vs #E4A009) and darken left to right. Lip/shade hexes recorded in render.js FAM.orig. Plan's guessed lip/shade table superseded by samples.
- Original geometry is larger-cornered than v0.12: outer TL ≈ .62H × .56H, face BR reaches ≈ .38W. Preset "Fitted to the original".
- Model B, sampled palette: closest match at rest. Weak spots: hover lift too small vs original (original hover is a big hue jump), pressed recess subtler than original.
- Model A: rim highlight + crown read as bevelled plastic; confirmed at 4×.
- Original labels look ~500 weight; lab default 600 for 1× legibility — open question.
- Bug fixed: group gradient vector spanned the group width (all pixels hit last stop).

## Pass 2 (user feedback, 17 Dec 2026)
- User: saffron labels white; dark only on hover. Implemented (FAM.saffron hoverLabel). White on saffron face #CD8502 = 2.97:1 (fails 4.5:1 for 13pt).
- User: B too flat; Cromatica is intentionally a UI with depth. Added to B: face curvature (light top / falling bottom), bevel band (lit TL edge, shaded BR edge), stronger contact and drop shadow, Depth master. Pressed inverts curvature. No rim hairline or specular dome (the A traits).
- Hover now moves toward the original's sampled hover colour per family (cinnabar #F44C1B, petrol #4BA6B4, saffron #FAC105, olive #7BAD78, aubergine #A27A98). Hover white-label contrast: cinnabar 3.70, petrol 3.11, olive 2.84, aubergine 3.92.

## Pass 3 (user feedback)
- User: black edge on model B not working. Cause: bottom-right bevel shade band (inner shadow peaks at the edge → reads as outline), contact shadow darkened toward black, plinth gradient hitting full shade at the top-right corner.
- Fix: bevel shade off by default (softened 2.4× blur when used); contact shadow and bevel tones mixed from face→shade; plinth gradient in normalised (u+v)/2 space so only the bottom-right corner reaches shade; shade strength .85.
- Rejected: dark outline at the face/plinth boundary. Face edge is defined by colour change only, as in the original.
- Still near-black: focus ring #163E45 (shared by both models) — ask user.

## Baseline 1 approved (17 Dec 2026)
User: "let's go with that for now". Model B with depth, sampled palette, fitted geometry, saffron white label (dark on hover), no dark face outline. Frozen in approved-baseline-1.json.
Open: focus ring colour; olive/petrol hover label colour; label weight 500 vs 600; menu selected row style.

## Windows pass (17 Dec 2026) — artifact "Cromatica in use"
- User asked for Observatory plus a Cromatica-native file manager with Nautilus's functions.
- Files design ideas: location families (Home petrol, Documents olive, Downloads aubergine, Pictures saffron, Trash cinnabar) shown only in sidebar mark, path-bar place plane, folder-icon tabs. Path bar = junction group; folder icons = two planes. Relief only on pressable controls; rows/headers/sidebar flat.
- Integrated menubar A implemented with measured widths, attached menus, arrow-key traversal.
- Inactive window: chromatic planes → warm neutral #DAD6CC mix .66, ink labels; identity plane mineral; selection grey.
- Bugs found and fixed in testing: list rebuild broke double-click; Alt+Up swallowed by arrow handler; menubar open-state cleared on menu switch; trash banner class clash.
- Open: default-button indicator in sheets (Return = Keep both has no visual mark); phone width just scales the desktop.

## Windows pass 2 — user: "doesn't look like Cromatica, regressed to the mean"
Diagnosis: brief's cautions (flat level 0, no enormous coloured headers) applied so literally that the result was the neutral-window-with-teal-accent the brief also forbids. Lost: tall identity header, colour-as-region planes, curved junction ends on regions, coloured sidebar selection, solid pills, 36–40pt controls, display type.
Rebuilt: 60pt header (23pt title + subtitle), family planes (CSS gradients from tokens) for table headers, sidebar selection (curved BR end), section band, detail header (aubergine → saffron junction), solid pills with opposing-corner shape, controls 34–40pt, 14–15px body, 32px page titles. Files: location family drives sidebar plane, path plane, table/sort header. Observatory follows v0.9 layout with detail card.
Rule learned: colour planes define regions; restraint means few region types, not few colours.

## Observatory title (user feedback)
- White text on saffron planes (register/title, review progress), consistent with the saffron button rule.
- Merged the small "Project register" band and the plain "Projects 8 of 8" heading into one saffron title plane: hangs from the header, 32pt white title + count inside, curved junction end (72pt × full height), soft cast shadow. Rule: a page title is a chromatic plane; don't pair a decorative band with a plain heading.

## Taste + palette pass (user: title distasteful; Files too monochromatic)
- Rejected: page-title slab hanging from header (stacked a second swoosh under the identity plane; oversized curve; text shadow; belonged to nothing).
- Rule: a title is the coloured top edge of the surface it names, joined to a neutral command plane (search, view, primary action). Card families should not repeat the identity plane (Projects card = olive).
- Full palette in Files via meaning, not decoration: sidebar = permanent colour key (solid family tiles); nested places meet at two-colour seams in the path bar; place chips in Location column; kind colours on file tiles; storage bar segmented by kind with slanted seams.
- Observatory palette map: petrol identity, olive list, aubergine+saffron detail, cinnabar primary action, all families in pills.

## Header pass (user feedback, 17 Dec)
- Double chin on ivory: face curvature darkened toward black over a lighter plinth strip (diagonal plinth gradient). Fix: curvature falls into the family shade colour; plinth gradient leans vertical (0,0→.5,1) so the bottom edge is always the shaded side. Applied to lab renderer too.
- SUPERSEDES integrated menubar option A (user decision): title bar is a toolbar; the petrol identity plane is the app menu button (click/F10/Down). Menu drops from the plane, headed by junction tabs (File, Edit, …) — keeps NSMenu's top-level structure; Left/Right switch tabs.
- Window controls: ivory plane at top-right mirroring the identity plane's curve (bookends, opposing corners). Hover targets use opposing-corner radius; close hover = cinnabar plane; maximise glyph = Cromatica button silhouette.
- Native note: needs WM/host support for client-side header + menu-as-popup; GSTheme alone can't promise it.

## Window controls decided (17 Dec): Junction triad
- Chosen from five concepts (triad, sculpted keys, corner crescent, petrol bookend, expanding capsule).
- Spec: one sculpted silhouette, H 30, widths 42/42/50, S-seams; minimise ivory, maximise ivory (glyph = Cromatica button silhouette), close cinnabar plane on the active window, ivory when inactive. Right inset 14, vertically centred in the 60pt header.
- Native note: seam hit regions need WM hit testing matching the curve, or the seam must sit wholly inside one target (HIT-01).

## Menu stress test (17 Dec) — strip with More vs two columns (no hybrid)
Measured (Source Sans 3, 13.5px tabs, strip cap min(480, window−24)):
- 5 menus: strip 328pt wide, all fit | columns 402 × 232.
- 9 classic GNUstep: strip 5 of 9 on strip, 4 under More (462pt) | columns 372 × 352, all visible.
- 14 menus: strip 5 of 14, 9 under More | columns 372 × 385, left column scrolls.
- 9 German: strip 4 of 9, 5 under Mehr | columns 396 × 352.
- 9 in 400pt window: strip 4 of 9 | columns 372 × 352.
Observations: the strip only shows everything at ≤5–6 menus; at typical GNUstep counts More becomes the main route, and More's cascades often flip back over the wide strip. Columns keep width ~370–400pt regardless of count or language; grows down; scrolls only at 14.
- DECIDED: two-column app menu (user: "More" not intuitive). Strip-with-More rejected; no hybrid. Applied to "Cromatica in use": left column of top-level menus (selected = petrol plane with sweeping end), Hide/Quit at its foot, items on the right; Up/Down choose a menu, Right enters, Left returns.

## App colours (17 Dec) — artifact "Cromatica app colours"
- Identity plane colour by app category (defaults: files/system petrol, data olive, documents aubergine, web saffron; cinnabar reserved for close/destructive but user-selectable). User overrides per category and per app.
- Content structural colours never repeat the identity colour: contentFam = first of a preference list ≠ identity (Observatory card olive → petrol when app is olive). Semantic colours (status, places) are fixed and may coincide.
- Inactive windows keep their family: identity and planes flat, mix(face, #DDD9CF, .55), ink text, no lip/gloss, smaller shadow; sculpted controls mix .5. Grey neutral mode kept only as a comparison.
- Web content is never restyled.
- Native: GSTheme runs in-process, so it should be able to read the app's bundle identity to choose the colour — verify against GNUstep source before promising.

## Button surface unified (user: "discontinuous line"; buttons must match the planes)
- Model C replaces model B in the windows: one continuous surface in the Cromatica silhouette, filled with the plane gradient (top mix(face,lip,.6) → face at 55% → bottom mix(face,shade,.3)), 1pt inset top light (.26; ivory .7), 1pt inset bottom shade (.18; ivory .10), drop shadow. No face/plinth layers, no crescent edge, no bevel band.
- Pressed: gradient inverted (top mix shade .38 → face → bottom mix lip .25) + soft top occlusion (blur 2.4pt, drop 1.1pt). Hover: the sampled hover hue shift. Inactive/disabled: flat, bottom inset only.
- Junction groups use the same gradient per region and the same inset bands on the silhouette (plinth outline removed). Seam light/shadow kept: the seam is the intended line.
- Supersedes baseline 1's dual-plane construction for production; the optical lab still shows A/B for reference.
