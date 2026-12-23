# Cromatica

Cromatica is an original, unabashedly 3D desktop theme for GNUstep: satin
controls in five colour families (petrol, olive, aubergine, saffron and
cinnabar), joined by curved seams, with a coloured identity plane in each
window's header.

- `theme/`: the GSTheme bundle (`Cromatica.theme`), including a Trellis
  roles-v1 pack.
- `design-kit/cromatica-design-kit/`: the specification, decisions,
  review checklist, fonts, reference pictures, prototypes and an HTML/CSS
  starter for mockups. Start with its `README.md`.

## Building

Cromatica builds against GNUstep (clang and libobjc2, gnustep-make,
gnustep-base 1.31, gnustep-gui and -back 0.32) on Linux with the X11
backend. It also needs pkg-config and the fontconfig and X11 development
headers.

```sh
. /path/to/GNUstep/System/Library/Makefiles/GNUstep.sh
cd theme && make
```

The result is `theme/Cromatica.theme`. To try it with one application
without changing your default theme:

```sh
MyApp.app/MyApp -GSTheme /path/to/theme/Cromatica.theme
```

If you edit `theme/Resources/Trellis/roles.trellis.in` or
`theme/tools/cromatica-tokens.json`, run `python3 tools/gen-tokens.py`
in `theme/` before `make`.

Cromatica runs on Linux/X11 only. It uses Xlib for the window
decorations and fontconfig to register its font, so it does not build
for the Windows backend.

## Licence

LGPL-2.1-or-later (see `COPYING`). The bundled Cromatica Sans font is
under the SIL Open Font License 1.1 instead; see `NOTICE`.
