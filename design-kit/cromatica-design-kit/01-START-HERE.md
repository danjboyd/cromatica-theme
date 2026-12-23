# Cromatica: start here

Everything below is a digest of `spec/SPEC.md` (v1.1) and `spec/cromatica-tokens.json`, plus the owner's decisions since (`02-DECISIONS-SINCE-V1.1.md`). Look up exact numbers there; the JSON wins on conflict.

## 1. Mission, and what makes it Cromatic

An original GNUstep desktop language. The inspiration is the *philosophy* of Horacio Pagani (engineering and art reinforce each other; details are crafted; simple need not mean austere), not cars or luxury materials.

**Three rules that make it recognisable (SPEC INT-02):**

1. **Colour is architecture.** Saturated family planes define *regions*: the window's identity, a card's title edge, a selected place, a table header, a status. Restraint means few *kinds* of region, not few colours.
   - Broken by: a neutral window with one teal accent, or colour used as decoration with no region behind it.
2. **The silhouette and the junction.** Pressable things have opposing large elliptical corners, top-left and bottom-right, and small (~2 pt) corners elsewhere. Two adjacent planes meet at **one S-curved seam** that splits one silhouette exactly once.
   - Broken by: pills, leaf shapes, random corner cuts, or the seam pasted onto rows, titles or icons.
3. **One continuous satin surface.** Every coloured plane uses the same vertical gradient: light top, true colour through the middle, slightly deeper bottom. It has a fine light top edge, a fine dark bottom edge, and a soft shadow. Nothing else.
   - Broken by: bevels, gloss, glow, an outlined face on a plate, glass, noise, metal or leather.

