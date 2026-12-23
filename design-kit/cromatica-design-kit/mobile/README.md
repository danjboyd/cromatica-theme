# Cromatica on a phone

Approved by Daniel on 2026-12-23 (#12847). Cromatica is a desktop language; this is how it carries over to a phone, shown on a password manager.

- `cromatica-on-a-phone.html`: the guideline page (open in Chrome). It has four phones (vault list, list pulled down to search, an entry, dark), a critique of an iOS-style first draft, and the ten rules below. Fonts are embedded.
- `phones-light-dark.png`: the four phones as a picture.
- `cromatica-on-a-phone.src.html`: the page's source, with placeholders for the embedded fonts and screenshot.

## The idea in one line

Use the same language as the desktop, but with **fewer coloured and curved things, each fully 3D**. On a phone, Cromatica's gestures are packed into a quarter of the area, so it shows restraint in *how many*, never in *how deep*.

## The ten rules

1. **The top of the screen is one junction.** The status bar and the header are one object, with no strip across the top.
   - On the leading side is the identity plane in the app's family (APP-01): the title at 26/500, a subtitle at 14 and 86%.
   - On the trailing side is the ivory toolbar plane (graphite in dark).
   - They meet at one GEO-03 seam (a = 18) just left of the Dynamic Island, so the island sits on the toolbar side.
   - The header is 104 pt: 44 for the status bar and 60 for the toolbar. The S is never scaled up into a swoosh.
   - On a sub-screen the identity plane becomes the way back ("‹ Vault").
2. **No caret unless the title does something.** A phone app has no app menu (its places are the tabs), so the title is a name. It gets a caret only if it switches something (a vault, an account), and then it opens a sheet.
   - Header actions sit on the toolbar plane. There is one cinnabar primary per screen, as a word ("New"), never an icon alone. Secondary actions ("Edit") are ivory.
3. **Colour once per kind, and always meaning something.** Kinds have fixed families (in the password manager: logins petrol, Wi-Fi olive, cards saffron, notes aubergine).
   - In a list, the kind's colour is on the row tile and nowhere else in the row. The section label carries only a small square of it.
   - On an entry, the kind's colour is the card's title plane.
   - Statuses (Reused, Weak) are the only other colour in a list.
4. **Data is flat; controls are unabashedly 3D.**
   - Rows are 58 pt, on white, divided by faint rules: a satin kind tile (30 pt, plain rounded corners, radius 7), the name at 17 and a detail line at 14. No chevrons and no row cards.
   - Every pressable keeps the full desktop satin: the gradient, the light top edge, the dark bottom edge and the drop shadow. **Never flatten Cromatica to make it look "current".**
5. **Section headings are quiet labels.** A label at 15/500 in the muted ink (.62), with an 8 pt square of the kind's colour and the count, on the canvas tone. A coloured plane per section *plus* coloured tiles turns a list into a rainbow.
6. **Curves only where two things meet; nothing floats.**
   - The S appears only at joints: the header seam, the tab bar and junction groups. Tiles, pills and labels have plain corners.
   - Search takes no permanent space. The list starts at the top; pulling down past the top reveals a 40 pt square-cornered field on the chrome band, and scrolling down tucks it away.
   - No frosted glass and no floating pills (INT-02c).
7. **Bottom navigation is a junction group.** One silhouette, 50 pt tall, cut into tabs by GEO-03 seams (a = min(0.4H, 18)) and docked on the chrome band.
   - The selected tab takes the app's **identity** family, so it never echoes a kind colour; the others are ivory (graphite in dark).
   - Each tab has a 16 pt stroked glyph and a 14/500 label.
8. **Actions join the thing they act on.** Copy, Show and Open form a junction group at the end of their field. The most-used action is petrol; the rest are ivory with a fine 0.5 pt outline, so they read against cream.
9. **Three tones in light mode, and touch sizes.**
   - Light needs clear steps: the canvas #F1EDE4, white content and fields, and the chrome band #E3DDCF. Never three creams.
   - Targets are at least 44 pt.
   - Silhouettes scale with height: top-left (0.62H, 0.56H), bottom-right (0.50H, 0.48H), the other corners 2.2.
   - There is no hover on touch, so pressed carries the feedback. The 2 pt focus ring is for keyboards only.
10. **Dark is the same idea at night.** Graphite replaces ivory, and ivory never appears on dark. The families lift slightly. Motion is the theme's: 200 ms with a 6 pt settle, and instant with reduced motion.

## What was tried and rejected (so you don't repeat it)

- **The desktop identity corner scaled up to the 104 pt phone header:** a stretched S over the full height, a steeper S, or an S in the toolbar row only. On a 340 pt screen the S becomes a logo swoosh.
- **A separate status-bar strip** above the app (in any colour). The island then sits in "a different movie" from the UI.
- **A search button that turns the toolbar into the field,** and a permanent search band. Daniel chose the iOS convention: pull down to reveal.
- **Flattening the satin.** Cromatica is unabashedly 3D (Daniel, #12845).
