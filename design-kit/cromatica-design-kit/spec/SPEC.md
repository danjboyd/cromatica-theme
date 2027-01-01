# Cromatica design specification — v1.1

**Status:** design-complete handoff for implementation. Light appearance is approved by the owner on browser prototypes. Dark and high-contrast appearances are proposed and unreviewed (see OPEN-01, OPEN-02). Nothing in this document has been rendered by a native GNUstep build. Every native hook named here is a **candidate to verify** against the installed headers and call sites, as REQUIREMENTS.md §4 requires.

**Date:** 18 December 2026 (v1.1; v1.0 17 December 2026) · **Units:** logical points (pt) unless stated · **Coordinates:** origin top-left, y down; convert once to the native orientation (`y_native = H − y` for unflipped views).

**How to read this package.** This file is normative. `tokens/cromatica-tokens.json` holds every value in machine-readable form and wins over any number typed in prose if the two ever disagree (report the disagreement). `reference/` holds executable browser prototypes that show intent and behaviour; they are evidence of design intent, not of native behaviour. `REQUIREMENTS.md` is the unchanged engineering contract this specification answers. `DECISIONS.md` is the history of how each decision was reached.

Every item has a stable ID. Words used precisely: **must** (required for conformance), **should** (strong default; deviation needs a recorded reason), **may** (optional), **inherited** (the superclass or stock GNUstep draws it), **unsupported** (deliberately not themed), **decision needed** (open; see §15).

**Changes in v1.1 (typography).** Typeface changed from Source Sans 3 to Alegreya Sans, bundled as **Cromatica Sans** with tabular lining figures as the default digits (TYP-01, TYP-04, ART-05, DEC-14–16). Every type size scaled by 16.5/14.5 and every semibold (600) became Medium (500) (TYP-02 and all component records). List rows 34 → 38, data-table rows 36 → 40, sidebar rows 38 → 40 (TOK-08f). Fallbacks FB-07 and assumptions INT-06/07 updated. Text-dependent widths measured in v1.0 (menu stress-test sizes, identity-plane examples) are now re-measure items. Nothing else changed.

---

## 1. Intent and boundaries

### INT-01 Mission

Cromatica is an original desktop visual language for GNUstep, delivered as a native Objective-C GSTheme bundle (Linux first) plus a matching Trellis roles-v1 pack. Its inspiration is the design philosophy of Horacio Pagani: engineering and art reinforcing each other, pleasure in use, beauty inherent in function, craftsmanship in details, and richness without austerity. It is not a car-themed desktop and imitates no hardware, material or existing platform. Do not attribute quotations or opinions about UI to Pagani.

### INT-02 The three recognisable rules

| ID | Rule | Counterexample (what the rule forbids) |
|---|---|---|
| INT-02a | **Colour is architecture.** Saturated family planes define regions: the window's identity, a card's title edge, a selected place, a table header, a status. Restraint means few kinds of region, not few colours. | A neutral window with a single teal accent; or colour used as decoration with no region or meaning behind it. |
| INT-02b | **The Cromatica silhouette and the junction.** Pressable surfaces use one silhouette with opposing large elliptical corners (top-left and bottom-right) and small corners elsewhere. Adjacent planes meet at a single S-curved seam that partitions one silhouette exactly once. | Pills, leaf shapes, wavy edges, random corner cuts; the same seam pasted onto rows, titles or every icon. |
| INT-02c | **One continuous satin surface.** Every coloured plane, flat or pressable, uses the same vertical gradient (light top, true colour through the middle, slightly deeper bottom) with a fine light top edge and a fine dark bottom edge. Depth comes from that gradient, the edges and a soft shadow only. | Bevels, gloss, glows, a face sitting on a plate with a visible inner outline, metal, carbon, leather, glassmorphism, noise textures. |

### INT-03 Visual rules carried from the owner's decisions

These are binding. Each was decided by the owner during design review (history in DECISIONS.md).

| ID | Rule |
|---|---|
| INT-03a | The original saturated palette (petrol, cinnabar, saffron, olive, aubergine) is preserved. Never globally mute it to look restrained. Hues are sampled from the original concept art (TOK-01). |
| INT-03b | The UI has depth. Pressable controls are visibly raised and visibly recess when pressed; flat surfaces stay flat. |
| INT-03c | No hard outline around a button face. The only intended internal line in a control is a junction seam. |
| INT-03d | White labels on saffron; dark labels on saffron only while hovered (CON-01 records the contrast consequence). |
| INT-03e | The title bar is a toolbar. The application's identity plane is the application-menu button. There is no horizontal menubar. |
| INT-03f | The application menu opens as two columns: top-level menus stacked on the left, the selected menu's items on the right (MNU-01). |
| INT-03g | Window controls are the **junction triad**: minimise, maximise and close as one sculpted group with seams; close is a cinnabar plane on the active window (WIN-04). |
| INT-03h | Windows are coloured by type of application, user-overridable by category and by application (APP-01). |
| INT-03i | Inactive windows keep their application colour, muted and flat, while being unmistakably inactive (INA-01). |
| INT-03j | A page or card title is the coloured top edge of the surface it names, and never repeats the window's identity colour. Never pair a decorative band with a plain heading. |
| INT-03k | Tasteful over loud: no oversized slabs, no text shadows heavier than specified, no second large curved plane stacked under the identity plane. |

### INT-04 Non-goals

No dark-pattern novelty, no macOS imitation (no traffic lights, no centred title with ornamental swashes), no Windows 95 menubar, no wallpaper, screws, gears or theatrical layers, no restyling of web or document content supplied by applications, no recurring title-bar stripe, no stretched bitmap widget skins.

### INT-05 Platform, users and targets

| Item | Value |
|---|---|
| Primary platform | Linux, GNUstep libs-gui with a supported backend (X11 first). Wayland/compositor effects are optional enhancements with fallbacks. |
| Secondary | Windows and macOS are out of scope for v1.0 except that the Trellis pack must not break there (it may fall back to tokens only). |
| Users | Everyday desktop users of GNUstep applications; dense data work (tables, spreadsheets) and document work. |
| First workflows | (1) Browse, select, copy and trash files in a file manager. (2) Edit a record in a data app with a table, filters and a detail card. |
| Reference apps for testing | Files (file manager), Observatory (synthetic project register), Ledger (spreadsheet), Scribe (document editor), a calculator, Preferences, Open/Save panels. Synthetic names and data only. |
| Density | One regular density in v1.0 with a compact tier for fixed-size nib/Gorm interfaces (GEO-07). |

### INT-06 References and rights

All reference images in the original project are AI-generated concept illustrations owned by the project; they are intent, not measurement. The browser prototypes in `reference/` were written for this project. No third-party artwork is required: every surface is procedural. One font family is bundled: Cromatica Sans, a renamed derivative of Alegreya Sans under the SIL Open Font License 1.1 (TYP-01, ART-05). Icon glyphs are simple stroke paths defined in this specification (ART-02) and may be replaced by an icon theme.

### INT-07 Assumptions

1. The theme draws inside each application process (GSTheme is loaded by libs-gui), so it can know the running application's bundle identifier (APP-04 must verify).
2. Window decorations are drawn by GNUstep (not the window manager) when the header design applies; otherwise the stock frame is used (FB-02).
3. The theme can make its bundled font available to the application process (TYP-04 must verify); otherwise the fallback chain applies.
4. Applications use ordinary AppKit controls; custom-drawn views are out of scope unless an adapter is written.

---

## 2. Decision register

Decisions are final for v1.0 unless reopened by the owner.

| ID | Decision | Supersedes |
|---|---|---|
| DEC-01 | Cromatica direction (original concept) over all alternative families. | Every earlier alternative theme. |
| DEC-02 | Palette sampled from the original concept art (TOK-01), not the brighter v0.12 primitives. | v0.12 primitives (kept for reference only). |
| DEC-03 | Silhouette geometry fitted to the original art (GEO-01). | v0.12 radii. |
| DEC-04 | Surface model C: one continuous surface with the plane gradient (SUR-01). | v0.12 height-field optics (model A) and the dual-plane face/plinth construction (model B, "baseline 1"). |
| DEC-05 | Hover shifts each family toward its sampled hover colour (ST-03). | Brightness-only hover. |
| DEC-06 | White label on saffron, dark only on hover (INT-03d). | Dark label on saffron. |
| DEC-07 | Title bar is a toolbar; identity plane is the app-menu button (WIN-02, MNU-01). | Integrated horizontal menubar "Option A" (v0.8). |
| DEC-08 | Two-column app menu (MNU-01). | Horizontal junction-tab strip with a More overflow (rejected as not intuitive). |
| DEC-09 | Junction-triad window controls (WIN-04). | Ivory mirrored control plane; four other concepts. |
| DEC-10 | Colour by type of application with user overrides (APP-01). | Single petrol identity for all windows. |
| DEC-11 | Inactive windows keep a muted family colour (INA-01). | Neutral grey inactive windows. |
| DEC-12 | Titles are coloured top edges of their surfaces; content colours never repeat the identity colour (LAY-03). | A free-standing saffron title slab; a plain heading beside a decorative band. |
| DEC-13 | In Files, the current place's family drives the sidebar selection, the path-bar place plane and the list header (CMP-40). | — |
| DEC-14 | Typeface is Alegreya Sans (bundled as Cromatica Sans); file names 16.5; the emphasis weight is **Medium (500)** everywhere the theme needs weight, never Bold. | Source Sans 3 (too neutral, too small); Fira Sans; Bold (700) on buttons and titles. |
| DEC-15 | All figures are lining and tabular, including running text. Cromatica is not an old-style theme. | Alegreya's default old-style figures; lining only in tables. |
| DEC-16 | The font is bundled, as a renamed derivative with lining figures as the default digits, so the theme does not depend on OpenType feature support or on what is installed. | Unbundled font with a fallback chain (v1.0). |

---

## 3. Layer map

Which layer owns each feature, the candidate native hook, the Trellis role, what the host must do, backend needs and the fallback. **All hook names are candidates from REQUIREMENTS.md §4 and GNUstep conventions; verify each declaration and its call site on the installed libs-gui before implementing.**

| ID | Feature | Native class or hook (verify) | Trellis role / kind | Host duty | Backend need | Fallback |
|---|---|---|---|---|---|---|
| LM-01 | Semantic colours | `-colors`, `-colorNamed:state:`, theme colour list | theme tokens (PACK-01) | none | none | superclass colour for unknown names |
| LM-02 | Push buttons | `-drawButton:in:view:style:state:`, `-buttonMarginsForCell:style:state:`, `-buttonPushInOffsetForCell:` (return 0) | `button`, `button/primary` | default key, actions, validation | none | superclass for unknown bezel styles |
| LM-03 | Checkbox, radio, switch | button image/bezel hooks for switch and radio types | `switch-row`, native | value | none | stock images |
| LM-04 | Pop-up / pull-down | `NSPopUpButtonCell` drawing via theme hooks for popup bezel; menu hooks for the list | native | selection, items | none | stock popup |
| LM-05 | Text field, search, combo | `NSTextFieldCell` bezel hooks; field editor background colour | `field`, `field/title` | validation state | IME via backend | stock bezel |
| LM-06 | Segmented control | segmented cell drawing hooks | kinds to verify | mode | none | straight joins (no curved seam) |
| LM-07 | Tab view | `-drawTabViewRect:inView:withItems:selectedItem:` or equivalent | navigation composition | selection | none | stock tabs |
| LM-08 | Slider, progress, stepper, level | slider/knob/bar hooks; progress indicator hooks | native, progress role | values | none | stock |
| LM-09 | Scroller | `-defaultScrollerWidth`, knob and slot factories | native | none | none | stock scroller |
| LM-10 | Tables, outline, browser | table header cell drawing; highlight colours via `-colorNamed:` | `list-row`, `nav-item` | data, sort, editing | none | stock header; selection colour still themed |
| LM-11 | Menus (popup, context, cascades) | menu view and menu item cell drawing hooks | native | items, validation, key equivalents | window placement | stock menu look |
| LM-12 | Window header (identity plane, toolbar zone, triad) | window decoration view / title bar drawing (`-drawTitleBarRect:…`, decoration metrics) and in-window menu policy (`-setMenu:forWindow:` or equivalent) | `window-header` | title, subtitle, toolbar items, document state | GNUstep-drawn decorations; WM must not also decorate | FB-02: stock frame or reduced header |
| LM-13 | Application menu (two columns) | custom popup panel driven by the app's `NSMenu` tree | — | `NSMenu` model, validation, actions | popup windows | FB-03: stock NSMenu presentation |
| LM-14 | App colours | theme reads main bundle identifier and category; settings from user defaults | `--tr-accent` family | optional category key | none | petrol |
| LM-15 | Sheets, alerts, panels | `NSAlert`/`NSPanel` drawing; `-openPanelClass`, `-savePanelClass` | `dialog` | completion, Return/Escape | modal windows | stock panels |
| LM-16 | Toolbar (when separate) | `-toolbarBackgroundColor`, `-toolbarBorderColor` | command composition | items | none | stock |
| LM-17 | Status bar, boxes, split views | box/border drawing; split view divider hooks | `group`, `card` | content | none | stock |
| LM-18 | Focus | focus ring drawing hook (`-drawFocusFrame:view:` or equivalent) | native | first responder | none | stock focus |
| LM-19 | Lifecycle and caches | `-activate`, `-deactivate`, appearance change notifications | — | — | — | clean deactivation to stock |
| LM-20 | Desktop background, WM shadows | not owned by the theme | — | — | compositor | none (out of scope) |
## 4. Semantic tokens

All colours are sRGB hex. Gradients and mixes are computed in **OKLab** (perceptual) for the family derivations and in **linear-light sRGB** where a backend interpolates; when a backend can only interpolate in gamma-encoded sRGB, generate at least 16 evenly spaced stops from the exact function (TOK-09). Machine-readable values: `tokens/cromatica-tokens.json`.

### TOK-01 Families (primitives)