**Binding owner decisions (INT-03), the ones a mockup trips over:**
- **Title bar:** the title bar *is* the toolbar (60 pt header). At its left, the app's **identity plane** (a family-coloured block carrying the app name and a subtitle) *is* the application-menu button. There is **no horizontal menubar**.
- **Window controls:** the **junction triad**, at top right: minimise, maximise and close as one sculpted group joined by seams. Close is a cinnabar plane on the active window. No traffic lights.
- **App colour:** windows are coloured by type of app (§5 below). The identity plane takes that family.
- **Card and page titles:** a title is the *coloured top edge of the surface it names*, and never repeats the identity colour. Never put a decorative band over a plain heading.
- **Inactive windows** keep their app colour, muted and flat.
- **Tasteful over loud:** no oversized slabs, no second big curved plane under the identity plane, no text shadows.
- **Data stays flat** (Level 0): rows, statuses and table cells are flat tinted planes with a coloured mark and text, never buttons.
- **Primary action is cinnabar** (decision #12925). Petrol is the control and selection colour. Use one prominent chromatic action per region.

**Surface levels:**

| Level | What | Treatment |
|---|---|---|
| 0 | content, rows, statuses | flat |
| 1 | architecture (header, sidebar, card heads) | shallow satin, no cast shadow |
| 2 | ordinary controls | restrained relief |
| 3 | primary or action | full chromatic relief |

## 2. Exact values (light; dark below)

### Families
Use these three stops, top / mid / bottom, as a vertical gradient:

| Family | top | mid | bottom | label |
|---|---|---|---|---|
| petrol | #1F7182 | #195D6C | #164E5B | #FFFDF6 |
| cinnabar | #C0301A | #A42314 | #901E11 | #FFFDF6 |
| saffron | #DD9904 | #CD8502 | #B57302 | #FFFDF6 (dark #172C30 on hover only) |
| olive | #4E7A36 | #3E6528 | #345522 | #FFFDF6 |
| aubergine | #6C4566 | #623E5B | #54354E | #FFFDF6 |
| ivory (neutral buttons) | #F9F1E5 | #F2E6D5 | #E6D9C5 | #172C30 |

- **Hover:** about +0.03 lighter, toward the family's hover hue.
- **Pressed:** darker, with the gradient *reversed* (dark top), plus an inner occlusion shadow.
- **States per family:** exact stops for normal, hover, pressed, selected, disabled and inactive are in SPEC TOK-05 and the JSON's `familyStates`.

### Neutrals (light)

| Neutral | Value |
|---|---|
| chrome (window) | #E9E4D7 |
| header | #EFEADF→#E6E0D2 |
| sidebar | #DDE4DB→#D6DED4 (mineral sage) |
| canvas | #F8F7F2 |
| content | #FFFEFB |
| editor / field | #FFFFFF |
| inspector | #F3F0E8 |
| card head | #F3EEE3→#E9E3D5 |
| table head | #F4F1EA |
| menu / sheet | #FBF8F1 |
| rule | rgba(23,44,48,.13) |
| row hover | rgba(23,44,48,.065) |

### Text and meaning

| Token | Value |
|---|---|
| ink | #172C30 |
| secondary | ink at .66 |
| tertiary | ink at .52 |
| disabled | ink at .40 |
| on-colour | #FFFDF6 |
| link | #195D6C |
| selection (active window) | #C9E3DF |
| selection (inactive window) | #E1E3DD |
| menu hover | #D3E7E3 |
| pressed fill | #BFD9D4 |
| focus ring | #163E45 (on colour: #FFFDF6) |
| error | #A42314 |
| warning | saffron |
| success | olive |

### Surface effects
- **Drop shadow on pressable controls:** rgba(59,48,36,.32), blur 2.8, dy 1.7.
- **Inset top light:** .26 on families, .70 on ivory.
- **Inset bottom shade:** .18 on families, .10 on ivory.
- **Menu shadow:** 0 12 26 rgba(16,24,22,.26).

### Type
- **Family:** **Cromatica Sans**, which is Alegreya Sans with tabular lining figures. The font files are in `fonts/`, under the SIL OFL. Weights are 400 and 500; **never bold** in the UI.

| Role | Size and weight |
|---|---|
| window title (in the identity plane) | 26 / 500 |
| subtitle | 15 / 400 |
| card and detail title | 25 / 500 |
| sheet title | 21 / 500 |
| body and controls | 16 / 400 |
| emphasis | 500 |
| small | 13 |

Other roles are in SPEC TYP-02.

### Geometry
**Silhouette** (H = height, W = width):
- top-left radius (rx, ry) = (min(.62H, .30W), min(.56H, .45W));
- bottom-right radius = (min(.50H, .30W), min(.48H, .45W));
- the other two corners = min(2.2, W/4, H/4).

In CSS, roughly: `border-radius: 21px 2px 17px 2px / 19px 2px 16px 2px` for a 34 pt button. Compute it per size; don't fix it.

**Seam** between two planes: a cubic through (m+a, 0), (m+a, .33H), (m−a, .67H), (m−a, H), with a = min(.4H, 18). Use an SVG clip-path; it cannot be done with border-radius.

### Sizes

| Item | Size |
|---|---|
| header | 60 |
| control | 34 |
| compact control | 26 |
| sidebar width | 224 |
| sidebar row | 40 |
| list row | 38 |
| table row | 40 |
| menu row | 30 |
| status bar | 38 |
| sheet width | 480 |

- **Button width:** max(2.4H, label + 2·max(16, .48H)).
- **Radii:** 3 / 5 / 6, for structural surfaces only.
- **Space:** 4 / 8 / 12 / 16 / 24.

### Dark
This is a proposal, but it is what the theme ships behind the setting.

| Token | Value |
|---|---|
| chrome | #22292A |
| header | #2A3233→#232A2B |
| canvas | #1B2122 |
| content | #161B1C |
| sidebar | #1F2826→#1C2423 |
| menu / sheet | #283031 |
| ink | #E9EEEA |
| selection (active / inactive) | #2D5257 / #30373A |
| menu hover | #33585D |
| focus | #9ED3DA |

- **Family planes:** the same hues, lifted by OKLab L +0.04.
- **Neutral buttons are graphite, never ivory:** face #3A4345, lip #4C5759, shade #232A2C, label #E9EEEA.

## 3. Controls, briefly (SPEC §10 has a record for each, CMP-xx)

- **Title bar:** a 60 pt header gradient. Identity plane at the left; window title and controls after it, flat on the header; the triad at the right (close 50 wide, min and max 42, height 30).
- **Sidebar:** sage gradient, 40 pt rows. The **selected item is a family plane** (the item's own family, else the app's) with a #FFFDF6 500 label. It is flush to the sidebar's leading edge, sidebar width − 10 wide, with CSS `border-radius: 0 3px 30px 0 / 0 3px 100% 0`: a small top-right corner and a full-height elliptical sweep at the bottom right (SPEC CMP-32). It isn't a floating pill. Section labels are 13, ink at .66.
- **Toolbar tools:** flat until hovered (a pale tint), with petrol for the checked state.
- **Search field:** CMP-13 plus a 14–16 pt search glyph 10 pt from the leading edge, with text from 34 pt. In headers it is 34 high and 130–300 wide.
- **List rows:** flat; hover is ink at .065; selection is #C9E3DF in an active window. No row is ever a raised button.
- **Buttons:**
  - ordinary: ivory with relief;
  - primary: cinnabar;
  - destructive: cinnabar, with explicit wording ("Replace password", not "OK");
  - suggested or toggles: petrol.

  All use the silhouette. A default button's Return key is independent of its colour.
- **Text and secure fields:** a rectangle, **not the silhouette**. Radius 3, H 32, text inset 10, #FFFFFF, a 1 pt border rgba(23,44,48,.24), inset shadow 0 1 2 rgba(23,44,48,.10). Focus: border #163E45 plus a 1 pt outer ring (2 pt in all). Invalid: a 1.5 pt cinnabar border.
- **Switch:** a 40 × 22 track; off is the recessed track #E4DDCD, on is the petrol plane. Its 18 × 18 ivory thumb uses the compact silhouette (GEO-02). **Checkbox and radio:** compact silhouette, petrol when on (CMP-18/19).
- **Badges and status:** flat tinted plane, plus a family-coloured edge or dot, plus text. Not a pill button.
- **Pop-up or dropdown:** a junction of an ivory value region and a **38 pt opener** in the control accent (petrol), joined by the seam. H 32 (34 in toolbars). The chevron is stroked 1.7 in #FFFDF6. The list attaches below, left edges aligned, with a square top-left corner and the current item checked.
- **Scrollbar:** 14 wide. The slot is flat rgba(23,44,48,.04), with a 1 pt leading rule. The knob is a compact silhouette, radius 3, inset 3, in an ivory-shade tone; it turns into a petrol plane on hover or drag.
- **Focus:** always visible, ring #163E45; never a glow.

## 4. Common mistakes in HTML imitations (all seen in our own drafts)

1. A **web dashboard**: big white cards, 40 px pill statuses, hero numbers, lots of air. Cromatica is a *desktop* window: dense, structured, with chrome.
2. **A neutral window with a teal accent:** colour rationed. Colour belongs in the *structure* (identity plane, selected place, card title edges, table header), not sprinkled on.
3. **The opposite:** every control coloured, full relief everywhere, the corner shape used as an ornament on cards and rows.
4. **Pills or uniform border-radius on buttons.** The asymmetric silhouette is the signature; get it right or don't fake it.
5. Gloss, glow, heavy bevels, or a 1 px dark outline around button faces. Depth comes only from the satin gradient, the fine top and bottom edges, and a soft shadow.
6. A macOS look: traffic lights, a centred title, a translucent sidebar, SF-like type, a horizontal menubar.
7. **Bold type.** The emphasis weight is 500.
8. The seam S-curve on everything. Use it only where two functional planes truly meet: a dropdown's opener, linked segments, the window triad, the identity-to-header junction.
9. A coloured band over a plain heading. The title *is* the coloured top edge of its surface, and not in the identity colour.
10. Ivory buttons in dark mode (use graphite), or muting the family colours to look "elegant".

## 5. Choosing colours for a new app

**The app's identity family** comes from its type (SPEC APP-01, `appColours` in the JSON). Users can override it.

| Type | Family | Examples |
|---|---|---|
| files, system | petrol | Files, settings, system tools (petrol is also the fallback) |
| data | olive | Observatory, spreadsheets, dashboards, registers |
| documents | aubergine | editors, mail, notes, records |
| web | saffron | browsers, feeds |

Cinnabar is never an identity: it is reserved for the primary or destructive action and for Close.

**Content title planes** (card titles, the detail card) use the **content family**: the first family in olive, petrol, aubergine, saffron that differs from the identity (LAY-03). So Observatory, which is olive, titles its cards in petrol.

**Semantic colours are fixed** and may equal the identity:
- status pills: In review saffron, Active olive, Draft aubergine, Blocked cinnabar, Complete petrol;
- kind tiles, place colours and destructive actions.

A list whose items have kinds or places may let the selected kind's family drive the sidebar selection, the list header and the detail title (DEC-13, as Files does with its places).

**One prominent chromatic action per region.** Everything else is ivory (graphite in dark) or a petrol toggle. Keep the cinnabar primary away from the window's cinnabar Close at top right.

## 6. Pictures in this kit

| File | What it shows | Trust |
|---|---|---|
| `reference/native-screenshots/Observatory-light.png`, `-dark.png` | The native theme today on a records app. Identity plane (olive), sidebar with its swept selection, the petrol card title plane joined to a command plane, flat table with status pills, a junction info plane (saffron progress), tabs, fields, dropdowns, ivory or graphite buttons, cinnabar primary, triad. | **Highest**: this is the theme itself. |
| `reference/native-screenshots/Files-light.png`, `-dark.png` | Files: path bar junction, place colours (DEC-13), kind tiles, storage bar, view switch. | Highest. |
| `reference/native-screenshots/Observatory-app-menu-open.png` | The two-column app menu opened from the identity plane (MNU-01). | Highest. |
| `reference/native-screenshots/dropdown-sleeve-prototype.png` | The dropdown "sleeve" direction (being built). | Prototype. |
| `mobile/phones-light-dark.png` | The approved phone look on a password manager: list, pull-down search, entry, dark. Rules in `mobile/README.md`. | Approved mockup (HTML), not the native theme. |
| `reference/concept-art/01-original.png` | The original concept: saturation, asymmetric silhouette, chromatic relief. The artistic target for controls. Don't copy its red-everywhere use. | Art, not measurements. |
| `reference/concept-art/03-junctions.png` | How two planes share one silhouette with one seam. | Art. |
| `reference/concept-art/files-and-observatory*.png` | Whole-window compositions from the approval round. | Prototype renders. |
| `reference/concept-art/app-colours-desktop.png` | Several apps coloured by type, active and inactive. | Prototype render. |
| `reference/concept-art/menu-stress-test.png`, `weight-and-numerals.png` | The menu and type studies. | Prototype renders. |

When pictures disagree, the native screenshots and SPEC win.
