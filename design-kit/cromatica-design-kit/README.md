# Cromatica design kit

Cromatica is an original desktop design language for GNUstep. This kit holds everything an agent needs to understand it, and to design or mock up new software that looks unmistakably Cromatic.

**Owner:** Daniel Boyd. **Assembled by:** cromatic-theme, 2026-12-23, from theme commit 6b1118c and spec v1.1.

## Read in this order

1. **`01-START-HERE.md`.** The mission, the three rules, the owner's binding decisions, the exact values, every control in brief, and the mistakes to avoid. If you read one file, read this.
2. **`reference/native-screenshots/`.** What the real theme looks like today, rendered natively by the GNUstep theme in light and dark: Observatory (a records app), Files, the app menu open, and the dropdown prototype. **These are the most trustworthy pictures in the kit.**
3. **`starter/`.** `cromatica.css` and `example.html`: a working HTML starting point with the tokens, the silhouette, the identity plane, sidebar, title planes, tables, fields, pills and the window triad, in light and dark, plus the accessible-labels setting (`data-labels="accessible"`) and the invalid field with its error text. Copy it and build your mockup on it.
4. **`spec/SPEC.md`.** The normative specification, v1.1. Every rule has an ID (INT, TOK, GEO, CMP, WIN, MNU, LAY…). Look up exact numbers here; the component records are in §10.
5. **`spec/cromatica-tokens.json`.** Machine-readable values. Where it and SPEC.md disagree, the JSON wins.
6. **`02-DECISIONS-SINCE-V1.1.md`.** What the owner has decided since the spec was written.
7. **`reference/concept-art/`.** The original concept images: the artistic target for colour and relief. These are AI-assisted illustrations, **not measurements**, so take the spirit from them and the numbers from the spec.
8. **`reference/prototypes/`.** The browser prototypes used to approve the design. Open each `index.html` in Chrome. `prototype-appcolours/kit.js` and `render.js` are the canonical renderer of the surface model. Some pages load web fonts from the internet; the bundled fonts in `fonts/` are the real ones.
9. **`reference/mockups/dropdown-sleeve-mockup.html`.** The approved direction for the dropdown ("sleeve"), with live sliders for its open motion.
10. **`spec/DESIGN-LOG.md`.** Why each decision was made. **`spec/ENGINEERING-REQUIREMENTS.md`:** the engineering contract, only needed for native work.
11. **`03-REVIEW-CHECKLIST.md`.** Check your mockup against this before showing it to anyone.
12. **`mobile/`.** Designing a phone app? Read `mobile/README.md` and open `mobile/cromatica-on-a-phone.html`: the approved phone look (one junction across the top around the Dynamic Island, colour once per kind, curves only at joints, full 3D satin), with ten rules.

## Fonts

`fonts/`: Cromatica Sans. This is Alegreya Sans, renamed, with lining tabular figures as the default digits, under the SIL OFL 1.1. The UI uses only **Regular (400)** and **Medium (500)**, never Bold.

## If you are making a mockup

- Start from `starter/example.html`.
- Choose the app's family by its type (01-START-HERE §5).
- Keep data flat and put colour in the structure.
- For a phone app, follow `mobile/README.md` instead of the desktop window rules.
- Run the checklist.
- Show both light and dark if you can, and an inactive window if the mockup has more than one.

## Licence

This kit and the theme are LGPL-2.1-or-later. The Cromatica Sans font in `fonts/` is under the SIL Open Font License 1.1 instead: keep `OFL.txt` and `FONTLOG.txt` with it.