Each family has five tones sampled from the original concept art, plus a muted tone for inactive windows. `face` is the true colour; `lip` is the lit tone; `shade` is the deep tone; `hover` is the hover target; `muted` = OKLab mix(face, #DDD9CF, 0.55). The v0.12 brief primitive is kept only for provenance and the optional "brief palette" switch (TOK-10).

| ID | Family | face | lip | shade | hover | muted | v0.12 primitive | Role |
|---|---|---|---|---|---|---|---|---|
| TOK-01.petrol | Petrol | `#195D6C` | `#237F91` | `#0C262C` | `#4BA6B4` | `#88A0A2` | `#08616D` | Identity default (files/system); structure; selection accent; focus partner |
| TOK-01.cinnabar | Cinnabar | `#A42314` | `#D3391E` | `#571008` | `#F44C1B` | `#CA8C7C` | `#C83210` | Primary/destructive actions; close; errors; Trash |
| TOK-01.saffron | Saffron | `#CD8502` | `#E8A606` | `#714001` | `#FAC105` | `#D8B487` | `#E4A009` | Web/communication apps; warnings/“in review”; Pictures |
| TOK-01.olive | Olive | `#3E6528` | `#59893F` | `#182A10` | `#7BAD78` | `#93A482` | `#52732D` | Data/spreadsheet apps; success/“active”; Documents |
| TOK-01.aubergine | Aubergine | `#623E5B` | `#734A6D` | `#2C1C2A` | `#A27A98` | `#A49099` | `#74436F` | Document/writing apps; drafts; Downloads |
| TOK-01.ivory | Ivory | `#F2E6D5` | `#FEF9EF` | `#C5B298` | `#FEF9EF` | `#E6DFD2` | `#E9DFCA` | Neutral pressable surfaces (secondary buttons, fields of controls) |
Rules: cinnabar is never a default identity colour (APP-02). Ivory is the only neutral family; it has no muted tone distinct from itself in practice (its muted value is listed for completeness).

### TOK-02 Neutral surfaces (light)

| ID | Name | Value | Unit | Purpose / consumers | Contrast partner |
|---|---|---|---|---|---|
| TOK-02.chrome | Window chrome | `#E9E4D7` | colour | Window frame background behind header and status bar | ink 11.9:1 |
| TOK-02.header | Header gradient | `#EFEADF` → `#E6E0D2` (top→bottom) | gradient | Header/toolbar zone (WIN-01) | ink ≥ 11:1 |
| TOK-02.toolbar2 | Secondary toolbar gradient | `#E6E0D2` → `#E1DACB` | gradient | A second toolbar row when the header cannot host tools (FB-02) | ink ≥ 10:1 |
| TOK-02.canvas | Canvas | `#F8F7F2` | colour | Page background behind cards (Observatory main area) | ink 13.6:1 |
| TOK-02.content | Content | `#FFFEFB` | colour | Lists, cards, documents, text areas | ink 14.2:1 |
| TOK-02.editor | Editor | `#FFFFFF` | colour | Text-entry interiors, web view backing | ink 14.3:1 |
| TOK-02.sidebar | Mineral sidebar | gradient 90° `#DDE4DB` → `#D6DED4` (left→right) | gradient | Navigation sidebars | ink ≥ 10:1 |
| TOK-02.inspector | Inspector | `#F3F0E8` | colour | Inspector/side panels that are not navigation | ink 12.6:1 |
| TOK-02.cardHead | Command plane | `#F3EEE3` → `#E9E3D5` | gradient | Neutral half of a card header (LAY-03) | ink ≥ 11:1 |
| TOK-02.tableHead | Neutral column header | `#F4F1EA` | colour | Column headers when not a family plane | ink 12.5:1 |
| TOK-02.tableHeadTint | Family column header tint | OKLab mix(card family face, #FFFFFF, 0.86); text mix(face, ink, .5) | rule | Column header under a coloured card title (e.g. olive card → `#E7ECDE` on `#2E4A1E`) | ≥ 7:1 |
| TOK-02.menu | Menu surface | `#FBF8F1` | colour | Popup, context and app menus | ink 13.9:1 |
| TOK-02.sheet | Sheet surface | `#FBF8F1` | colour | Sheets and alerts | ink 13.9:1 |
| TOK-02.tooltip | Tooltip | `#FBF8F1`, 1 pt border rgba(23,44,48,.18) | colour | Tooltips | ink 13.9:1 |
| TOK-02.scrim | Modal scrim | rgba(23,44,48,.18) over the window body below the header | colour | Behind sheets | — |
| TOK-02.track | Recessed track | `#E4DDCD` with inset top shadow 0 1 2 rgba(60,45,30,.30) | colour | Progress, slider track, storage bar empty part | non-text 1.3:1 to content (track is decorative; the fill carries meaning) |
| TOK-02.row | Row divider | rgba(23,44,48,.06–.07) | colour | Between list rows | — |
| TOK-02.rule | Structural rule | rgba(23,44,48,.12–.14) | colour | Header bottom edge, status bar top edge, sidebar edge | — |
| TOK-02.frame | Window outline | 0 0 0 1 rgba(23,44,48,.32) | shadow-ring | Active window edge | 3:1 against desktop is not required (WM area) |

### TOK-03 Content (light)

| ID | Name | Value | Use |
|---|---|---|---|
| TOK-03.ink | Primary text | `#172C30` | All body text, labels on light planes, inactive-plane labels |
| TOK-03.secondary | Secondary text | ink at 66% (`rgba(23,44,48,.66)`) | Sizes, dates, kind column, counts |
| TOK-03.tertiary | Hints, placeholders | ink at 50–55%; the placeholder in an enabled, empty text field is raised from 55% only as far as 4.5:1 against the field fill needs (7:1 in high contrast): ink 64% on the white light field, 55% on the dark field (exception recorded 2027-01-01; VER-31 reports the pair). The System colour list's `placeholderTextColor`, which Trellis 0.14.10 and later read for every hint in their own fields, tokens and text areas, is the same ink raised to reach that ratio over the field fill and every surface plane (a Trellis tokens field is transparent): ink 69% light, 55% dark | Placeholder, shortcut column, empty-state hints |
| TOK-03.disabledText | Disabled text | ink at 36–42% on light; `rgba(255,253,246,.78)` on coloured planes | Disabled labels |
| TOK-03.onColour | Text on family planes | `#FFFDF6` | Labels on petrol, cinnabar, olive, aubergine, saffron planes |
| TOK-03.link | Link | petrol face `#195D6C`, underline | Inline actions (e.g. Undo in a status bar) |
| TOK-03.icon | Icon stroke | ink at 74% (toolbar glyphs) or family colour (place/kind marks) | Glyphs |
| TOK-03.caret | Caret | ink | Text insertion point |
| TOK-03.selText | Selected text background | `#C9E3DF` (active) / `#E1E3DD` (inactive) | Text selection; same pair as list selection |
| TOK-03.marked | Marked (IME) text | underline 1 pt ink; current clause 2 pt | IME composition |

### TOK-04 Meaning

| ID | Name | Value | Notes |
|---|---|---|---|
| TOK-04.accent | Accent | app identity family (APP-01) | The window's own colour. Not used for selection. |
| TOK-04.control | Control accent | petrol family | Selected/on state of segments, tabs, checkboxes, radios, switches; dropdown openers; slider and progress fills. Never changes with the app identity colour. |
| TOK-04.focus | Focus | `#163E45` | Keyboard focus ring and focused field border; never a glow. |
| TOK-04.focusOnColour | Focus on coloured plane | `#FFFDF6` 2 pt inset | Focus inside a coloured region (junction groups, selected rail item). |
| TOK-04.selActive | Selection (active window) | `#C9E3DF` with ink text | Rows, cells, text. Optional 4 pt leading edge in the card family (Observatory). |
| TOK-04.selInactive | Selection (inactive window) | `#E1E3DD` with ink text | — |
| TOK-04.menuHot | Menu row highlight | `#D3E7E3` with ink text | Keyboard/pointer row in menus and popups (quiet style; DEC: saturated row rejected). |
| TOK-04.destructive | Destructive | cinnabar family | Destructive buttons need explicit wording (e.g. "Replace", "Empty Trash"). Colour alone never implies Return. |
| TOK-04.error | Error | cinnabar face `#A42314`; field border 1.5 pt + message | — |
| TOK-04.warning | Warning / in review | saffron family | Status pill "In review". |
| TOK-04.success | Success / active | olive family | Status pill "Active". |
| TOK-04.info | Information / complete | petrol family | Status pill "Complete". |
| TOK-04.draft | Draft / neutral status | aubergine family | Status pill "Draft". |
| TOK-04.dropTarget | Drop target | 2 pt inset ring petrol face + `#C9E3DF` fill at 50% | Drag and drop. |

Status meanings (TOK-04 success/warning/…) are **semantic and fixed**: they never move to avoid the identity colour (LAY-03).

### TOK-05 Family plane gradients by state

The surface of every family plane and every pressable control (SUR-01). `top` at y=0, `mid` at 55% of height, `bottom` at 100%. Pressed reverses the ramp (ST-04). The last column is the worst-case WCAG contrast of the specified label colour against the three stops. Values computed by `reference/render.js` (`tonesB` + `planeGradient`).

| Family | State | top | mid (55%) | bottom | Label | Worst label contrast |
|---|---|---|---|---|---|---|
| petrol | normal | `#1F7182` | `#195D6C` | `#164E5B` | `#FFFDF6` | 5.50 ✓ |
| petrol | hover | `#388FA0` | `#489CAB` | `#397D89` | `#FFFDF6` | 3.11 ⚠ large-text only |
| petrol | pressed | `#023944` | `#004857` | `#005160` | `#FFFDF6` | 8.78 ✓ |
| petrol | selected | `#13697A` | `#0C5563` | `#0C4753` | `#FFFDF6` | 6.16 ✓ |
| petrol | disabled | `#9CB0AE` | `#98A8A6` | `#95A39F` | `rgba(255,253,246,.78)` | — |
| petrol | inactive | `#84A4A8` | `#7E9A9D` | `#758D90` | `#172C30` | 4.15 ⚠ large-text only |
| cinnabar | normal | `#C0301A` | `#A42314` | `#901E11` | `#FFFDF6` | 5.61 ✓ |
| cinnabar | hover | `#E14627` | `#EA4C26` | `#C43E20` | `#FFFDF6` | 3.70 ⚠ large-text only |
| cinnabar | pressed | `#750100` | `#8A0000` | `#970800` | `#FFFDF6` | 8.78 ✓ |
| cinnabar | selected | `#B7260E` | `#9A1607` | `#871306` | `#FFFDF6` | 6.28 ✓ |
| cinnabar | disabled | `#D59F8D` | `#CB9A89` | `#C39787` | `rgba(255,253,246,.78)` | — |
| cinnabar | inactive | `#D68B78` | `#C78473` | `#B97B6B` | `#172C30` | 4.24 ⚠ large-text only |
| saffron | normal | `#DD9904` | `#CD8502` | `#B57302` | `#FFFDF6` | 2.39 ✗ fails |
| saffron | hover | `#F4B31F` | `#F9BB22` | `#D69C1B` | `#172C30` | 5.98 ✓ |
| saffron | pressed | `#995A00` | `#B46E00` | `#BC7700` | `#FFFDF6` | 3.56 ⚠ large-text only |
| saffron | selected | `#D49000` | `#C37C00` | `#AC6B00` | `#FFFDF6` | 2.64 ✗ fails |
| saffron | disabled | `#DABF95` | `#D5B892` | `#CCB18E` | `rgba(255,253,246,.78)` | — |
| saffron | inactive | `#DEBA83` | `#D7B07F` | `#C8A376` | `#172C30` | 6.21 ✓ |
| olive | normal | `#4E7A36` | `#3E6528` | `#345522` | `#FFFDF6` | 4.94 ✓ |
| olive | hover | `#689856` | `#74A46D` | `#5C8454` | `#FFFDF6` | 2.84 ✗ fails |
| olive | pressed | `#203F0D` | `#2A5011` | `#315918` | `#FFFDF6` | 7.99 ✓ |
| olive | selected | `#47732E` | `#365C1F` | `#2D4E1A` | `#FFFDF6` | 5.52 ✓ |
| olive | disabled | `#A7B393` | `#A0AB8E` | `#9CA58B` | `rgba(255,253,246,.78)` | — |
| olive | inactive | `#94A982` | `#8B9E7A` | `#809171` | `#172C30` | 4.31 ⚠ large-text only |
| aubergine | normal | `#6C4566` | `#623E5B` | `#54354E` | `#FFFDF6` | 7.68 ✓ |
| aubergine | hover | `#875E80` | `#9B7391` | `#7E5D76` | `#FFFDF6` | 3.92 ⚠ large-text only |
| aubergine | pressed | `#3E2239` | `#4D2A46` | `#522E4C` | `#FFFDF6` | 11.13 ✓ |
| aubergine | selected | `#643E5E` | `#593653` | `#4C2E47` | `#FFFDF6` | 8.60 ✓ |
| aubergine | disabled | `#B19FA3` | `#AE9C9F` | `#A8999A` | `rgba(255,253,246,.78)` | — |
| aubergine | inactive | `#A48C99` | `#9E8893` | `#927E88` | `#172C30` | 3.88 ⚠ large-text only |
| ivory | normal | `#F9F1E5` | `#F2E6D5` | `#E6D9C5` | `#172C30` | 10.46 ✓ |
| ivory | hover | `#FFFFF5` | `#FFFEF2` | `#F6ECDC` | `#172C30` | 12.47 ✓ |
| ivory | pressed | `#CEC0AC` | `#D9CEBD` | `#DDD3C4` | `#172C30` | 8.17 ✓ |
| ivory | selected | `#F0E9DC` | `#E8DCCB` | `#DED0BD` | `#172C30` | 9.60 ✓ |
| ivory | disabled | `#E2DCCF` | `#DFD8CA` | `#DCD4C4` | `rgba(23,44,48,.42)` | — |
| ivory | inactive | `#F9F1E5` | `#F2E6D5` | `#E6D9C5` | `#172C30` | 10.46 ✓ |
**CON-01 Contrast finding (must read).** With the owner's chosen label rule, saffron normal (2.39:1), saffron selected (2.64:1) and the hover states of petrol (3.11:1), olive (2.84:1) and cinnabar (3.70:1) fall below the 4.5:1 guideline for 14 pt semibold labels in REQUIREMENTS.md §5. v1.0 ships the owner's rule as the default **and must ship an "Accessible labels" setting** (TOK-11) that switches those cases to ink labels (saffron normal/selected → ink 8.1:1+; hover states → ink ≥ 6:1) and is forced on in high contrast. The test suite must report these pairs (VER-31). Do not silently change the default.

### TOK-06 State derivations (how the table above is computed)

All in OKLab. `mix(a,b,t)` interpolates OKLab components linearly; `shiftL(c,d)` adds `d` to OKLab L.

| ID | State | Derivation of (face, lip, shade) from the family tones |
|---|---|---|
| TOK-06a | normal | face, lip, shade as sampled |
| TOK-06b | hover | face' = shiftL(mix(face, hover, 0.75), +0.03); lip' = shiftL(lip, +0.024); shade' = shiftL(shade, +0.018) |
| TOK-06c | pressed | face' = shiftL(face, −0.075); lip' = shiftL(lip, −0.06); shade' = shiftL(shade, −0.045) |
| TOK-06d | selected (toggle on, checked segment) | face' = shiftL(face, −0.03); lip, shade shifted by 80% / 60% of that |
| TOK-06e | disabled | each tone = mix(tone, #D6D1C4, 0.66) |
| TOK-06f | inactive window | face, lip = mix(tone, #DDD9CF, 0.50); shade = mix(shade, #DDD9CF, 0.42). Ivory unchanged. |
| TOK-06g | plane stops | top = mix(face, lip, 0.60); mid = face; bottom = mix(face, shade, 0.30) |
| TOK-06h | pressed stops | top = mix(face, shade, 0.38); mid = face; bottom = mix(face, lip, 0.25) |

### TOK-07 Effects

| ID | Effect | Value |
|---|---|---|
| TOK-07a | Inset top light | 1 pt band along the upper edge of the silhouette: rgba(255,246,226,.26) on families; .70 on ivory; .40 on junction groups. Omitted when pressed, disabled or inactive. |
| TOK-07b | Inset bottom shade | 1 pt band along the lower edge: rgba(0,0,0,.18) on families; .10 on ivory; .06 pressed; .06 disabled/inactive; .14 junction groups. |
| TOK-07c | Control drop shadow | colour rgba(59,48,36,α), α = .32 normal/hover, .19 pressed, .14 disabled; blur 2.8 pt (pressed same); offset y = 1.7 pt (pressed 0.77 pt). Shape = the silhouette. |
| TOK-07d | Pressed occlusion | inside the silhouette: shadow of colour mix(face, shade, .8) at α .55, blur 2.4 pt, offset y 1.1 pt, cast from outside the shape (inner shadow). |
| TOK-07e | Plane top highlight (CSS-like planes) | inset 0 1 0 rgba(255,246,226,.26); bottom inset 0 −1 0 rgba(0,0,0,.18) |
| TOK-07f | Cast from a title plane onto its neighbour | 6 pt right, 0 down, 8 pt blur, −4 pt spread, rgba(20,40,10,.38) (olive) or the family shade at .35–.45 |
| TOK-07g | Window shadow (if the theme draws it) | active: 0 26 60 rgba(16,24,22,.42) + 0 2 6 rgba(16,24,22,.22); inactive: 0 12 30 rgba(16,24,22,.26). If the WM/compositor owns shadows, the theme draws none. |
| TOK-07h | Menu and popup shadow | 0 12 26 rgba(16,24,22,.26); cascades flipped to the left use −8 12 26. |
| TOK-07i | Sheet shadow | 0 18 40 rgba(16,24,22,.32) |
| TOK-07j | Label shadow on coloured planes | rgba(0,0,0,.22), blur 0.9 pt, offset y 0.5 pt. Never on ink labels, disabled or inactive. Header title: 0 1 1 rgba(0,0,0,.18). |
| TOK-07k | Seam light | 1.2 pt stroke rgba(255,246,226,.22) along a seam, clipped to the coloured side. Omitted when inactive. |
| TOK-07l | Seam shadow | coloured plane casts rgba(shiftL(shade,−.1), .30), blur 1.4 pt, offset 0.6 pt toward the neutral plane, 0.4 pt down. |
| TOK-07m | Neutral–neutral seam | 0.8 pt stroke rgba(120,100,70,.28) with a 0.8 pt light companion rgba(255,252,244,.8) offset +0.8 pt x. |

### TOK-08 Spacing, radii, sizes

| ID | Token | Value |
|---|---|---|
| TOK-08a | Spacing scale | 4, 8, 12, 14, 16, 20, 24, 26, 32 |
| TOK-08b | Header height | 60 |
| TOK-08c | Regular control height | 34 (buttons, groups, fields, path bar); 32 (dropdowns, fields in forms); 30 (window triad, compact header tools, menu rows) |
| TOK-08d | Prominent action height | 36 (card footer actions) – 40 (rare hero action; avoid in headers) |
| TOK-08e | Compact control height | 26 (status-bar switches), 24 minimum for fixed-frame nibs (GEO-07) |
| TOK-08f | Row heights | list 38, data table 40, menu 30, sidebar 40, column header 34–36 (v1.1: list, table and sidebar rows grew with the larger text of Cromatica Sans) |
| TOK-08g | Window corner radius | 6 (top corners drawn by the theme; bottom 6 where the theme owns the frame) |
| TOK-08h | Card radius | 5; table container 4; field 3; menu 3; sheet bottom corners 6 |
| TOK-08i | Sidebar width | 224 regular (180 minimum) |
| TOK-08j | Inspector width | 300 |
| TOK-08k | Focus ring | 1.5 pt `#163E45`, gap 1.6 pt outside the silhouette; inset variant 1.4 pt with 1.6 pt light separator |
| TOK-08l | Minimum hit target | 34 × 30 for header controls; 28 × 28 elsewhere; menu rows full width × 30 |

### TOK-09 Gradient implementation tolerance

Backends that interpolate in gamma sRGB must approximate the OKLab-derived three-stop ramp with ≥ 16 stops; the maximum ΔE2000 between the exact and approximated ramp must be ≤ 1.0 at every sampled point (VER-12).

### TOK-10 Palette variants

| ID | Variant | Status |
|---|---|---|
| TOK-10a | Sampled palette (default) | v1.0 default. |
| TOK-10b | Brief primitives | Optional setting; derives lip/shade/hover by the sampled OKLab offsets. Not required for v1.0. |
| TOK-10c | Coordinated palettes (Mediterraneo, Ultramarino, Botanica, Viola, Notturno) | Future; out of scope. |

### TOK-11 Accessible labels setting

Boolean, default off; forced on when the system requests high contrast. When on: saffron normal/selected/pressed use ink labels; hover states of every family use ink labels; inactive already uses ink. Applies everywhere labels sit on family planes, including status pills.
### TOK-12 Dark appearance — PROPOSED, UNREVIEWED (OPEN-01)

The owner has not reviewed a dark appearance. Implement the token plumbing so dark values can be swapped without code changes, ship dark **disabled by default**, and treat these values as a starting proposal for review.

| Token | Light | Dark proposal | Rule |
|---|---|---|---|
| chrome | `#E9E4D7` | `#22292A` | petrol-tinted graphite |
| header | `#EFEADF`→`#E6E0D2` | `#2A3233`→`#232A2B` | — |
| canvas | `#F8F7F2` | `#1B2122` | — |
| content | `#FFFEFB` | `#161B1C` | — |
| sidebar | `#DDE4DB`→`#D6DED4` | `#1F2826`→`#1C2423` | — |
| menu / sheet | `#FBF8F1` | `#283031` | — |
| ink | `#172C30` | `#E9EEEA` | — |
| selActive / selInactive | `#C9E3DF` / `#E1E3DD` | `#2D5257` / `#30373A` | — |
| menuHot | `#D3E7E3` | `#33585D` | — |
| focus | `#163E45` | `#9ED3DA` | — |
| family planes | TOK-05 | identical hues; plane stops lifted by OKLab L +0.04 so planes separate from dark surfaces | — |
| ivory family (neutral buttons) | ivory | **graphite** family: face `#3A4345`, lip `#4C5759`, shade `#232A2C`, label `#E9EEEA` | ivory never appears on dark |
| inactive mix target | `#DDD9CF` | `#2E3536` | — |

Contrast must be re-measured for every pair (VER-30) before dark can be enabled.

### TOK-13 High contrast

When the system requests high contrast (or the user enables it in theme settings):

1. Gradients become flat `mid` colours; inset light/shade bands and all shadows are removed.
2. Every pressable control and plane gets a 1.5 pt border in ink (light) or white (dark).
3. Labels follow TOK-11 (accessible labels forced on), target ≥ 7:1.
4. Focus ring becomes 3 pt, `#000000` on light, `#FFFFFF` on dark, with a 1.5 pt opposite-colour separator.
5. Selection uses the system highlight and highlighted-text pair if the platform provides one, otherwise `#0C4752` with white text.
6. Inactive windows: identity plane keeps its muted colour plus a 1.5 pt ink border; title text ink.
7. Seams are kept as 1.5 pt ink lines (the curve remains the same shape).

---

## 5. Typography

### TYP-01 Family

**Cromatica Sans**, bundled with the theme. It is Alegreya Sans (Huerta Tipográfica, SIL Open Font License 1.1) with one change: the digits U+0030–U+0039 map to Alegreya's **tabular lining** figures instead of its old-style default, and the family is renamed so it never clashes with an installed Alegreya Sans. Outlines, spacing, kerning and every other feature are unchanged. The built files are in `fonts/` (ART-05); the derivation is reproducible with `fonts/build-cromatica-sans.py`.

| Weight | File | Used for |
|---|---|---|
| 400 Regular (+ Italic) | `CromaticaSans-Regular.ttf`, `-Italic.ttf` | body, control text, lists, ivory labels, secondary text |
| 500 Medium (+ Italic) | `CromaticaSans-Medium.ttf`, `-MediumItalic.ttf` | **every role that was semibold in v1.0**: window and card titles, labels on coloured planes, column headers, pills, section headings, the current path segment, selected sidebar and menu items, commands in the app menu |
| 700 Bold (+ Italic) | `CromaticaSans-Bold.ttf`, `-BoldItalic.ttf` | the B glyph in editor toolbars and application-requested bold only; the theme never uses bold for its own chrome (owner decision, DEC-14) |

Fallback chain if the bundled font cannot be loaded (FB-07): installed Alegreya Sans (with `lnum` + `tnum` requested if the text system supports OpenType features) → Source Sans 3 (weight 600 in place of 500) → DejaVu Sans → the toolkit default. Respect the user's application font size setting: the sizes below are defaults at 100% text scale and scale with the user's text size. If the user explicitly chooses a different application font, the theme follows it and keeps the roles' sizes and weights.

**Why these sizes.** Alegreya Sans sets about 12% smaller than Source Sans 3 at the same point size, so every v1.0 size was multiplied by 16.5/14.5 (owner approved the file-name size of 16.5 on the prototype) and rounded to 0.5 pt.

### TYP-02 Roles

| ID | Role | Size / weight | Line height | Colour | Notes |
|---|---|---|---|---|---|
| TYP-02a | Window title (in identity plane) | 26 / 500, no tracking | 1.1 | `#FFFDF6` (inactive: ink) | single line, ellipsis |
| TYP-02b | Window subtitle | 15 / 400 | 1.1 | same as title at 86% opacity | single line, ellipsis; document name, location, record count |
| TYP-02c | Card title (in a title plane) | 25 / 500 | 1.0 | `#FFFDF6` | count beside it 16 / 400 at 85% |
| TYP-02d | Detail title (in a title plane) | 25 / 500 | 1.0 | `#FFFDF6` | ellipsis at the plane's maximum width |
| TYP-02e | Sheet / alert title | 21.5 / 500 | 1.2 | ink | wraps |
| TYP-02f | Section heading (sidebar, menus) | 15 / 500 | 1.2 | ink 62% | sentence case, no tracking, no capitals |
| TYP-02g | Body / control text | 16 / 400 | 1.4 | ink | menus, fields, sidebar items 17/400 |
| TYP-02h | Button label | 16 / 500 (15 / 500 in compact controls) | — | per TOK-05 | centred optically (GEO-05) |
| TYP-02i | Junction-group labels | 16 / 400 on ivory regions; 16 / 500 on family regions; current path segment 500 | — | — | — |
| TYP-02j | List primary | 16.5 / 400 | 1.3 | ink | file names; Observatory rows 17 / 400 |
| TYP-02k | List secondary columns | 16 / 400 | — | ink 66% | sizes right-aligned with tabular figures |
| TYP-02l | Column header | 15.5 / 500 | — | white on family plane, or tinted per TOK-02.tableHeadTint | — |
| TYP-02m | Status pill | 15 / 500 | — | per family label rule | min width 96 |
| TYP-02n | Shortcut column | 14 / 400 | — | ink 50% | right-aligned |
| TYP-02o | Status bar | 15 / 400 | — | ink 72% | — |
| TYP-02p | Tooltip | 15 / 400 | 1.35 | ink | max 320 wide, wraps |
| TYP-02q | Documents and web content | application-owned | — | — | never restyled by the theme |

### TYP-03 Text rules

Use native text measurement (ascent, descent, advance) for every layout calculation; never hard-code a baseline offset. Truncate with a trailing ellipsis unless the control is a path (middle-collapse, CMP-41). **Figures are always lining and tabular** (owner decision, DEC-15), in lists, tables, fields, status bars and running text alike: one rule, no feature switching. Cromatica Sans gives this by default; with a fallback font, request lining tabular figures if the text system can, and accept its defaults if it cannot. Sentence case everywhere; no tracked capitals; no middle-dot meta strings; no arrows appended to labels.

---

### TYP-04 Making the bundled font available (verify on target)

The font must be usable by every application that loads the theme, without the user installing anything.

1. **Preferred:** at theme activation, before any font is requested, register the bundle's `Resources/Fonts` directory with the backend's font system for this process. On the cairo/fontconfig backend this is `FcConfigAppFontAddDir(NULL, <path>)` followed by whatever cache refresh the backend's font enumerator needs (verify where GNUstep's `GSFontEnumerator` reads its list and whether it must be rebuilt; TYP-VER-01). Unregister nothing on deactivation; the theme simply stops requesting the font.
2. **If per-process registration is impossible:** the theme's `make install` also installs the six files to the user's or the system font directory (`~/.local/share/fonts/Cromatica Sans/` or `/usr/local/share/fonts/`), with `OFL.txt` and `FONTLOG.txt`, and runs `fc-cache`.
3. **Never** depend on OpenType feature selection for lining figures; the derived font makes it unnecessary.
4. Set the theme's default fonts through the theme's defaults (`NSFont`, `NSBoldFont`, `NSUserFixedPitchFont` untouched, `NSControlContentFont`, `NSLabelFont`, `NSMenuFont`, `NSTitleBarFont`, `NSToolTipsFont`, `NSMessageFont`; verify the exact default keys libs-gui reads) so ordinary applications pick up Cromatica Sans at TYP-02g sizes. `NSBoldFont` maps to **Medium**, not Bold, so `[NSFont boldSystemFontOfSize:]` gives the theme's emphasis weight (verify that an app explicitly asking for 700 still gets Bold through the font manager).
5. Acceptance: TYP-VER-01 (font registered; `[NSFont fontWithName:@"CromaticaSans-Medium" size:16]` non-nil in a fresh app), TYP-VER-02 (digits in a table column align exactly: the advance of "1" equals the advance of "0"), TYP-VER-03 (the font is used in menus, alerts, tooltips and window titles drawn by libs-gui).

## 6. Geometry

### GEO-01 The Cromatica silhouette

For a control of width W and height H (≥ 20):

```
rTL = ( min(0.62·H, 0.30·W),  min(0.56·H, 0.45·W) )   // elliptical (rx, ry), top-left
rBR = ( min(0.50·H, 0.30·W),  min(0.48·H, 0.45·W) )   // elliptical (rx, ry), bottom-right
s   =   min(2.2, W/4, H/4)                              // circular, top-right and bottom-left
```

Outline, clockwise from the top edge: move to (rTL.x, 0); line to (W−s, 0); quarter circle radius s to (W, s); line to (W, H−rBR.y); quarter ellipse centred (W−rBR.x, H−rBR.y) to (W−rBR.x, H); line to (s, H); quarter circle to (0, H−s); line to (0, rTL.y); quarter ellipse centred (rTL.x, rTL.y) to (rTL.x, 0); close. Approximate each quarter with one cubic using k = 0.5522847498 on each axis.

Worked values: W=96, H=34 → rTL = (21.08, 19.04), rBR = (17.00, 16.32), s = 2.2. W=134, H=30 (triad) → rTL = (18.6, 16.8), rBR = (15.0, 14.4).

The silhouette is identical in every state: pressing, hovering, focusing or selecting never changes geometry or layout (GEO-06). For right-to-left layouts, mirror horizontally (the large corners become top-right and bottom-left).

### GEO-02 Compact silhouette (H < 20, checkboxes, slider thumbs)

All four corners circular with r = min(2.6, W/4, H/4). Used by: checkbox (16 × 16), slider thumb (16 × 18), switch thumb, scroller knob.

### GEO-03 The junction seam

A junction group is **one** silhouette (GEO-01 applied to the whole group's W × H) partitioned by seams. For a seam centred at x = m in a group of height H:

```
a  = min(0.40·H, 18)
P0 = (m + a, 0)   P1 = (m + a, 0.33·H)   P2 = (m − a, 0.67·H)   P3 = (m − a, H)
```

The seam leans down-left (top to the right of bottom). Region i is bounded by seam i−1 on the left and seam i on the right; each region is filled exactly once from the same curve (never two independently computed edges). **Hit testing must use the same curve**: for a pointer at (x, y), find t with B_y(t) = y (monotonic; bisection to 1e−3 pt) and compare x with B_x(t). If the native control cannot hit-test a curve, keep the seam visually inside one region's rectangle and record the limitation (HIT-01, FB-05). Never paint a region of one action over another action's hit rectangle.

Region widths for measured labels: `w_i = ceil(label_i) + 2·pad + (i>0 ? 0.9·a : 0) + (i<n−1 ? 0.3·a : 0)`; pad = 16 regular, 14 path bars, 13 compact; icon-only region width = round(1.2·H); icon + label adds 22.

### GEO-04 Push-button sizing

```
W = max( round(2.4·H),  ceil(labelAdvance) + 2·max(16, 0.48·H) + (icon ? 22 : 0) )
icon-only: W = round(1.25·H)
```

Grow for longer (translated) labels; never shrink a label to fit. Compression order when a host frame is fixed and too small: reduce padding to 10, then truncate the label with an ellipsis; never clip the silhouette.

### GEO-05 Label placement (optical centre)

The label's centre is offset up and left from the geometric centre by `o = (min(1.4, 0.045·H) − min(3.2, 0.09·H)) / 2` (−0.9 pt at H ≥ 36; −0.77 pt at H = 34). Baseline = centreY + capHeight/2. With an icon: total = labelAdvance + 24; icon centre at x0 + 8 and label start at x0 + 24, where x0 = centreX − total/2. Checkmark for selected toggles: size 0.62·fontSize, gap 0.32·fontSize, stroke max(1.4, 0.16·size), round caps; path (0, .52s) → (.36s, .86s) → (s, .12s).

### GEO-06 Invariance

No state changes a control's frame, hit rectangle, label position or neighbours' positions. Pressed displacement is 0 (`-buttonPushInOffsetForCell:` returns zero). Any animation interpolates colour only.

### GEO-07 Density tiers and fixed frames

| Tier | Height | Use | Silhouette |
|---|---|---|---|
| Regular | 34 (32 for form dropdowns/fields) | default | GEO-01 |
| Header | 30 | toolbar tools when header is constrained, window triad | GEO-01 |
| Compact | 24–28 | fixed-size nib/Gorm frames that cannot grow; status-bar switches (26) | GEO-01 if H ≥ 20, else GEO-02 |

Never resize a fixed nib frame. Draw the silhouette inside whatever frame the host provides, using its H; label size 15 below H = 28.

### GEO-08 Raster rules

Lay out in points; convert to device pixels once with the backing scale s. Fill edges land on device pixels; 1-device-pixel strokes centre on the pixel ((floor(s·x)+0.5)/s). Curves are antialiased, never rounded independently. The 1 pt inset bands (TOK-07a/b) are drawn by clipping to the silhouette and filling the region between the silhouette and a copy translated by ±1 pt, so they follow the curves exactly.

---

## 7. Surface model (SUR)

### SUR-01 One continuous surface

Every coloured plane and pressable control is painted in this order:

1. **Drop shadow** (pressable controls only, TOK-07c), using the silhouette.
2. **Fill** the silhouette with the vertical three-stop gradient for the current state (TOK-05/TOK-06g; pressed uses TOK-06h), from y = 0 to y = H.
3. **Inset top light** (TOK-07a) unless pressed, disabled or inactive.
4. **Pressed occlusion** (TOK-07d) when pressed.
5. **Inset bottom shade** (TOK-07b).
6. **Focus ring** (TOK-08k) when keyboard focus is on the control and the window is active.
7. **Label or glyph**, with the label shadow (TOK-07j) only on light labels.

There is no face/plinth layering, no crescent, no bevel band, no rim highlight, no specular term and no inner outline. The only additional lines permitted inside a control are junction seams (TOK-07k/l/m).

### SUR-02 Flat planes

Planes that are not pressable (identity plane, title planes, column headers in a family, sidebar selection, status pills, kind tiles, menu rail selection) use steps 2, 3 (as TOK-07e) and 5 only, with the same gradient formula. This is what makes buttons and planes read as one material.

### SUR-03 Neutral surfaces

Chrome, canvas, content, sidebar and menus are flat or use the gentle gradients in TOK-02. They carry no inset bands except the structural rules listed there.

### SUR-04 Caching

Cache rendered surfaces keyed by (role, family, state flags, W, H, backing scale, appearance generation, accessible-labels flag, app-colour generation). Invalidate only the affected keys on appearance, app-colour or scale changes. Drawing must be side-effect free: never mutate cell font, image or state during draw (REQUIREMENTS §3 Adwaita lesson).

---

## 8. State model (ST)

### ST-01 Orthogonal inputs

Track separately: role (ordinary, default, destructive, toggle, segment, tab, path, opener), value (off, on, mixed), enabled, pointer (none, hover, armed = pressed inside, captured-outside), key window (active / inactive), keyboard focus, validation (valid / invalid), appearance (light / dark / high contrast), accessible labels, reduced motion. GNUstep's GSThemeControlState values (normal, first responder, disabled, highlighted [± first responder], selected [± first responder]) map onto these; hover and key-window status must be tracked separately (verify availability; if hover is unavailable, the hover appearance is simply never shown).

### ST-02 Precedence (highest first)

1. disabled → TOK-06e; no hover, no pressed; value still drawn (a disabled checked box shows its check).
2. inactive window → TOK-06f; no hover; focus not drawn; value and selection still drawn (selection uses selInactive).
3. pressed (armed and pointer inside) → TOK-06c + reversed ramp + occlusion.
4. selected / on (toggles, segments, tabs, checked boxes) → TOK-06d in the control accent family (petrol) unless the component says otherwise.
5. hover → TOK-06b.
6. normal.

Focus is drawn on top of any of 3–6. Invalid (fields) is drawn together with focus: border becomes cinnabar 1.5 pt, focus ring still drawn outside it.

### ST-03 Hover

Hover moves each family toward its sampled hover colour (cinnabar → orange, petrol → cyan, saffron → bright yellow, olive → leaf green, aubergine → lilac). Saffron's label turns ink while hovered. Ivory brightens toward its lip. Hover never changes geometry.

### ST-04 Pressed

The ramp inverts (dark top, light bottom), the inset top light is removed, an occlusion shadow falls from the top edge, the drop shadow shrinks to α .19 and offset 0.77 pt. The label does not move.

### ST-05 Pointer behaviour

Pointer down inside → armed (pressed look). Drag outside while held → normal look, still captured. Drag back inside → pressed look. Release inside → action fires once. Release outside → no action. Escape while held → cancel, no action. Keyboard: Space presses on key-down and fires on key-up; Return fires the window's default button only (role, not colour, decides this).

### ST-06 Focus

Keyboard focus shows only when focus arrived by keyboard (`:focus-visible` semantics) and the window is key. The ring is outside the silhouette (TOK-08k); if the host clips outside the frame, use the inset variant. Inside junction groups and on coloured planes the focus is a 2 pt inset `#FFFDF6` ring on the focused region (TOK-04.focusOnColour). Never a glow.

### ST-07 Default button

The default (Return) button has no colour of its own; it is whatever role it has (e.g. "Keep both" is ivory). Mark it with a **2 pt inset ring in the control accent at 35% opacity** inside the silhouette when the window is active, and announce "default button" to accessibility. Decision needed on the exact marker (OPEN-04); this is the proposed v1.0 marker.

### ST-08 Idle

After any interaction settles, the number of self-triggered repaints must be zero (VER-20). No timers in drawing code.

---

## 9. Motion (MOT)

v1.0 is designed to be complete without motion. Optional transitions interpolate **colour only**, never geometry:

| ID | Trigger | Property | Duration | Easing | Reduced motion |
|---|---|---|---|---|---|
| MOT-01 | hover in/out | plane colours | 120 ms | smoothstep 3t²−2t³ | instant |
| MOT-02 | identity plane hover / open | brightness | 120 ms | ease-out | instant |
| MOT-03 | identity chevron on menu open | rotate 180° | 150 ms | ease-out | instant |
| MOT-04 | press | none (instant) | 0 | — | — |
| MOT-05 | menus, sheets, popups | appear instantly | 0 | — | — |
| MOT-06 | indeterminate progress | segment travel | 1.2 s loop | linear | static alternating marks |

Interrupted transitions start from the current interpolated colour. Endpoints are identical with and without motion.
---

## 10. Component records

Conventions for every record below:

- **States** follow ST-01…ST-08 unless the record lists a delta. The shared state table is:

| State | Trigger | Visual delta | Geometry delta | Action | Expected focus | Test |
|---|---|---|---|---|---|---|
| normal | settled | TOK-05 normal | none | — | unchanged | VER-40 |
| hover | pointer enters (active window) | TOK-06b | none | — | unchanged | VER-41 |
| pressed | pointer down inside / Space down | TOK-06c, reversed ramp, occlusion | none | fires on release inside / Space up | unchanged | VER-42 |
| selected | value on | TOK-06d in control accent | none | — | unchanged | VER-43 |
| focused | keyboard focus | ring TOK-08k | none | — | this control | VER-44 |
| disabled | host disables | TOK-06e | none | none | skipped by Tab | VER-45 |
| inactive | window not key | TOK-06f | none | first click activates window (platform rule) | not drawn | VER-46 |

- **Control accent** (TOK-04.control): petrol. Selected segments, tabs, checked boxes, dropdown openers, sliders and progress fills use petrol regardless of the window's identity colour. Titles and structural planes are the only surfaces that avoid the identity colour (LAY-03).
- **Owner** column values: *custom* (theme draws it), *inherited* (superclass draws it), *host-owned* (application decides), *unsupported*.
- **Native styles.** AppKit has no "primary" or "destructive" button concept beyond the default (Return) button. v1.0 therefore draws every ordinary push button in **ivory** unless the host opts in with a theme style name. Proposed style names (verify the style mechanism — e.g. `-setGSThemeStyle:` used by Trellis — on the target libs-gui): `CromaticaPrimary` (cinnabar), `CromaticaDestructive` (cinnabar; requires explicit wording), `CromaticaSuggested` (petrol), `CromaticaFamily-<family>` (any family). Unknown style names fall back to ivory.

### CMP-01 Push button (ordinary)

| Item | Specification |
|---|---|
| Owner | custom (`NSButtonCell`, rounded/regular bezel styles); unknown bezel styles inherited |
| Anatomy | silhouette (GEO-01), fill, inset bands, drop shadow, label, optional 16 pt icon |
| Family | ivory; label ink `#172C30` 16/500 |
| Size | H 34 (frame height if host-fixed); W per GEO-04; minimum 82 at H 34 |
| Content rect | silhouette inset 16 horizontally (0.48·H if larger) |
| Hit rect | the control frame (rectangle); visual corners are inside it. Do not shrink the hit area to the curve for a standalone button. |
| Focus bounds | silhouette grown by gap 1.6 + ring 1.5 → reserve 3.1 pt outside the frame, or use the inset ring if the parent clips |
| Drawing order | SUR-01 |
| Keyboard | Space activates; Return only if this is the default button (ST-07) |
| Accessibility | role button; label from title; default button announced |
| RTL | silhouette mirrored; icon moves to the trailing side of the label only if the host mirrors it |
| Fallback | unknown bezel → superclass; theme deactivated → stock |
| Failure example | a face outline or second edge visible inside the silhouette (VER-13); label shifts on press (VER-14) |
| Acceptance | VER-40…46, VER-13, VER-14, VER-31 |

### CMP-02 Primary button

As CMP-01 with family cinnabar (style `CromaticaPrimary` or Trellis `button/primary`). Label `#FFFDF6`. Use at most one per window region (e.g. New project in a header, Save changes in a card footer may instead use petrol via `CromaticaSuggested`). Primary colour never implies Return.

### CMP-03 Destructive button

As CMP-02 (cinnabar) and the label must name the consequence ("Replace", "Delete", "Empty Trash"). In dialogs it is separated from safe actions by flexible space (DLG-02). Never the default button unless the host explicitly makes it so.

### CMP-04 Header tool and icon button

| Item | Specification |
|---|---|
| Owner | custom (button cells in the header/toolbar zone) |
| Family / size | ivory; H 34 (30 in constrained headers); icon-only W = round(1.25·H) |
| Glyph | 16 pt stroke icon (ART-02), stroke 1.6, ink at 74%; disabled 36% |
| Grouping | adjacent related tools form a junction group (CMP-06) rather than separate buttons |
| Accessibility | icon-only buttons must have an accessible label (host supplies; theme never invents) |
| Acceptance | VER-40…46, VER-47 (accessible label present) |

### CMP-05 Toggle button

As CMP-01; when on, draws selected (TOK-06d) in the control accent with `#FFFDF6` label and a leading checkmark (GEO-05) only if the host uses a checkmark image; mixed state draws a horizontal bar glyph instead of the check. Pressing a selected toggle shows pressed on top of selected.

### CMP-06 Junction group (linked actions)

| Item | Specification |
|---|---|
| Owner | custom when the host uses a segmented control in momentary mode or a Trellis composition; otherwise separate buttons (FB-05) |
| Examples | Back │ Forward (history), Back │ Edit │ Save, B │ I │ U, the window triad (WIN-04) |
| Geometry | one silhouette over the group (GEO-01 with the group's W, H); seams per GEO-03; region widths per GEO-03 |
| Regions | each region has its own family (ivory default; a primary region may be cinnabar or petrol) and its own state (hover, pressed, disabled) |
| Drawing order | shadow of the group silhouette → neutral regions → coloured regions with seam shadow (TOK-07l) → seam light on coloured edges (TOK-07k) → neutral–neutral seam lines (TOK-07m) → group inset bands (TOK-07a .40 / b .14) → per-region focus (inset 2 pt, focused region only) → labels/glyphs |
| Hit rects | curved regions per GEO-03 (HIT-01). Pointer in region i arms only region i. |
| Keyboard | each region is a separate focus stop in Tab order (left to right; reversed in RTL); Space/Return activate the focused region |
| Accessibility | group with a label; each region a button with its own label |
| Failure example | hovering near a seam highlights the wrong region (VER-50); seam drawn twice producing a dark line (VER-51) |
| Acceptance | VER-40…46, VER-50, VER-51, VER-52 (seam rendering identical at 1×, 1.5×, 2×) |

### CMP-07 Segmented control (select-one / select-any / momentary)

| Item | Specification |
|---|---|
| Owner | custom (`NSSegmentedControl`/`NSSegmentedCell`) |
| Geometry | junction group (CMP-06); H 34 (28 compact, 26 in status bars); segment widths measured (GEO-03) unless the host fixes them |
| Families | unselected ivory, selected control accent (petrol) with `#FFFDF6` 500 label |
| Modes | select-one: radiogroup semantics; select-any: each segment toggles; momentary: behaves as CMP-06 (no persistent selection) |
| Keyboard | select-one: Left/Right/Home/End move selection and focus (roving tab index); select-any/momentary: Tab between segments |
| Invariance | pressing a selected segment leaves the group frame fixed; selection change never re-measures widths |
| Fallback | if cells are drawn independently by libs-gui and cannot share one path, draw straight joins (no curve) and keep colours (FB-05) |
| Acceptance | VER-40…46, VER-50, VER-53 (selection after relayout persists) |

### CMP-08 Tabs (tab view)

| Item | Specification |
|---|---|
| Owner | custom (`NSTabView` tab strip) |
| Geometry | junction group, H 32 (28 compact), region width = label + 2·20 (+seam allowances); the strip sits above its content panel; the panel's top border is the content rule (TOK-02.rule) |
| Families | unselected ivory, selected control accent |
| Placement | top tabs only are custom; side/bottom tabs inherited in v1.0 |
| Overflow | when tabs exceed the width, inherited native scrolling/overflow behaviour; if none, truncate labels to a minimum of 4 characters + ellipsis |
| Keyboard | Left/Right move between tabs when the strip has focus (native behaviour preserved) |
| Acceptance | VER-40…46, VER-53 |

### CMP-09 Path bar (breadcrumb)

| Item | Specification |
|---|---|
| Owner | host-owned control drawn with theme surfaces (Trellis composition or `NSPathControl` if themed; verify) |
| Geometry | junction group, H 34 (30 in compact windows), pad 14; first segment has a 16 pt place glyph |
| Families | each **place** segment (Home, Documents, Downloads, Pictures, Trash, or any place defined by the host) uses its place family; ordinary folders are ivory; the current (last) segment is 500 weight |
| Collapse (CMP-41) | when more than 4 segments, keep the first, every place segment and the last two; replace each run of hidden segments with one "…" segment that navigates to the deepest hidden folder |
| Interaction | each segment is a button; activating navigates; the current segment does nothing |
| Accessibility | navigation landmark "Location"; current segment `aria-current=location` equivalent |
| Example | Home (petrol) ╱ Documents (olive) ╱ Letters (ivory, 500) |
| Acceptance | VER-50, VER-54 (collapse rule), VER-55 (two-colour seam rendering) |

### CMP-10 Pop-up button (dropdown)

| Item | Specification |
|---|---|
| Owner | custom bezel (`NSPopUpButtonCell`); list drawn by menu hooks (MNU-02) |
| Geometry | junction group of two regions: value region (ivory, W − 38) and opener region (control accent, 38 wide); H 32 (34 in toolbars) |
| Value text | 16/400, left-aligned at 12 pt, ellipsis before the seam (stop at seam − 8) |
| Opener glyph | chevron: points (cx − s, cy − s/2) → (cx, cy + s/2) → (cx + s, cy − s/2), s = 0.16·H, stroke 1.7 round, `#FFFDF6`; flipped vertically while open |
| Hit rect | whole control (one target; the seam is visual only) |
| Open list | attached below the control, left edges aligned, minimum width = control width, top-left corner square (MNU-02); the current item carries a check; the list does not reposition to put the selected item under the pointer (decision: attached list) — if libs-gui forces native placement, accept native placement |
| Keyboard | Space/Return/Down open; arrows move; Return selects; Escape closes and returns focus |
| Disabled | both regions disabled tones; chevron disabled label colour |
| Failure example | idle repaint loop after selection (VER-20); chevron drawn by mutating the cell image (forbidden by SUR-04) |
| Acceptance | VER-20, VER-40…46, VER-56 (attached placement), VER-57 (keyboard) |

### CMP-11 Pull-down button (menu button)

As CMP-10 with the value region showing the fixed title; the opener glyph is the same chevron. When the button is icon-only (e.g. "More"), it is CMP-04 with a chevron badge 8 pt to the right of the icon.

### CMP-12 Combo box

As CMP-10 but the value region is an editable field (CMP-13 interior, white `#FFFFFF`, text inset 10) and the opener region is a separate hit target. The field editor, selection, IME and undo remain native. Focus ring surrounds the whole silhouette when the field is focused.

### CMP-13 Text field

| Item | Specification |
|---|---|
| Owner | custom bezel (`NSTextFieldCell` bezeled); interior via field editor background |
| Geometry | rectangle, radius 3, H 32 (34 in headers), text inset 10 (8 when H < 28); **no Cromatica silhouette on editable fields** (INT-02b counterexample) |
| Surface | `#FFFFFF`, 1 pt border rgba(23,44,48,.24), inset shadow 0 1 2 rgba(23,44,48,.10) |
| Focus | border `#163E45` + 1 pt outer ring `#163E45` (total 2 pt) |
| Invalid | border cinnabar `#A42314` 1.5 pt; a 14 pt "!" glyph at the trailing edge if the host supplies validation; message text below is host-owned |
| Read-only | `#F8F7F2` fill, border at 50% |
| Disabled | `#F3F0E8` fill, text 40% |
| Placeholder | ink 50% |
| IME | marked text TOK-03.marked; candidate window native |
| Acceptance | VER-60 (focus + invalid + inactive combination), VER-61 (IME), VER-62 (field editor keeps undo) |

### CMP-14 Secure field

CMP-13 geometry; bullets drawn by the toolkit; no reveal control in v1.0 (inherited if the toolkit provides one).

### CMP-15 Search field

CMP-13 with a 14–16 pt search glyph (ART-02 `search`) at 10 pt from the leading edge, text starting at 34; clear button inherited (native) when non-empty. In headers: H 34, flexible width 130–300 (shrinks before neighbouring controls overflow, WIN-03).

### CMP-16 Multi-line text view

Content `#FFFFFF` (or `#FFFEFB` when embedded in a card); no bezel unless the host requests one (then CMP-13 border). Selection TOK-03.selText; caret ink. Document fonts and colours are host-owned.

### CMP-17 Token field

Inherited behaviour. Tokens drawn as small flat ivory planes, radius 2/2/8/2 (opposing large bottom-right, elliptical 100% height), H 22, 15/400. No per-token families.

### CMP-18 Checkbox

| Item | Specification |
|---|---|
| Owner | custom (switch-type `NSButtonCell` image/bezel) |
| Geometry | 16 × 16 compact silhouette (GEO-02); label gap 8; label 16/400 |
| Off | ivory surface (SUR-01) |
| On | control accent (petrol) surface + check: polyline (3.8, 8.8) → (6.8, 11.8) → (12.2, 5.4) scaled to 16 pt, stroke 1.6 round, `#FFFDF6` (ink when inactive) |
| Mixed | petrol surface + horizontal bar (4, 8) → (12, 8), stroke 1.8 |
| Disabled | value still drawn (check visible in disabled label colour) |
| Hit rect | glyph + label (native) |
| Focus | ring around the glyph only (native focus rect may include label; follow native) |
| Acceptance | VER-40…46, VER-63 (disabled checked still shows check), VER-64 (150% scale crispness) |

### CMP-19 Radio button

16 × 16 circle (not the Cromatica silhouette): off = ivory surface, 1 pt rim rgba(23,44,48,.22); on = petrol surface + centred `#FFFDF6` dot radius 3.5. Round the resting dot to whole device pixels at each scale (REQUIREMENTS §3 WinUI lesson). Arrow keys move within the group (native).

### CMP-20 Switch

40 × 22 track: off = TOK-02.track recessed; on = petrol plane. Thumb 18 × 18 compact silhouette (GEO-02) ivory surface with drop shadow, inset 2. Disabled keeps position. If libs-gui has no switch control, inherited checkbox is used (FB-06).

### CMP-21 Slider

| Item | Specification |
|---|---|
| Owner | custom (`NSSliderCell` bar and knob) |
| Track | 6 pt high, radius 3, TOK-02.track recessed; filled part from the minimum to the thumb centre uses the petrol plane gradient (lip → face) |
| Thumb | 16 × 18 compact silhouette, ivory surface, drop shadow; pressed = TOK-06c |
| Position | thumb centre x = x0 + t·(x1 − x0) with native travel endpoints and normalised value t |
| Ticks | 1 × 4 at 3 pt from the track, ink 40%; native count and labels |
| Vertical | transpose axes; fill from bottom |
| Acceptance | VER-65 (endpoints reachable), VER-40…46 |

### CMP-22 Stepper

Two stacked halves in one 18 × 28 silhouette (GEO-02 radius), divided by a 1 pt rule rgba(23,44,48,.18); chevrons 8 × 4, stroke 1.6. Each half presses independently (pressed half only reverses its ramp). Repeat behaviour native.

### CMP-23 Progress indicators

| Variant | Specification |
|---|---|
| Determinate bar | track 8 pt high, radius 4, TOK-02.track; fill = petrol plane gradient, width t·W, leading cap follows track radius; at t = 0 no fill |
| Status colour | host may request a family (e.g. cinnabar for error) through a style name; default petrol |
| Indeterminate bar | segment 0.28·W travelling from −0.28·W to W over 1.2 s (MOT-06) using the native animation mechanism; reduced motion: static alternating 8 pt marks |
| Spinner | 12 radial strokes 1.5 pt from r 4 to r 7, opacity ramp .15–1, ink; reduced motion static |
| Rule | the theme adds no timer of its own |

### CMP-24 Level indicator and storage bar

Level indicator: as determinate progress; when the host supplies warning/critical thresholds, the fill uses saffron / cinnabar families. **Storage bar** (Files status bar): 210 × 12, silhouette radius 2/2/6/2 (bottom-right elliptical 100% height), segments filled with family plane gradients in category order, each segment's right edge a slanted seam (parallelogram, 5 pt lean), last empty part TOK-02.track; accessible description lists each category and size.

### CMP-25 Scroller

| Item | Specification |
|---|---|
| Owner | custom (`-defaultScrollerWidth` = 14; knob and slot) |
| Slot | flat, `rgba(23,44,48,.04)` over the content, 1 pt leading rule rgba(23,44,48,.10) |
| Knob | compact silhouette radius 3, inset 3 pt across, ivory shade tone `mix(ivory face, ivory shade, .6)`; hover/drag: petrol plane |
| Length | L = min(T, max(24, T·v)); position p = t·(T − L) |
| Arrows | inherited if the toolkit draws them; no decoration |
| Width | layout width must equal painted width (VER-66) |
### CMP-26 Table view and column header

| Item | Specification |
|---|---|
| Owner | custom header cells and selection colours; cell content host-owned |
| Container | content `#FFFEFB` (or `#FFFFFF`), radius 4 when inside a card, else square |
| Column header | H 34–36. Two variants: (a) **family header plane** when the table is the main content of a place or card (Files list header in the place family; SUR-02 with `#FFFDF6` 15.5/500 labels); (b) **tinted header** under a coloured card title (TOK-02.tableHeadTint). Neutral `#F4F1EA` when no family applies. |
| Sort indicator | 12 pt chevron, stroke 1.6, label colour, trailing the title by 4; rotated for descending |
| Rows | 38 (lists) / 40 (data tables); dividers TOK-02.row; no zebra unless the host requests alternating rows (then `#F8F6F0`) |
| Selection | active `#C9E3DF`, inactive `#E1E3DD`, ink text; optional 4 pt leading edge in the card family when the table sits in a titled card |
| Keyboard cursor | when the table has keyboard focus, the cursor row has a 1.5 pt inset `#163E45` ring |
| Numbers | right-aligned by the host; tabular figures |
| Empty state | centred 40 pt outline glyph at ink 55% + one line of guidance + optional hint 15/400 (host text) |
| Acceptance | VER-67 (active/inactive selection), VER-68 (sort indicator), VER-40 |

### CMP-27 Outline view

As CMP-26 plus a disclosure chevron 10 pt (stroke 1.6, ink 60%) rotating 90° on expansion (instant; MOT optional), indentation 16 per level. Row selection identical to tables.

### CMP-28 Browser (column view)

Each column is a CMP-26 list without a header; column separator 1 pt rule; the selected row of a non-focused column uses the inactive selection colour. Resize handles inherited.

### CMP-29 Icon grid (collection view)

Host-owned layout (Files grid view). Theme supplies: tile selection = icon background `rgba(25,93,108,.12)` radius 4 + name pill in the petrol plane with `#FFFDF6` text (inactive: `#E1E3DD` with ink); keyboard cursor 1.5 pt `#163E45` ring around the icon area; tile 118 × auto, icon area 80 × 62, name 15/400 up to two lines with ellipsis.

### CMP-30 Status pill (badge, tag)

Flat family plane (SUR-02), H 24, min width 96, padding 0 12, radius `2 2 10 2 / 2 2 100% 2` (small corners except an elliptical bottom-right sweep), label 15/500 per family rule (white; saffron white with TOK-11). Inactive: muted family with ink. Meaning is fixed by status (TOK-04): In review saffron, Active olive, Draft aubergine, Blocked cinnabar, Complete petrol. Pills are not pressable and never get shadows.

### CMP-31 Kind and place tiles (small coloured glyph tiles)

22 × 20 (list rows) or 26 × 24 (sidebar), radius `2 2 7–9 2 / 2 2 100% 2`, family plane (SUR-02), white 13–15 pt stroke glyph. Kind families: images saffron, archives aubergine, code/data olive, text petrol, PDF cinnabar, folders: two-plane folder glyph (ART-03). Inactive: `#D9D5CB` with ink glyph. These are host/app-owned icons; the theme provides the tile style through the Trellis pack and the icon set (ART-02).

### CMP-32 Sidebar navigation item

| Item | Specification |
|---|---|
| Surface | sidebar TOK-02.sidebar; item H 40, padding 0 18, gap 12, label 17/400 |
| Leading mark | a place/kind tile (CMP-31) in the item's family; neutral items (Recent, Starred, network) use the ivory tile `#FCF8EF → #E8DFCB` with glyph `#6B5F48` |
| Hover | `rgba(255,255,255,.45)` fill |
| Selected | family plane (SUR-02) of the item's family, label `#FFFDF6` 500, the tile becomes a translucent white tile (`rgba(255,250,236,.22)`, ring `rgba(255,250,236,.30)`) with white glyph; shape: flush to the sidebar's leading edge, width = sidebar − 10, radius `0 3 30 0 / 0 3 100% 0` (small top-right, full-height elliptical bottom-right sweep) |
| Inactive window | selected plane becomes the muted family with ink label |
| Headings | 15/500 ink 62%, margins 18/6, sentence case |
| Keyboard | Up/Down move between items (host); Return activates |
| Acceptance | VER-69 (selection shape and family), VER-46 |

### CMP-33 Title plane and command plane (card header)

| Item | Specification |
|---|---|
| Purpose | the title of a card is its coloured top edge (INT-03j). Used for the Projects card, the detail card, any titled content card. |
| Height | 54 (list cards), 48 (detail cards) |
| Title plane | family plane (SUR-02) in the **content family** (LAY-03), padding 0 62 0 20, min width 330 for detail cards, radius `0 4 52 0 / 0 4 100% 0` (a full-height elliptical sweep at its trailing end), cast TOK-07f onto its neighbour; title 25/500 `#FFFDF6`; optional count 16/400 at 85% |
| Command plane | the neutral remainder: `#F3EEE3 → #E9E3D5`, starts 48 pt under the title plane (overlap), padding-left 66, holds card commands right-aligned with gap 12 (search, view switch, Export, primary action) |
| Info plane (variant) | instead of a command plane, a second family plane (e.g. saffron "Review progress" + bar + percentage) joined the same way; text `#FFFDF6` with TOK-07j |
| Inactive | both planes muted; title ink |
| Never | a free-standing title slab hanging from the header; a plain heading beside a decorative band; a title plane in the identity colour |
| Acceptance | VER-70 (content family differs from identity), VER-71 (overlap and cast render) |

### CMP-34 Card, box and group

Card: `#FFFEFB`, radius 5, ring 0 0 0 1 rgba(23,44,48,.14), shadow 0 2 6 rgba(40,30,20,.08). Box with title: 1 pt rule rgba(23,44,48,.14), title 15/500 ink 62% above. Group (unframed): spacing only. No nested cards with shadows inside cards.

### CMP-35 Split view divider

6 pt hit area, 1 pt centre rule rgba(23,44,48,.12); hover/drag rule becomes petrol face. Native resizing behaviour preserved.

### CMP-36 Toolbar (separate row)

Used only when the header cannot host tools (FB-02). H 46–58, TOK-02.toolbar2, bottom rule; items are CMP-04/06/09/15 with gap 12–14, padding 0 14. NSToolbar overflow and customisation inherited.

### CMP-37 Status bar

H 34–38, chrome `#E9E4D7`, top rule inset 0 1 0 rgba(23,44,48,.12), padding 0 14, text 15/400 ink 72% (single line, ellipsis). Right side may hold the storage bar (CMP-24) and a compact view switch (CMP-07 at H 26). Inline actions are links (TOK-03.link), e.g. "Undo" after Move to Trash.

### CMP-38 Tooltip

TOK-02.tooltip, radius 3, padding 6 8, 15/400, shadow 0 4 10 rgba(16,24,22,.18), delay and placement native.

### CMP-39 Banner and toast (Trellis feedback roles)

Banner: full-width strip in a tinted family (OKLab mix(face, #FFFFFF, .86)) with a 4 pt leading edge in the family face, 16/400 ink text, optional action button (CMP-02/03). Example: the Trash banner (cinnabar tint `#F7E7E0`, edge cinnabar) with "Empty Trash". Toast (if the host uses one): status-bar message with an inline link action; no floating toasts in v1.0.

### CMP-40 Location colour (application guidance)

Not a theme behaviour but a documented pattern the Files reference app follows and the pack supports: each place has a family (Home petrol, Documents olive, Downloads aubergine, Pictures saffron, Trash cinnabar; Recent/Starred/network neutral). The place family appears in: the sidebar selection (CMP-32), the place segment of the path bar (CMP-09), the list's family header (CMP-26a) or the grid's sort band, and folder-icon tabs. Place families are semantic and may equal the identity colour (LAY-03).

### CMP-41 Path collapse

Rule in CMP-09. Example: Home ╱ … ╱ references ╱ core.

### CMP-42 Other AppKit controls

| Control | v1.0 treatment |
|---|---|
| Colour well | inherited interior; 1 pt neutral edge; the user's colour is never altered |
| Date picker | field (CMP-13) + stepper (CMP-22); calendar cells rectangular, selected = petrol plane |
| Image well | inherited; recessed neutral edge |
| Matrix / form | inherited layout; cells use CMP-13/18/19 |
| Level indicator rating style | inherited |
| Rule editor, predicate editor | inherited |
| Any unknown class or style | superclass (stock GSTheme) |

---

## 11. Window (WIN)

### WIN-01 Anatomy

```
┌───────────────╮╱──────────────────────────────────────────────────────────┐
│ Title ˅        ╲  [tool] [tool] [path ╱ bar ╱ here]   [search…]  [–╱□╱×] │  header 60
│ subtitle        ╲                                                          │
├──────────────────────────────────────────────────────────────────────────┤
│ sidebar (224)  │ content                                                  │
│                │                                                          │
├──────────────────────────────────────────────────────────────────────────┤
│ status bar (34–38)                                                       │
└──────────────────────────────────────────────────────────────────────────┘
```

| ID | Part | Specification |
|---|---|---|
| WIN-01a | Frame | corner radius 6 (top; bottom when theme-owned), outline 0 0 0 1 rgba(23,44,48,.32) active / .24 inactive, shadow TOK-07g if theme-owned |
| WIN-01b | Header | H 60, TOK-02.header gradient, bottom rule inset 0 −1 0 rgba(23,44,48,.12); the whole header is a drag area except controls |
| WIN-01c | Identity plane | see WIN-02 |
| WIN-01d | Tool zone | from x = idW + 46 to W − 172 (WIN-03) |
| WIN-01e | Window controls | junction triad (WIN-04), right inset 14, top 15 |
| WIN-01f | Body | application content; sidebar/content/status per composition |

### WIN-02 Identity plane (application-menu button)

| Item | Specification |
|---|---|
| Shape | path in header coordinates: M 0 0 H (idW+34) C (idW+34) 22, (idW−34) 38, (idW−34) 60 H 0 Z — a full-height plane whose trailing edge is one S-curve leaning down-left |
| Width rule | idW = max(130, ceil(titleAdvance(26/500)) + 6 + 14 + 20 + 30); examples (v1.0 font, re-measure): Files 130, Observatory 210 |
| Fill | app family plane (APP-01) with diagonal gradient (x1 0 → x2 .35, y 0 → 1): lip → face (55%) → mix(face, shade, .35) |
| Edge light | the curve stroked 1.2 pt rgba(255,246,226,.35) |
| Content | title 26/500 + chevron 14 pt (stroke 2) 6 pt after the title, rotated 180° while the menu is open; subtitle 15/400 at 86% beneath; padding-left 20; vertically centred as a two-line block |
| States | hover: brightness ×1.10, saturation ×1.05; pressed/open: brightness ×0.86; focus: 4 pt `#FFFDF6` stroke of the plane path at 90% (visible half inside the clip) |
| Hit area | the plane path (clip-path); the transparent area right of the curve belongs to the header drag area |
| Activation | click, Return/Space when focused, Down when focused, **F10 anywhere in the window** → opens the app menu (MNU-01) |
| Inactive | flat muted family (`--app-muted`), no edge light, title and subtitle ink, chevron ink |
| Accessibility | button "‹App› menu", expanded state announced |
| Native | requires GNUstep-drawn decorations and a way to place a view or drawing in the title area (LM-12). Verify `-setMenu:forWindow:`/in-window menu policy and the window decoration view hooks. |
| Fallback | FB-02, FB-03 |

### WIN-03 Tool zone and overflow

Tools are application-supplied (NSToolbar items or Trellis header items) laid out left to right with gap 12, vertically centred, controls H 34 (30 if the window is narrower than 640). Search fields shrink first (min 130), then path bars collapse (CMP-41), then low-priority tools move into a trailing "More" pull-down (CMP-11, icon `more`) in reverse priority order. The identity plane, the primary action (if in the header) and the triad never move or shrink. The tool zone never overlaps the triad: its right edge is W − (148 + 24).

### WIN-04 Window controls — junction triad

| Item | Specification |
|---|---|
| Geometry | junction group H 30, region widths 42 │ 42 │ 50 (total 134), right inset 14, top 15; silhouette GEO-01 over 134 × 30; seams GEO-03 |
| Regions | minimise (glyph `wmin`: M4 10.5 h8), maximise (glyph `wmax`: the Cromatica silhouette in miniature: M3.5 7.8 C3.5 5.2 5.2 3.5 7.8 3.5 H12.5 V8.2 C12.5 10.8 10.8 12.5 8.2 12.5 H3.5 Z, stroke 1.5), close (glyph `wclose`: two strokes from (4.5,4.5) to (11.5,11.5), stroke 1.7) |
| Families | minimise, maximise: ivory. Close: **cinnabar on the active window; ivory on inactive windows** |
| Glyph colour | ink at 74% on ivory; `#FFFDF6` on cinnabar; disabled 36% |
| States | per region (hover, pressed); seam light on the cinnabar edge |
| Hit rects | curved per GEO-03; if the window manager handles these actions, hit testing must still follow the drawn regions or the seams must fall inside one region (HIT-01) |
| Keyboard | not in the Tab order (window-manager shortcuts apply); accessible as buttons |
| Maximised / full screen | maximise glyph unchanged (no "restore" glyph in v1.0; decision needed OPEN-05) |
| Fallback | stock window buttons when decorations are not theme-drawn (FB-02) |

### WIN-05 Active and inactive (INA)

**INA-01.** The active window shows full-strength families. Inactive windows keep their families muted (TOK-06f, `--app-muted`) and flat: identity plane, title planes, column headers, pills, tiles and selected sidebar items all switch to their muted tone with ink text; sculpted controls use the TOK-06f tones with ink labels; the inset top light, seam light and label shadows are removed; the close region turns ivory; selection colours switch to the inactive pair; the window outline and shadow lighten (WIN-01a). Hover is not shown. Layout never changes.

**INA-02.** A comparison mode with neutral grey inactive windows (the pre-v1.0 behaviour) is retained only as a developer flag, not a user setting.

### WIN-06 Window states

| State | Treatment |
|---|---|
| Document edited | subtitle prefixed with "Edited, " (host text) — no dot glyph in the close button |
| Maximised | header and triad unchanged; frame corners square |
| Full screen | header hidden until the pointer reaches the top edge (inherited behaviour if any); otherwise unchanged |
| Utility/panel windows | header 44, identity plane omitted, title 17/500 ink left-aligned at 16, triad close-only (single region, ivory/cinnabar), no app menu |
| Sheets | DLG-02 |
| Modal dialogs | as utility windows |
---

## 12. Menus (MNU)

### MNU-01 Application menu — two columns

| Item | Specification |
|---|---|
| Source | the application's main `NSMenu`. Top-level items with submenus become **menus**; top-level items without submenus (e.g. Hide, Quit, Services if flat) become **commands**. The theme never invents, renames or reorders items. |
| Placement | attached to the identity plane: top-left corner at the plane's bottom-left (x 0, y 60 in window coordinates); top-left corner square, others radius 3–4 |
| Surface | TOK-02.menu, 1 pt border rgba(23,44,48,.16) (no top border where attached), shadow TOK-07h, padding 6 0 |
| Left column (rail) | menus top to bottom, then a separator (9 pt with a 1 pt rule), then commands. Row H 30, padding 0 12 0 16, label 16/400, trailing 12 pt chevron at ink 50% on menus, shortcut 12.5 at 50% on commands; commands 500 weight. Min width 150; width = longest label + 56. Right border 1 pt rgba(23,44,48,.10). |
| Selected menu | app family plane (SUR-02) with `#FFFDF6` 500 label and chevron, shape `0 3 22 0 / 0 3 100% 0` (same sweep as the sidebar selection), flush to the column's leading edge |
| Right column (items) | the selected menu's items (MNU-03 row anatomy), min width 230 |
| Height | grows with content; each column scrolls independently beyond 372 pt (or the screen height minus 24, whichever is smaller) |
| Opening | menu opens with the last-used menu selected (first time: the first menu); focus goes to the item list with no item highlighted when opened by pointer, first enabled item highlighted when opened by keyboard |
| Pointer | hovering a menu in the rail selects it immediately (no delay; there is no diagonal-travel problem because items are in an adjacent column); hovering a command highlights it |
| Keyboard | in the rail: Up/Down select menus (the list follows), Right/Return/Space enter the list; on a command Return activates. In the list: Up/Down/Home/End move, Right opens a cascade, Return activates, Left returns to the rail, Escape/Tab close and return focus to the identity plane. F10 opens. |
| Activation | dispatch exactly as the native menu would: `[NSApp sendAction:item.action to:item.target from:item]` (verify the native path, including `NSMenuItem` validation before display: call the menu's update/validation so disabled items show disabled) |
| Key equivalents | unchanged — handled by the native main menu even though it is not shown as a bar |
| Services, Windows | rendered like any menu; dynamic contents refreshed each time the menu opens |
| Dismissal | click outside, Escape, activation, window deactivation |
| Accessibility | menu button → menu with menu items; rail items expose submenu relationship |
| Measurements (stress test, v1.0 with Source Sans 3 — re-measure with Cromatica Sans) | 5 menus: 402 × 232; 9 menus (classic GNUstep): 372 × 352; 14 menus: 372 × 385 with rail scrolling; 9 menus German: 396 × 352 |
| Acceptance | VER-80…86 |

### MNU-02 Pop-up lists, context menus and cascades

| Item | Specification |
|---|---|
| Surface | TOK-02.menu, border 1 pt rgba(23,44,48,.16), radius 3, padding 4 0, shadow TOK-07h |
| Attached lists | lists opened from a control (CMP-10/11) attach to its bottom edge with a square top-left corner; min width = control width |
| Context menus | open at the pointer; flip up/left to stay within the screen |
| Cascades | open to the right of the parent item, overlapping 3 pt, top aligned with the parent row (row top − 5); if they would leave the screen, flip to the left of the parent (shadow −8 12 26); clamp vertically and scroll if taller than the screen |
| Row | see MNU-03 |
| Selected item in lists | check column shows a check; the row is not filled |
| Hover / keyboard row | `#D3E7E3` full-width rectangle; disabled rows show a fainter highlight rgba(23,44,48,.05) and are not activatable |
| Timing | submenus open after 140 ms of hover or immediately on Right; close when another row is hovered for 140 ms |
| Acceptance | VER-87 (edge flipping), VER-88 (nested Escape), VER-89 (disabled not activatable) |

### MNU-03 Menu row anatomy

Row H 30; columns: check/icon 24 (glyph 13–14 pt, petrol for checks) │ label (16/400, ellipsis at 420 pt) │ trailing: key equivalent (14/400, ink 50%, right-aligned, padding-left 28) or submenu chevron (12 pt, stroke 1.8, ink 62%). Padding 0 14 0 6. Separator row 9 pt with a 1 pt rule rgba(23,44,48,.12); a heavier 2 pt rule (13 pt row) separates footer commands. Headers inside menus (rare) 13.5/500 ink 62%.

---

## 13. Dialogs (DLG)

### DLG-01 Alert

Modal alert window: utility header (WIN-06) or sheet (DLG-02) per host. Content padding 20 22 18; title 21.5/500; message 16/400 ink 82%, max 60 characters per line; optional suppression checkbox (CMP-18); action row: buttons H 34, gap 12, safe actions left-to-right in host order, destructive action separated by flexible space and placed last (trailing). The default (Return) button carries the ST-07 marker; Escape triggers Cancel (or the safe action) only. Never make the destructive action the default by styling.

### DLG-02 Sheet

Attached to the window: top edge at the header's bottom (y 60), horizontally centred, width 480 (min 360, max window − 48), radius `0 0 6 6`, no top border, TOK-02.sheet, shadow TOK-07i, padding 20 22 18. The window body below the header gets TOK-02.scrim; the header stays visible but inert. Focus moves into the sheet (to the default button) and is trapped; on dismissal focus returns to the previous responder. Completion exactly once (VER-90). Example: "Replace “index.html”?" — body explains where the conflict is and when the existing file was modified; actions Skip │ (space) │ Keep both (default) │ Replace (cinnabar); with multiple conflicts an "Apply this choice to all conflicts" checkbox appears above the actions.

### DLG-03 Open and Save panels

Host- or theme-provided panel classes (`-openPanelClass`, `-savePanelClass`; verify). v1.0 draws the stock panels with Cromatica controls (inherited layout). A custom Cromatica panel is **decision needed** (OPEN-06); if built, it follows REQUIREMENTS §8: three width ranges (≥ 836 sidebar + browser + preview; 584–835 browser + sidebar, preview behind Quick Look; 392–583 browser only with sidebar behind a button and collapsed path), path bar CMP-09 with place colours, filename field CMP-13 with the extension preselection rule (name selected, extension not), conflict handled by DLG-02 with Cancel │ Keep Both │ Replace.

### DLG-04 Inspector and preferences

Inspector panels: TOK-02.inspector, padding 20 16, field grid label column 62–72 pt (labels 16/400 ink 72%, right-aligned in LTR) with 10 pt gaps; section separation 20; footer actions right-aligned. Preferences windows use the same field grid inside cards (CMP-34) with title planes only when a section is a coherent object.

---

## 14. Application colours (APP)

### APP-01 Rule

Every application window's identity plane uses one family chosen by the application's **category**, overridable per category and per application by the user.

| Category | Default family |
|---|---|
| Files and system (file managers, settings, terminals, system tools) | petrol |
| Spreadsheets and data (spreadsheets, databases, registers, finance) | olive |
| Documents and writing (word processors, editors, notes, PDF) | aubergine |
| Web and communication (browsers, mail, chat, calendars) | saffron |
| Uncategorised | petrol |

### APP-02 Cinnabar

Cinnabar is excluded from category defaults because it marks close, primary and destructive actions; a cinnabar identity plane would repeat at both ends of the header and read as an alert. Users may still choose it (the theme then keeps the close region cinnabar; no automatic substitution).

### APP-03 Resolution order

1. User override for the application's bundle identifier.
2. User override for the application's category.
3. Category declared by the application (see APP-04) → category default.
4. Petrol.

### APP-04 Category source (verify on target)

In priority order: (a) an Info-gnustep.plist key `CromaticaAppCategory` with one of `files`, `data`, `documents`, `web` (new, optional, owned by app authors); (b) a mapping from freedesktop `.desktop` `Categories=` if the app is launched with one (System, FileManager → files; Office;Spreadsheet, Database, Finance → data; Office;WordProcessor, TextEditor → documents; Network, WebBrowser, Email, Chat → web); (c) a built-in table of known GNUstep bundle identifiers maintained in the theme's resources; (d) uncategorised. The theme reads the main bundle's identifier inside the application process; confirm that GSTheme has access to `[NSBundle mainBundle]` at activation time (APP-VER-01).

### APP-05 Settings storage and propagation

Store in the user's global defaults domain under `CromaticaAppColours` = `{ categories: { files: "petrol", … }, apps: { "<bundle id>": "<family>" } }` (string family names; unknown names ignored). Running applications observe a distributed notification `CromaticaAppColoursDidChange` posted by the settings UI and re-resolve their family, invalidating only identity-related caches (SUR-04). If distributed notifications are unavailable, the change applies at next launch. Provide the settings UI either as a Preferences module or a small `CromaticaSettings.app`; both write the same key. The settings UI shows: per category a swatch row of the five families; per running/known application a "Category" default plus five swatches; the inactive-treatment comparison is not a user setting.

### APP-06 Scope

The identity family affects: the identity plane (WIN-02), the app menu rail selection (MNU-01), and the inactive muted identity. It does **not** change the control accent (petrol), status colours, place colours, or the close region.

### LAY-03 Content colour rule

Structural title planes inside an application (card titles, section bands, detail-card titles) use the **content family**: the first family in the surface's preference list that differs from the identity family. Default preference list: olive, petrol, aubergine, saffron (cinnabar excluded). Examples: Observatory (olive identity) → Projects card petrol; Files (petrol) → a titled card would be olive. Semantic colours (status pills, place colours, kind tiles, destructive) are fixed and may coincide with the identity colour.

---

## 15. Fallbacks (FB)

| ID | Condition | Behaviour |
|---|---|---|
| FB-01 | Theme deactivated or failed to load | stock GSTheme everywhere; no partial state; caches and observers released (VER-95) |
| FB-02 | Window decorations not drawn by GNUstep (WM-decorated) or the header hook is unavailable | stock or WM title bar; Cromatica draws a **secondary toolbar row** (CMP-36) holding the identity plane at its leading edge (same shape, H 46) and the app's tools; window controls are the WM's |
| FB-03 | The two-column app menu cannot be shown (no popup window support, or `NSMenu` model unavailable) | stock NSMenu presentation (the platform's menu style) styled with MNU-02/03 rows |
| FB-04 | Hover unavailable | hover look never shown; everything else unchanged |
| FB-05 | Curved hit testing impossible for a junction group | straight joins between independently drawn cells, or curve kept inside one region; colours and silhouette unchanged |
| FB-06 | No native switch | checkbox (CMP-18) |
| FB-07 | Bundled Cromatica Sans cannot be registered or loaded | TYP-01 fallback chain (installed Alegreya Sans with the `lnum`/`tnum` features if the text system supports them → Source Sans 3 → DejaVu Sans); all metrics re-measured, nothing hard-coded |
| FB-08 | Distributed notifications unavailable | app colours apply at next launch |
| FB-09 | Compositor absent | no window shadows from the theme unless the theme owns decorations; nothing translucent is ever required |
| FB-10 | Trellis pack absent | native controls still themed by the GSTheme bundle; Trellis layouts fall back to built-in packs or tokens |
---

## 16. Window compositions (COMP)

All compositions use synthetic data. Measurements are at 100% scale with Cromatica Sans (TYP-01); widths that depend on text were measured with Source Sans 3 in v1.0 and must be re-measured, never copied. Width ranges refer to the window's content width.

### COMP-01 Files (file manager; category files → petrol)

| Region | Specification |
|---|---|
| Header | identity plane "Files" (idW 130), subtitle "‹current folder›, N items"; tools: history pair (CMP-06, icon-only Back │ Forward, H 34), path bar (CMP-09), flexible space, search (CMP-15, 130–230 flexible) |
| Sidebar (224) | Recent, Starred (neutral tiles) · gap 10 · Home (petrol), Documents (olive), Downloads (aubergine), Pictures (saffron), Trash (cinnabar) · heading "Bookmarks" · bookmarked folders in their place family · heading "Network" · servers, Other Locations (neutral) |
| List view | family header plane (place family) with columns Name (flex) │ Size (92, right) │ Modified (96) │ Kind (210; becomes Location in search and virtual views, prefixed by a place chip) │ star (34); rows 38; kind tiles (CMP-31) |
| Grid view | family sort band (36) "Sort by Name ˅ Size Modified Kind"; tiles CMP-29; image files show real thumbnails (70 × 50 max) with a 1 pt edge and soft shadow |
| Trash | cinnabar banner (CMP-39) "Items in Trash stay here until you empty it." with Empty Trash (CMP-03) |
| Status bar (38) | selection summary or message with inline Undo; storage bar (CMP-24) segmented Pictures saffron, Music and video aubergine, Apps and code olive, Documents petrol, System `#B9B4A8→#A29D90`, Trash cinnabar; "214 GB free of 1 TB"; view switch (CMP-07, H 26, icon-only grid │ list) |
| App menu | File, Edit, View, Go, Help + Hide, Quit |
| Behaviour (reference app, host-owned) | double-click/Enter opens; Backspace or Alt+Left back; Alt+Up enclosing folder; type-to-search; F2 rename inline; Delete → Trash with Undo; Ctrl+C/V with DLG-02 replace sheet when a different item with the same name exists (pasting into the same folder makes "name (copy)" silently, as Nautilus does); New Folder (Shift+Ctrl+N) enters rename |
| Width ranges | ≥ 900: as above. 700–899: search shrinks to 130; path collapses. 560–699: sidebar 180; Kind column hidden. < 560: sidebar behind a header button (CMP-04 `list` glyph); history pair icon-only (already). |
| Focus order | identity plane → history → path segments → search → sidebar → content → status actions → view switch |

### COMP-02 Observatory (data register; category data → olive)

| Region | Specification |
|---|---|
| Header | identity plane "Observatory" (idW 210), subtitle "Workspace, N records"; tools: search (300 flexible), flexible space, New project (CMP-02 cinnabar, H 34) |
| Sidebar (224) | heading "Workspace": All projects (selected, petrol plane — the sidebar selection uses the control accent here because these are not places), My projects, Recently edited, Archive; heading "Filters": Owner and Status dropdowns (CMP-10, W 184) |
| Main (canvas, padding 20 26 18, gap 14) | **Projects card** (CMP-33): title plane in the content family (petrol when identity is olive) "Projects 8 of 24" + command plane with Export (CMP-01) and Table │ List (CMP-07); tinted column header; rows 40 (Project │ Owner │ Status pill │ Updated); selected row `#C9E3DF` with 4 pt leading edge in the card family |
| Detail card | title plane aubergine "‹project name›" joined to an info plane saffron "Review progress ▬▬▬ 68%" (white text); tabs Overview │ Notes │ History (CMP-08); Overview: field grid Name (CMP-13), Owner/Status/Priority (CMP-10, W 200), Description (multiline), Notify project owner (CMP-18); footer "Changes are saved to the project register." + Cancel (ivory, W 120) and Save changes (petrol `CromaticaSuggested`, W 156), both disabled until edited |
| Status bar (34) | message; record count |
| Width ranges | ≥ 1000: as above. 760–999: sidebar collapses to icons (56) with tooltips. < 760: detail card moves below the table at full width; filters move into a Filters pull-down in the card's command plane. |

### COMP-03 Ledger (spreadsheet; data → olive)

Header tools: cell reference field (52 × 30, centred 500), formula field (`fx` prefix, flexible). Grid: column/row headers `#F2EFE7` 14/400 ink 60%, cells 30 high with 1 pt hairlines rgba(23,44,48,.08), active cell 2 pt `#163E45` inset ring (inactive window `#9AA19D`), numbers right-aligned tabular. Sheet tabs at the bottom (CMP-08 in `#F2EFE7` strip; selected tab uses the content family: petrol when identity is olive).

### COMP-04 Scribe (document editor; documents → aubergine)

Header tools: paragraph style dropdown (CMP-10, W 98–140), B │ I │ U junction group (labels 700/400/400 italic not required), optional Share. Body: `#E9E6DE` desk with a white page (shadow 0 1 3 rgba(40,30,20,.2)), document typography host-owned.

### COMP-05 Browser frame (web; web → saffron)

Header tools: history pair, address field (CMP-15 variant with a page glyph, flexible). The page content is never restyled (INT-04).

### COMP-06 Desktop with several windows

Cascade test: five windows (Browser, Ledger, Observatory, Scribe, Files) offset 160 × 105; each identity plane remains visible; only the front window is active (INA-01). Click any window to activate it. This board is the primary acceptance view for APP and INA (VER-91, VER-92).

---

## 17. Trellis pack contract (PACK)

**Status:** proposed mapping. Verify every role, kind, token name and style mechanism against the pinned Trellis loader (`Source/View/TRRoles.h/.m`, `TRLoader.m`, `docs/design-roles.md`) before writing `Resources/Trellis/roles.trellis`. Do not invent properties.

### PACK-01 Theme tokens

| Trellis token (verify) | Cromatica value |
|---|---|
| `--tr-accent` | app identity family face (resolved per app, APP-03) |
| `--tr-accent-text` | `#FFFDF6` |
| `--tr-highlight` | `#C9E3DF` |
| `--tr-highlight-text` | `#172C30` |
| `--tr-window` | `#E9E4D7` |
| `--tr-surface` | `#FFFEFB` |
| `--tr-sidebar` | `#DAE1D7` (flat equivalent of the sidebar gradient) |
| `--tr-border` | rgba(23,44,48,.14) → `#D2D3CC` if alpha is unsupported |
| `--tr-muted` | rgba(23,44,48,.66) → `#5E6C6E` |
| `--tr-hover-fill` | `#D3E7E3` |
| `--tr-pressed-fill` | `#BFD9D4` |
| `--tr-danger` / `--tr-error` | `#A42314` |
| `--tr-error-border` | `#A42314` |
| `--tr-success-text` | `#3E6528` |
| `--tr-radius-s` / `--tr-radius` / `--tr-radius-l` | 3 / 5 / 6 |
| `--tr-space-xs` … `--tr-space-xl` | 4 / 8 / 12 / 16 / 24 |
| `--tr-small-font-size` / `--tr-title-font-size` | 13 / 22 |

### PACK-02 Roles and kinds

| Role or element/kind | Required IDs | Provider | Token/style | Native view | Inheritance | Fixture |
|---|---|---|---|---|---|---|
| `window-header` | title, subtitle | Cromatica pack | identity plane + tool zone; `header-order`: identity, tools, controls | host header / native decoration | stock header if unsupported | Observatory header |
| `button` | — | native | ivory (CMP-01) | NSButton | native | gallery row |
| `button/primary` | — | Cromatica | style `CromaticaPrimary` | NSButton | — | New project |
| `button/destructive` (verify name) | — | Cromatica | `CromaticaDestructive` | NSButton | — | Replace |
| `field`, `field/title` | — | native | CMP-13; title kind 25/500 | NSTextField | native | Name field |
| `nav-sidebar`, `nav-item` | item ids | Cromatica | CMP-32 (family per item via a `family` attribute if supported, else control accent) | NSTableView/rows | stock selection | Files sidebar |
| `list-row`, `row-list` | row ids | native + tokens | CMP-26 rows, selection pair | NSTableView | native | Projects table |
| `card`, `group` | — | Cromatica | CMP-34; titled card → CMP-33 title plane in the content family | NSView/NSBox | plain box | Projects card |
| `badge`, `tag` | `tr-tag-text` | Cromatica | CMP-30 status pill; family from the host's semantic attribute (in-review, active, draft, blocked, complete) | label | neutral pill | status column |
| `banner` | `tr-banner-text` | Cromatica | CMP-39 | — | native | Trash banner |
| `toast` | — | Cromatica | status-bar message (no floating toast) | — | — | Undo |
| `empty-state` | `tr-empty-state-text` | Cromatica | CMP-26 empty state | — | native | empty folder |
| `dialog` | `tr-dialog-title`, `tr-dialog-text` | Cromatica | DLG-01/02; `dialog-order`: safe actions first, destructive last | NSAlert/NSPanel | stock | replace sheet |
| `switch-row`, `entry-row` | — | native | CMP-20/13 | native | native | preferences |
| `person`, `avatar`, `avatar-group`, `disclosure` | — | inherited | — | — | built-in pack | — |

### PACK-03 Identity tests

The pack must be provably the provider: inject an earlier provider with identical output and require VER-97 to fail; run with the pack disabled and with an application overlay present and absent (REQUIREMENTS §7, §10).

---

## 18. Artwork manifest (ART)

### ART-01 Procedural only

No bitmap assets are required. Every surface, silhouette, seam, tile and glyph is drawn from this specification. No third-party art. The only bundled third-party asset is the font (ART-05).

| Asset | Author/source | License | Logical size | Scale | Caps/tiling | Tint | RTL | Alternative |
|---|---|---|---|---|---|---|---|---|
| All control surfaces | procedural (this spec) | project | any | vector | none | family tokens | mirrored silhouette | — |
| Glyphs (ART-02) | this spec | project | 16 × 16 | vector | none | label colour | mirror directional glyphs (back/fwd, chevrons) | icon theme symbolic icons |
| Folder glyphs (ART-03) | this spec | project | 22 × 18 / 56 × 48 | vector | none | place family | not mirrored | icon theme |
| File-kind tiles | this spec | project | 22 × 20 | vector | none | kind family | not mirrored | icon theme |
| Cromatica Sans (ART-05) | Alegreya Sans, Huerta Tipográfica; derivative by this project | SIL OFL 1.1 | — | outline | — | — | — | TYP-01 fallback chain |
| Thumbnails | host | — | ≤ 70 × 50 | — | — | none | — | kind tile |

### ART-02 Glyph paths (16 × 16 viewBox, stroke-linecap/join round, stroke 1.5 unless the component says otherwise, no fill)

| Name | Path |
|---|---|
| back | `M10 3 5 8l5 5` |
| fwd | `M6 3l5 5-5 5` |
| up | `M3 10l5-5 5 5` |
| chevdown | `M4 6l4 4 4-4` |
| home | `M2.5 7.5 8 2.5l5.5 5M4 6.3v7.2h8V6.3` |
| folder | `M2 4h4.2l1.6 1.6H14V13H2z` |
| doc | `M4 1.8h5.4L12.5 5v9.2H4zM9.4 1.8V5h3.1` |
| image | `M2.5 3h11v10h-11zM2.5 11l3.5-3.5 3 3 2-2 2.5 2.5M10.5 5.2a1 1 0 1 0 .01 0` |
| download | `M8 2.5v8M4.5 7 8 10.5 11.5 7M3 13.5h10` |
| trash | `M3 4.5h10M6.5 4.5V3h3v1.5M4.5 4.5l.7 9h5.6l.7-9` |
| clock | `M8 2.5a5.5 5.5 0 1 0 .01 0M8 5v3.2l2.2 1.3` |
| star | `M8 2.2l1.75 3.6 3.95.55-2.85 2.8.7 3.9L8 11.2l-3.55 1.85.7-3.9L2.3 6.35l3.95-.55z` |
| network | `M2.5 3h11v4h-11zM2.5 9h11v4h-11zM5 5h.01M5 11h.01` |
| grid | `M3 3h4v4H3zM9 3h4v4H9zM3 9h4v4H3zM9 9h4v4H9z` |
| list | `M5.5 4h8M5.5 8h8M5.5 12h8M2.5 4h.01M2.5 8h.01M2.5 12h.01` |
| search | `M7 2.5a4.5 4.5 0 1 0 .01 0M10.3 10.3 13.5 13.5` |
| plus | `M8 3v10M3 8h10` |
| check | `M3.5 8.5l3 3 6-7` |
| wmin | `M4 10.5h8` |
| wmax | `M3.5 7.8C3.5 5.2 5.2 3.5 7.8 3.5H12.5V8.2C12.5 10.8 10.8 12.5 8.2 12.5H3.5Z` |
| wclose | `M4.5 4.5l7 7M11.5 4.5l-7 7` |
| bookmark | `M4.5 2.5h7v11L8 10.8l-3.5 2.7z` |
| disk | `M2.5 4.5h11v7h-11zM11 8h.01` |
| layers | `M8 2.5l6 3-6 3-6-3zM2 8.5l6 3 6-3M2 11.2l6 3 6-3` |
| archive | `M2.5 3h11v3h-11zM3.5 6v7.5h9V6M6.5 8.5h3` |
| share | `M5 8a2 2 0 1 0 .01 0M11 3.5a2 2 0 1 0 .01 0M11 12.5a2 2 0 1 0 .01 0M6.8 7l2.5-1.6M6.8 9l2.5 1.6` |
### ART-03 Folder glyph (two planes)

Small (22 × 18): back plane `M1 2h7l1.8 2H21v13H1z` filled with the place family face; front plane `M1 7.5C1 6 2 5.3 3.4 5.3H21V16a1 1 0 0 1-1 1H2a1 1 0 0 1-1-1z` filled `#EAD7AA`; a 0.8 pt `#FFF8E6` highlight along the front plane's top curve. Large (56 × 48): back `M5 8h15.5l4 4.5H51v28H5z` (face) with a tab strip `M5 8h15.5l4 4.5H51v3H5z` (lip); front `M5 19.5C5 16.5 7 15 10.5 15H51v26.5c0 1.4-1 2.5-2.5 2.5H7.5C6 44 5 43 5 41.5z` with a vertical gradient `#F6EAD0 → #E3CFA4` and the same highlight. The front plane's curved top-left echoes the Cromatica silhouette.

### ART-04 Large file glyph

Page `M15 3h19l9 9v33H15z` `#FFFDF8` with a 1 pt rgba(23,44,48,.28) outline, fold `M34 3v9h9` `#EFE8DA`, a kind band 28 × 11 at y 30 in the kind family with the lowercase extension 8.5/500 `#FFFDF6`, four text lines rgba(23,44,48,.22) 1.4 pt.

### ART-05 Bundled font

Install into `Cromatica.theme/Resources/Fonts/`: `CromaticaSans-Regular.ttf`, `-Italic.ttf`, `-Medium.ttf`, `-MediumItalic.ttf`, `-Bold.ttf`, `-BoldItalic.ttf`, plus `OFL.txt` and `FONTLOG.txt` (both required by the licence; FONTLOG records the origin and the changes). Do not subset, hint, rename further or merge the files. Rebuild only with `fonts/build-cromatica-sans.py` from the upstream Alegreya Sans release in `google/fonts` (`ofl/alegreyasans`). The licence allows bundling with the theme and redistribution; the font may not be sold by itself.

---

## 19. Verification (VER)

Every test records: application revision, theme source digest, built bundle path **and** principal class, backend, OS, libs-gui/libs-base versions, compiler/runtime, Trellis commit and pack order, fonts, locale, appearance, scale. Run in a private display and private defaults (REQUIREMENTS §10). Status for all rows: **not run** (no native build exists yet).

| ID | Setup | Steps | Expected result | Tolerance | Evidence |
|---|---|---|---|---|---|
| VER-01 | gallery app | launch with `-GSTheme /abs/path/Cromatica.theme` | loaded bundle path and principal class `CromaticaTheme` reported; a decoy bundle with the same name is rejected | exact | log + screenshot |
| VER-02 | gallery | deactivate theme | stock appearance; no leaked observers/timers | 0 leaks | instruments/log |
| VER-10 | gallery | render every family × state (TOK-05) as 120 × 34 buttons | sampled colours at y = 1.5, 0.55·H, H − 1.5 match the table | ΔE2000 ≤ 1.5 | image + numbers |
| VER-12 | renderer | compare backend gradient with exact OKLab ramp | — | ΔE2000 ≤ 1.0 | numbers |
| VER-13 | buttons at 1×/2× | scan rows through the silhouette interior | no interior edge: luminance is monotonic top→bottom except the 1 pt inset bands | no reversal > 1.5 L* | scan plot |
| VER-14 | buttons | press and release | label and frame bounding boxes identical in all states | 0 pt | geometry log |
| VER-20 | window with popups and a neighbour updating | idle 10 s after selecting an item | zero self-triggered repaints of settled controls | 0 | draw counters |
| VER-30 | dark proposal | measure all text/plane pairs | ≥ 4.5:1 body, ≥ 3:1 non-text | as stated | table |
| VER-31 | light | measure labels on TOK-05 stops | report CON-01 pairs; with TOK-11 on, all ≥ 4.5:1 | as stated | table |
| VER-40…46 | gallery atlas | each control in each state (shared state table) | appearance as specified; frames unchanged | 1 device px | paired captures |
| VER-47 | header tools | accessibility inspector | every icon-only control has a label | 0 missing | a11y dump |
| VER-50 | junction groups | sweep pointer horizontally across each seam at 5 heights | armed region switches exactly where the drawn seam is | ≤ 0.5 pt | trace |
| VER-51 | junction groups | inspect seams at 1×, 1.5×, 2× | single seam, no double line or gap | visual + scan | captures |
| VER-52 | junction groups | render at scales | seam position identical in points | ≤ 0.25 pt | geometry |
| VER-53 | segments/tabs | change selection, resize window ±1 pt repeatedly | selection kept; widths stable | exact | log |
| VER-54 | path bar | navigate 6 levels deep | collapse per CMP-41 | exact | capture |
| VER-55 | path bar | Home › Documents | petrol→olive seam rendered once | visual | capture |
| VER-56 | pop-up | open | list attached under control, left edges aligned | ≤ 1 pt | capture |
| VER-57 | pop-up | keyboard only | open, move, select, Escape returns focus | functional | script |
| VER-60 | field | focus an invalid field in an inactive window | border cinnabar + focus ring (active only) visible | visual | capture |
| VER-61 | field | Japanese IME composition | marked text style; candidates placed native | functional | capture |
| VER-62 | field | type, undo after theme change | undo intact | functional | script |
| VER-63 | checkbox | disabled + checked | check visible | visual | capture |
| VER-64 | checkbox/radio at 150% | centre scan line | crisp, symmetric | 1 device px | scan |
| VER-65 | slider | keyboard to min/max | endpoints reachable, thumb inside track | exact | log |
| VER-66 | scroller | compare layout width with painted width | equal | 0 pt | geometry |
| VER-67 | table | active vs inactive selection | colours per TOK-04 | ΔE ≤ 1.5 | captures |
| VER-68 | table | sort ascending/descending | indicator flips | visual | capture |
| VER-69 | sidebar | select each place | plane family and shape per CMP-32 | visual | capture |
| VER-70 | app colours | set identity olive on Observatory | Projects card title becomes petrol | exact family | capture |
| VER-71 | card header | render | title plane overlaps command plane by 48 with cast shadow | visual | capture |
| VER-80 | app menu | click identity plane | two-column menu attached at (0, 60) | ≤ 1 pt | capture |
| VER-81 | app menu | F10, arrows, Right, Return | activates the same action as the native menu item | functional | script + action log |
| VER-82 | app menu | open while an item is invalid | disabled per native validation | functional | log |
| VER-83 | app menu | 5, 9, 14 menus; German labels | width ≤ 420 (≤ 470 German); rail scrolls only beyond 372 | measured | captures |
| VER-84 | app menu | Escape, click outside, window deactivation | closes; focus returns to the identity plane (keyboard dismissal only) | functional | script |
| VER-85 | app menu | key equivalents with menu closed | still work | functional | script |
| VER-86 | app menu | Services/Windows menus | dynamic content current each open | functional | script |
| VER-87 | menus | open cascades near right and bottom screen edges | flip left / clamp and scroll | functional | captures |
| VER-88 | menus | nested Escape | closes one level per press | functional | script |
| VER-89 | menus | disabled item Return/click | no action | functional | log |
| VER-90 | sheets | Replace sheet: Return, Escape, buttons | completion exactly once; focus restored | functional | log |
| VER-91 | desktop (COMP-06) | activate each window in turn | only the active window has full colour and a cinnabar close; others muted | visual | captures |
| VER-92 | app colours | change a category and an app override while apps run | all matching windows update without relaunch (or at next launch under FB-08) | functional | captures |
| VER-93 | scales | 100/125/150/200% | silhouettes, seams, small controls crisp | 1 device px | captures |
| VER-94 | text scale 150% | gallery | nothing clipped; controls grow | 0 clipped labels | captures |
| VER-95 | lifecycle | activate/deactivate × 20 | memory stable; no stale observers | trend flat | log |
| VER-96 | RTL locale | gallery | silhouettes and seams mirrored; text not mirrored | visual | captures |
| VER-97 | Trellis | inject identical earlier provider | provider identity test fails as required | exact | trace |
| VER-98 | fallback board | WM-decorated windows, pack disabled, missing font, unsupported style | FB-01…FB-10 behaviours | functional | captures |
| TYP-VER-01 | fresh gallery app, font not installed system-wide | activate theme; request `CromaticaSans-Medium` 16 | font object returned; libs-gui menus and alerts render in it | exact | log + capture |
| TYP-VER-02 | table with sizes column | render 0–9 and "1,111" over "8,888" | equal digit advances; columns align | 0 pt | geometry |
| TYP-VER-03 | gallery | inspect window titles, menus, tooltips, alerts, buttons | Cromatica Sans at TYP-02 sizes; emphasis is Medium, never Bold | visual | captures |
| APP-VER-01 | gallery | log `[[NSBundle mainBundle] bundleIdentifier]` from the theme at activation | available and correct | exact | log |

---

## 20. Build sequence (MS)

| Milestone | Deliverable | Dependencies | Exit test | Open question |
|---|---|---|---|---|
| MS-1 Identity | `Cromatica.theme` bundle, principal class `CromaticaTheme`, version string, deactivation to stock, bundled Cromatica Sans registered and set as the theme fonts (TYP-04) | GNUstep Make, libs-gui headers | VER-01, VER-02, TYP-VER-01…03 | per-process font registration path |
| MS-2 Tokens and surfaces | colour list (TOK-02…04), the silhouette (GEO-01/02), the surface painter (SUR-01/02) with caching, OKLab helpers | MS-1 | VER-10, VER-12, VER-13 | — |
| MS-3 Button and field pair | CMP-01/02/03/13 complete with all states, focus, default marker | MS-2 | VER-14, VER-40…46, VER-60…62 | OPEN-04 marker |
| MS-4 Junctions | CMP-06/07/08/09/10 with curved hit testing or FB-05 | MS-3 | VER-50…57 | HIT-01 native feasibility |
| MS-5 Remaining controls | CMP-11…31, scroller, tables, sidebar, pills | MS-3 | VER-63…69 | — |
| MS-6 Window header | WIN-01…05, triad, identity plane, tool zone, FB-02 | MS-4, decoration hooks | VER-91 (single app), VER-98 | header hook availability |
| MS-7 App menu | MNU-01 two-column panel from `NSMenu`, MNU-02/03, FB-03 | MS-6 | VER-80…89 | native popup window API |
| MS-8 App colours | APP-01…06, settings UI, LAY-03 | MS-6 | VER-70, VER-91, VER-92, APP-VER-01 | category source APP-04 |
| MS-9 Trellis pack | PACK-01…03 | MS-5 | VER-97 | pinned Trellis revision |
| MS-10 Reference apps and boards | Files, Observatory, Ledger, Scribe compositions; REQUIREMENTS §9 boards B01–B07 as native captures | MS-5…9 | all COMP tests | OPEN-06 Open/Save |
| MS-11 Quality | scales, text scale, RTL, IME, idle, memory, accessibility (TOK-11), high contrast | all | VER-93…96, VER-30/31 | OPEN-01/02 |

---

## 21. Open decisions (OPEN)

| ID | Question | Proposed default | Needed by |
|---|---|---|---|
| OPEN-01 | Dark appearance values (TOK-12) | ship disabled; review the proposal | MS-11 |
| OPEN-02 | High-contrast details (TOK-13) | as specified; review with real users | MS-11 |
| OPEN-03 | Saffron white labels vs contrast (CON-01) | owner's choice by default + TOK-11 setting | MS-3 |
| OPEN-04 | Default (Return) button marker | 2 pt inset ring, control accent at 35% | MS-3 |
| OPEN-05 | Maximise vs restore glyph | single glyph | MS-6 |
| OPEN-06 | Custom Cromatica Open/Save panels | stock panels themed | MS-10 |
| OPEN-07 | Scroller, stepper, switch, slider, progress and token-field visuals were specified for consistency but not reviewed in a prototype | review in MS-5 gallery before freezing | MS-5 |
| OPEN-08 | Category source for app colours (APP-04) | plist key + desktop file + built-in table | MS-8 |
| OPEN-09 | Utility/panel window header (WIN-06) | reduced header 44 without identity plane | MS-6 |
| OPEN-11 | Per-process font registration on the target backend (TYP-04) | register at activation; else install with the theme | MS-1 |
| OPEN-10 | Observatory filter openers were saffron in the prototype; v1.0 normalises all dropdown openers to the control accent (petrol) because native popups cannot know their context | petrol | MS-4 |

---

## 22. Source landmarks to verify (from REQUIREMENTS.md)

- GNUstep libs-gui `Headers/Additions/GNUstepGUI/GSTheme.h` and the control, cell, menu, window-decoration and panel sources on the installed build; recheck every signature and its call sites.
- The window decoration path (GNUstep-drawn vs window-manager-drawn) and the in-window menu policy on the target backend.
- Trellis `Source/View/TRRoles.m`, `TRLoader.m`, `docs/design-roles.md`, `Tests/Packs/gallery` at the pinned revision.
- Adwaita, WinUITheme and Gumdrop themes as structural references only (rendering, settings, adapters split; idle redraw probe; scale probes; pack review docs).

**Final review question (REQUIREMENTS §12).** Given only this specification, a developer must be able to draw a focused, invalid text field in a narrow inactive Observatory window (CMP-13 + ST-02 + INA-01 + COMP-02), and a tester must be able to tell which layer caused any discrepancy (LM table + VER evidence). If either is uncertain for any component, revise its record before adding artwork.
