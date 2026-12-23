# Review checklist for a Cromatica mockup

Go through every item before showing a mockup. Each line names the rule it comes from.

## Structure
- [ ] The **title bar is the toolbar** (60 pt). At its leading edge, the **identity plane** in the app's family, with title 26/500 and a subtitle 15/400 at 86%, ending in the WIN-02 S-curve. There is **no horizontal menubar** and **no centred title**. (INT-03e, WIN-02)
- [ ] The window controls are the **junction triad** at top right: one sculpted group with seams, and Close a cinnabar plane on the active window. No traffic lights. (WIN-04)
- [ ] Colour defines **regions**: identity, the selected place, card title edges, the list header, statuses. It isn't sprinkled on, and the window isn't neutral with one accent. (INT-02a)
- [ ] Each card or detail **title is the coloured top edge** of its surface (CMP-33), in the content family, **not the identity colour**. There is no band above a plain heading. (INT-03j, LAY-03)
- [ ] **Data is flat:** rows, cells and statuses are flat planes. No row looks like a button. (SUR-02, CMP-26, CMP-30)
- [ ] **One prominent chromatic action per region**, and it is not placed next to Close.

## Form
- [ ] Pressable controls use the **silhouette**: large elliptical corners at top-left and bottom-right, about 2 pt elsewhere. No pills, no uniform radius. (GEO-01)
- [ ] The S-seam appears **only where two functional planes truly meet**: dropdown opener, segments, triad, path bar, title plane to command plane. (GEO-03)
- [ ] The surfaces are **satin**: a 3-stop vertical gradient, a fine light top edge, a fine dark bottom edge and a soft shadow. No gloss, glow, outline, glass or texture. (INT-02c, SUR-01)
- [ ] Text fields are **rectangles**, radius 3, not the silhouette. (CMP-13)
- [ ] The sidebar selection is a family plane flush to the leading edge, `border-radius: 0 3px 30px 0 / 0 3px 100% 0`. (CMP-32)

## Type
- [ ] Cromatica Sans only, at **400 and 500**, never bold. Figures are lining and tabular. (TYP)
- [ ] Sizes: body and controls 16, sidebar items 17, card titles 25/500, headings 15/500 at ink .62, status bar 15 at ink .72. (TYP-02, CMP-32, CMP-37)
- [ ] Text shadows only on labels on coloured planes (TOK-07j), never on ink.

## Appearances and states
- [ ] **Dark** (if shown): graphite neutral buttons, never ivory; the TOK-12 neutrals; family planes lifted slightly.
- [ ] An **inactive window** (if shown) keeps its family, muted and flat: ink labels, ivory Close, selection #E1E3DD. Layout never changes. (INA-01)
- [ ] Focus is visible: a 2 pt #163E45 ring (#9ED3DA in dark). (ST-06)
- [ ] Disabled controls keep their value, at reduced strength.

## Taste
- [ ] It isn't a **web dashboard**: no big airy cards, no hero numbers, no 40 px pill rows. Cromatica is a dense, crafted desktop window.
- [ ] It isn't **macOS or GNOME** with new colours.
- [ ] It isn't **everything coloured**: the curved corner isn't used as an ornament, and not every control is at full relief.

## Phone apps only (see `mobile/README.md`)
- [ ] The top is **one junction** (identity plane | toolbar plane, one a = 18 seam left of the island). No separate status-bar strip, and no S scaled up into a swoosh.
- [ ] No caret on the title unless it switches something.
- [ ] Each kind's colour appears **once** in a row (the tile); section headings are quiet labels.
- [ ] Curves appear only at joints (header seam, tab bar, junction groups).
- [ ] Every pressable keeps the **full satin depth**. Nothing is flattened.
- [ ] Search is revealed by pulling down, and takes no permanent space.
- [ ] Light mode shows three distinct tones (canvas, white content, chrome band).
