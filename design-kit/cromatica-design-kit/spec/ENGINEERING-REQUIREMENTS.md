# Designing a GNUstep theme that can be built

**A self-contained working brief for ChatGPT, designers and implementers · 16 December 2026**

Give this file to the design session together with the new theme’s name, visual references and target applications. The session need not have access to our repositories. The examples describe specific versions of our stack. Treat design defaults as proposals, and verify implementation details against the version each application actually loads.

## 1. Paste this into the design conversation

> Act as a desktop interaction designer working with a GNUstep engineer. Produce a buildable specification for an original theme and, where appropriate, a matching Trellis role pack. Read this brief first. Start by asking for any missing decisions about platform, identity, density, existing screenshots or assets, and the first two workflows. Group the questions into one short round. State reasonable defaults for the rest. If I supplied these details, proceed.
>
> Give me two visually distinct directions for the same window using the same data. Explain which decisions each makes about hierarchy, focus, space and platform fit. Recommend one. After selection, develop that direction using sections 5–10 and deliver the artifacts in section 12. If I request a single pass, choose one direction, state the assumption and proceed.
>
> Make every pictured detail traceable to a named token, a component state and an owning layer. Show both standard AppKit controls and the Trellis equivalents. Mark anything requiring application, toolkit, backend or compositor support. Include a fallback that works without it. Separate measured facts, proposed values and open questions. For every missing asset, name the intended source and a usable substitute. Use synthetic names and documents. Never claim a render, API, platform feature or test result you have not verified.
>
> Start with one annotated, resizable window and a native control sheet. Avoid spending the whole design on a hero screen. The implementer needs the smallest sizes, error states, text editing, menus, keyboard navigation, dialogs and edge cases as much as the opening view.

**What success looks like.** An engineer can implement the default button, field, list selection and window header without sampling a screenshot or guessing dimensions. A second engineer can build the Trellis pack independently. A tester can tell a wrong bundle, a missing role and a wrong color apart even when the pictures look identical.

## 2. What runs where

Think of a message list. The app owns which message is selected and whether Delete is allowed. Trellis can lay out the row, choose its semantic role and retain a native editor. GNUstep GUI supplies the controls, cells and responder chain. A loaded theme draws their surfaces and supplies metrics. The backend delivers input and draws into a real window. The desktop may own the outside frame and shadow. A single screenshot includes all these decisions.

| Layer | What the specification can request | What the implementation must establish |
|---|---|---|
| Host app | Actions, command names, document state, selection, validation, model updates | Who handles Return, when to close, menu validation, persistence, accessibility names and stable identifiers |
| Trellis | Responsive box layout, semantic roles and kinds, component composition, application-specific content | Exact parser version, supported properties, pack registration, lookup order, native view factory and callbacks |
| GNUstep libs-base and Objective-C runtime | Strings, locale, defaults, resources, object lifetime | Installed headers and linked runtime, memory ownership, availability of APIs on supported releases |
| GNUstep libs-gui / AppKit | NSWindow, NSView, NSCell, NSButton, NSTextField, tables, menus, panels, focus and editing | Which class paints each surface, which measures it and which view receives input |
| GSTheme bundle | Native colors, drawing, tiles, margins, menu policy and supported factories | Principal class, resources, loading, overrides and superclass fallback |
| libs-back and OS | Window creation, rendering, events, input methods, native frames, display scale | Backend version and capabilities, window manager, compositor, OS settings and unavailable effects |
| Toolchain and distribution | GNUstep Make, Objective-C compiler, runtime, bundle layout, application packaging | Platform-specific binary compatibility, dependencies, package selection and the actual loaded path |

On **Linux**, our GNOME-facing work uses GNUstep with a compatible backend. GTK and libadwaita are comparison targets. A theme does not automatically turn an NSButton into a GTK widget. Test both ordinary window-manager decorations and supported client-side decorations (CSD, where the app draws the header). Test compositor effects on a real compositor separately.

On **Windows**, distinguish the GNUstep control from the Windows non-client frame, system menus, input method editor (IME) and DWM composition. A Windows-style theme does not confer WinUI behavior on a GNUstep application. Keep a solid-color alternative for translucent materials.

On **macOS**, a Trellis layout can use Apple AppKit. GNUstep’s GSTheme hooks do not thereby run inside Cocoa. State which pieces are shared markup, which need a Cocoa implementation and which should remain native. A Cocoa gallery proves only the cases it exercises.

**Choose the deliverable.** A native `.theme` can affect existing GNUstep applications. A Trellis pack affects participating layouts that load it. For a full design, produce both from one semantic vocabulary, allow each to work alone and specify the stock fallback. An application with custom-drawn widgets, an embedded browser or an OpenGL terminal may need its own adapter. Record that explicitly.

## 3. Lessons from three implementations

### Adwaita — desktop integration and predictable redraw

The reference is a modern GNOME application. Compare a document editor with toolbar and mode switcher, a utility with linked actions and an older fixed-frame app. The modern window combines a title, optional subtitle, toolbar actions, primary menu and window controls. The compact variant has to fit controls already positioned in an older interface file. Design how it degrades when a unified title bar is unavailable.

The inspected source separates `Source/GnomeTheme.m`, rendering, settings, adapters and window tabbing. The bundle is named Adwaita while the principal class is `GnomeTheme`. These names need not be identical. The alpha26 release includes header and subtitle work, fewer timer and X round trips, an idle pop-up fix and a roles-v1 pack. The older source snapshot used here describes the architecture, not every alpha26 default.

**Concrete lesson.** A pop-up cell drew the correct title and chevron but kept invalidating itself because drawing set and restored its font and image. Specify the resting state as zero continuing self-triggered repaints after settling. Draw from local attributes. Measure idle behavior with a neighboring view updating and verify that selecting a new item still repaints. Include a window with no pop-ups as a control.

### WinUITheme — platform fidelity needs measurements

Separate theme drawing from the frame, title-bar behavior and the backend. A recent main-branch change (PR 253, merge d5772082) gives Mine / Everyone a text-and-underline SelectorBar treatment and leaves Table / List segmented. The opt-in header title uses a 20 px reference size against a 22 px design. That work did not ship in alpha14. The screenshots used a test window, synthetic data and a solid backdrop. Hover/pressed text changes and the growing indicator were still gaps in that comparison.

**Concrete lessons.** A 13 pt radio dot landed at a fractional animation size at rest, making the ring too thin at 150%. Round the resting geometry according to the intended physical coverage and preserve fractional movement between endpoints. Inspect a center scan line. In an alert, OS focus and AppKit’s key window can disagree. Test Return and Escape before the first click. In cascading menus, a visible native window can reach the compositor later than expected. Record transitions frame by frame, with system animations both on and off. Verify native types at the Objective-C/Win32 boundary.

### Gumdrop — custom art and responsive panels

Gumdrop aims for an Aqua-era feel in GNUstep. Ask the designer to define the silhouette, highlight shape, reflective band, depth, color ramp, optical center and muted inactive appearance. Obtain original artwork and identify which details scale, repeat or remain fixed. Keep labels, symbols, keyboard focus and hit testing independent of decorative layers. Use a plain high-contrast variant when reflections obscure state.

The Mail work exposed a pack precedence problem. A subject field can have the expected pixels while an application overlay owns its title style. Test with that overlay both present and absent. A window that lacks a native header contract cannot acquire correct native title-bar behavior through palette changes alone.

The responsive Open and Save work is a **design and implementation project**, not a proven shipping feature. It combines a Trellis shell with a native browser view, editable paths, favorites, search, previews and safe naming. Section 8 gives a reusable design exercise. A polished mockup supplies design intent only.

## 4. Implementation map for the designer

A practical source tree might look like this. These are proposed boundaries, not required filenames.

```text
Harbor/
  GNUmakefile
  HarborInfo.plist
  Source/HarborTheme.h, HarborTheme.m
  Source/Rendering/       geometry, paths and drawing
  Source/Settings/        appearance, typography and accent resolution
  Source/Adapters/        narrowly scoped platform or app integrations
  Resources/              palettes, artwork, icons and licenses
  Resources/Trellis/roles.trellis
  Gallery/                synthetic native and Trellis examples
  Tests/                  unit, interaction, render and idle probes
  Design/                 token source, states, measurements and references
```

Use unique Objective-C names. Declare the subclass with the installed `<GNUstepGUI/GSTheme.h>` header. A minimal GNUstep Make bundle follows this pattern where the project uses GNUstep Make. Verify resource paths in the built output.

```makefile
include $(GNUSTEP_MAKEFILES)/common.make
BUNDLE_NAME = Harbor
BUNDLE_EXTENSION = .theme
Harbor_PRINCIPAL_CLASS = HarborTheme
Harbor_INSTALL_DIR = $(GNUSTEP_LIBRARY)/Themes
Harbor_OBJC_FILES = Source/HarborTheme.m
Harbor_RESOURCE_FILES = Resources/Trellis
include $(GNUSTEP_MAKEFILES)/bundle.make
```

Resolve the bundle metadata to `NSExecutable = Harbor` and `NSPrincipalClass = HarborTheme`. Include GSThemeVersion and the project’s authorship, licensing and details. Check the generated resource hierarchy rather than assuming a source directory was copied intact. Keep runtime lookup bundle-relative. Version the source palette separately from packaged assets. A designer’s JSON token file needs an explicit generator or mapping to code and resources.

| Decision | Where to look first | Paired requirement |
|---|---|---|
| Button background | `drawButton:in:view:style:state:` | `buttonMarginsForCell:style:state:`, `buttonPushInOffsetForCell:`, label and image layout |
| Semantic native colors and reusable tiles | `colors`, `colorNamed:state:`, `tilesNamed:state:` where available | Handle unknown names through the inherited lookup. Invalidate affected caches on appearance changes. |
| Scrollbar | `defaultScrollerWidth`, knob and slot cell factories, overlap policy | Reserve the same measured width used by layout. Preserve dragging, paging and content reachability. |
| Toolbar and menus | `toolbarBackgroundColor`, `toolbarBorderColor`, menu view and menu item drawing hooks | Measure checkmarks, icons, key equivalents and submenu arrows. Preserve tracking and dismissal. |
| Panels | `openPanelClass`, `savePanelClass` | Verify the app uses the corresponding panel factories. Support modal and sheet contracts. |
| Theme lifecycle | `activate`, `deactivate` | Pair observers, timers, caches and any temporary changes. Test repeated transitions. |

Verify exact declarations in the target headers. Inspect the call site as well as the header. A method can exist and never be used by a particular control style. Trace `NSButtonCell`, `NSPopUpButtonCell`, the field editor, the enclosing scroll view and the window independently. Keep rendering side-effect free. Use the superclass for unknown styles. Prefer a public override over replacing application methods. For a necessary workaround, record affected versions, a narrow guard, a regression test and a removal condition.

### Reference measurements and actual source boundaries

Use these as calibration examples. Do not average the three systems. Select the new theme’s own proportions. Unless explicitly labeled, numbers below are logical points at the reference settings. Measurements and implementation status come from the respective theme maintainers.

| Reference | Adwaita alpha26 | WinUITheme at standard text and scale | Gumdrop installed baseline |
|---|---|---|---|
| Chrome | 46 pt header, 1 pt border, minimum title width 100 pt. Subtitle one size smaller, regular, 55% opacity, centered and ellipsized | Full caption requires a compatible modified backend. Stock caption retains toolbar search. Opt-in in-content SelectorBar height 40, item width label + 24, indicator 16 × 3 | Title bar 40, compact 35. Window lights diameter 22 with 29 between centers. Right menu 51 × 24 |
| Controls | Icon button 34 × 34, switch 48 × 26. Entry focus outline 2 px inset 2 px | Buttons, fields and pop-ups measure 32 high. Published layout metric 34. Compact 24, menu row 32, table row 32 (floor 30), scroller 14, switch 40 × 20 | Scroller 19, compact 17. Preserve fixed bands under the thumb and the curved groove-to-arrow join |
| Surfaces | Selected row uses 25% accent over card. Dim behind sheets by 14% in light and 50% in dark. Sidebar 220, minimum 180. Page clamp 520 px | Radius 4 for controls, 8 for cards, dialogs and windows. Window #F3F3F3 / #202020, control #FFFFFF / #262626, text #161616 / #F5F5F5, secondary #545454 / #C6C6C6, separator #E2E2E2 / #424242 | Pinstripes on chrome. Plain white writing surface in the reference appearance. Render gel bezels separately from content |
| Type and feedback | GNOME fonts, text scaling, scheme, contrast and accent. Distinguish an inactive window from a disabled control | Segoe UI Variable, reference body 14 px, Trellis caption 12, subtitle 20, title 28. Keyboard double ring. State fade 83 ms, switch 367 ms, menus and dialogs 250 ms | Bundled DejaVu Sans and Mono. Give default, pressed, focused, disabled and inactive appearances their own artwork rules |

**Adwaita source map.** At e7c5134, start at GnomeTheme, then Settings’ GnomeThemeSettings, GnomeThemeMetrics and SystemFonts. Palette’s `+colorListForSettings:` resolves colors. Rendering splits controls, header bar, lists, menus, sheets, alerts, popovers, tabs, overlay scrollers, symbolic images and legacy nib metrics. Adapters handle GSettings through the GLib context, cached X11 properties, file chooser and print dialog. `Resources/ThemeSettings.plist` describes settings to external configurators. Symbolic artwork retains its own licenses. Treat `_override<Class>Method_` as an invasive project convention. An override can trigger early class initialization and freeze font selection. Check activation order.

**WinUITheme source map.** The principal class in WinUIThemeInfo.plist is WinUITheme. Start in `Source/WinUITheme.m`. Settings contains metrics and Windows preference resolution. Rendering contains palette, controls, menus/data, toolbar and motion. Native contains WinUIThemeCaption and WinUIThemeShellDialogs. `Resources/FluentIcons.plist` maps names to system Segoe glyphs. Provide fallbacks without redistributing system fonts. Released alpha13 includes native file dialogs and motion. The role pack belongs to the unreleased alpha14 work. The two newer header looks are on main. Contrast themes use Windows system colors, including the highlight pair.

**Gumdrop source map.** Under `Themes/Gumdrop`, GNUmakefile packages Gumdrop.theme with GumdropTheme as principal class. Inspect `Source/GumdropTheme.m`, GumdropWindow, GumdropControls, GumdropBezels and GumdropScrollers. `Tools/render_gumdrop_images.py` generates original assets for `Resources/ThemeImages`. Describe each asset’s regeneration inputs. Gumdrop’s v1 Trellis pack with native header items is a local candidate. Keep its status separate from the installed theme.

## 5. Define the visual system before drawing individual controls

**Identity.** Describe the intended desktop, era, audience and three recognizable rules. For each rule give a counterexample. For instance, a raised gel action may be appropriate for a default button, while applying the same gloss to the edit surface would obscure the caret. Choose where to follow platform convention and where to be distinctive. Include references at known dimensions, font configuration and scale.

**Token contract.** Specify primitive swatches, semantic roles, then component aliases. Ship a table per appearance. Rows must give a stable name, value, unit, source, fallback, scope, consumers and contrast partner. Define missing overrides and invalid values separately. State how app preferences, OS accent, contrast mode and the built-in palette interact. Use system highlight and text together in forced colors. State when a preference change takes effect and what gets invalidated.

| Family | Minimum entries in the design handoff |
|---|---|
| Surfaces | desktop-facing window, header, sidebar, canvas, card, editor, raised panel, menu, tooltip, modal scrim, backdrop |
| Content | primary, secondary, placeholder, disabled, link, selected text, accent foreground, icon, separator, caret, marked text |
| Meaning | accent, focus, selected active and inactive, destructive, error, warning, success, information, drop target and disabled equivalents |
| Type | UI, document, monospaced, caption, body, emphasized body, title, subtitle, badge, keyboard shortcut. Family order, size, weight, baseline, line height, wrap and truncation |
| Geometry | spacing scale, optical offsets, content insets, border, radius per corner, minimum hit area, visible frame, focus overflow, row height, divider and split handle |
| Effects | gradient stops and direction, opacity, materials, shadow offset/blur/spread, elevation, pressed displacement, inactive treatment, solid alternative |
| Motion | triggering event, property, start/end, duration in ms, easing, interruption, reversal, reduced-motion endpoint and final idle state |

### Worked example — proposed Harbor primary action

This is illustrative design data, independent of the parsing formats of GNUstep and Trellis. Use it to calibrate the level of detail. Complete all variants for the actual design.

```json
{
  "theme": "Harbor",
  "units": "logical points",
  "light": {"canvas":"#FFFFFF","text":"#192735","accent":"#145C92","onAccent":"#FFFFFF","pressed":"#104973","focus":"#145C92"},
  "dark": {"canvas":"#18232D","text":"#F3F7FA","accent":"#91CEFF","onAccent":"#102534","pressed":"#72B6EB","focus":"#91CEFF"},
  "action": {"minHeight":34,"minWidth":80,"paddingX":14,"paddingY":6,"radius":7,"focusWidth":2,"focusGap":2,"labelSize":14}
}
```

For the example, center a semibold label in a button whose width is the larger of 80 or measured label width + 28. Height is the larger of 34 or measured line height + 12. For an icon, add 16 and a 6 gap. Reserve a 4 pt outer halo in the parent, outside the hit rect. The outline remains visible when focused and pressed. Use the declared pressed fill with the same label color. Hover blends 8% of onAccent into accent. Disabled uses the canvas with a visible border and muted text and suppresses activation. Cancel is neutral. Destructive actions use a separate pair and explicit wording. The accent fill alone never assigns Return behavior. Supply values for disabled, hover and destructive roles before implementation.

Measure contrast after compositing over the real backing surface. Suggested review thresholds are 4.5:1 for regular text, 3:1 for large text and 3:1 for essential non-text boundaries and focus. Record the worst sample over textured fills. Provide a second cue for status. Remeasure after accent changes. For the example, reject a yellow accent with an unchanged white label if the pair fails. Choose an approved contrasting label or fall back to the whole known-good pair.

**Raster rules.** Define points, device pixels and text scaling separately. Lay out in points. Convert edges to backing coordinates once and snap shared edges together. For a one-device-pixel stroke center the path in its pixel. Specify whether corners stay circular and which edges are clipped. For stretchable art list cap insets, tile axis, center behavior, minimum size, alignment origin and variants at each pixel density. Keep the cap sum below the minimum target dimensions. Specify flipped drawing coordinates, asset orientation and mirroring of directional icons.

## 6. Specify controls as state machines

For every control write one **geometry record** and one **state table**. Geometry includes outer frame, actual hit rect, content rect, alignment rect, glyph baseline, text truncation, focus bounds, minimum/ideal/maximum dimensions, compression order and what remains invariant. State rows include event, previous and next state, appearance, emitted action, keyboard behavior, accessibility value and test. Measure title, indicator and editable bounds separately.

GNUstep’s GSThemeControlState includes normal, first responder, disabled, highlighted with and without first responder, and selected with and without first responder. Track hover, default action, key-window status, validation, mixed value, keyboard modality and pointer capture separately. Derive visuals from the combined state. A disabled checked box still communicates its value. A focused invalid field still shows both focus and error. Pressing a selected segment must leave the group’s frame fixed. Specify the precedence of overlapping states and the behavior on pointer exit, drag back in, release outside, focus loss and Escape.

| Component group | Required decisions and demonstrations |
|---|---|
| Window and header | Title, subtitle, dirty state, drag area, controls, system menu, tabs, search, overflow order, resize edges, active/inactive, maximized, full screen, stock frame |
| Buttons and toggles | Ordinary, primary, destructive, suggested, borderless, icon only, split, repeating, switch, radio and checkbox. Include mixed, default-plus-focus, icon fallback and small sizes |
| Segments and tabs | One/many/momentary selection, underline vs enclosed group, dividers, equal or measured widths, arrow navigation, selection after relayout |
| Text | Field, secure field, search, multiline editor, combo box, token and placeholder, caret and selection colors, IME composition, clear button, validation and read-only |
| Menus | Menu bar, pop-up, pull-down, context, shortcut column, submenus, separators, checked and disabled, long labels, edge flipping, nested dismissal |
| Data | Table, outline, browser, column header, sort order, row heights, alternating rows, active/inactive selection, disclosure, inline edit, drag insert, empty/loading/error |
| Movement and feedback | Scroller track, thumb, arrows, overlay interaction, slider ticks, stepper halves, determinate, indeterminate, paused and error progress, tooltip and toast |
| Containers | Box, card, split view, sidebar, toolbar, status bar, group, inspector, disclosure, popover, sheet, alert and file panels. Include overflow, minimum width and clipping |

For each row state **custom**, **inherited**, **host-owned** or **unsupported** for every target. Include a reference picture of inherited controls next to the new ones. Choose an explicit compatibility mode for fixed-size nib or Gorm interfaces. Use minimum sizes that grow for translated or large text. Give icon-only controls accessible labels. Test keyboard use without first clicking. Preserve OS-specific shortcuts and the field editor’s text and undo state.

## 7. Trellis design contract

Trellis describes native view layouts with XML-like markup and a CSS-inspired box model. Treat the parser and loader of the pinned revision as the vocabulary. Do not assume a browser DOM, JavaScript, arbitrary CSS selectors, CSS animations or support for every flex, grid or container property. Describe each layout in terms of main axis, cross axis, padding, gap, alignment, intrinsic size, growth, shrinkage, wrapping, overflow and constraints. Translate only supported properties. Put unsupported adaptation in a host controller with a stated breakpoint and continuity rules.

### Native cells and pack tokens

For the 0.13 family, look first for a registered application pack, then the theme bundle’s `Resources/Trellis/roles.trellis`, then a matching built-in pack (NeXT or macOS), then token-based fallback. Record the actual list on the tested revision. Read `Source/View/TRRoles.h`, its implementation and `docs/design-roles.md`. Packs implement existing role properties. They cannot rename the properties expected by applications.

| Design role | Trellis names to check in the pinned loader |
|---|---|
| Action and selection pairs | `--tr-accent`, `--tr-accent-text`, `--tr-highlight`, `--tr-highlight-text` |
| Layers and edges | `--tr-window`, `--tr-surface`, `--tr-sidebar`, `--tr-border`, `--tr-muted` |
| Interaction and status | `--tr-hover-fill`, `--tr-pressed-fill`, `--tr-danger`, `--tr-error`, `--tr-error-border`, `--tr-success-text` |
| Shape and density | `--tr-radius-s`, `--tr-radius`, `--tr-radius-l`, spacing from `--tr-space-xs` through `--tr-space-xl` |
| Type | `--tr-small-font-size`, `--tr-title-font-size` |

Map these in the pack’s `<theme-tokens>` section. For example, map Harbor accent and onAccent to the first pair. Resolve system names such as `AccentColor` through the theme’s System color list and verify the fallback from controlAccentColor to selectedControlColor. Check `header-order`, `dialog-order` and `toast-placement` at pack level. Code-built views may require `TRResolvedKindCSS` to resolve variables. Do not assume an inline style string expands `var()`. Run the target checkout’s `scripts/pack-check.sh` as documented in `docs/pack-testing.md` where available.

Specify which native cell supplies the intrinsic width of a segmented control. For transparent fields, inspect the editing state separately. A field editor can repaint the background with controlColor after focus. Confirm that the pinned Trellis cell path supports the requested transparency. When it does not, use an opaque editor token that matches the surrounding surface.

### From semantic intent to pixels

1. The host supplies model values, actions and a stable identity. Prefer “primary action”, “unread row” and “navigation” to hard-coding a color or drawing style.
2. A role describes structure and expected content. A kind specializes an element. A v1 pack can supply components, kinds and theme tokens. Native controls can receive a theme style where the pinned loader and control support it. The pack cannot create a missing Objective-C drawing hook.
3. Inspect the actual ordered provider list. In the reference implementation, the first non-nil declaration for the exact element and kind wins. A deliberately empty declaration wins too. An absent declaration allows fallback. Application overlays can precede the bundle. Trace component lookup separately. Do not model this as a browser specificity cascade.
4. Keep the IDs expected by the host. In the recorded role-text implementation, examples include `tr-tag-text`, `tr-banner-text`, `tr-empty-state-text`, `tr-dialog-title` and `tr-dialog-text`. Load the role and set its text through the application API. Confirm visible text, accessibility and sizing after the update.
5. On rebuild, keep the view that owns editing state where supported. Verify that a reused view retains its identifier, while current model values replace stale toggle state. Exercise switching projects twice, clearing a selected filter and resizing during editing.

**Minimal fixture.** This exact pair is from our Graphite starter targeting Trellis cb99b6a4. It is a source example. The file alone does not register a pack or prove a native render. Provide the `noop:` action and a More icon in a synthetic host.

```xml
<components roles-version="1">
  <kind element="field" name="title">font-weight: normal</kind>
  <kind element="button" name="primary"/>
</components>
```

```xml
<column no-outlet="yes">
  <window-header title="Graphite" subtitle="Sample projects">
    <button icon="more" a11y-label="More" action="noop:"/>
  </window-header>
  <field id="subject" kind="title" placeholder="Subject"/>
  <list-row title="Observatory" subtitle="Unread sample" unread="yes" action="noop:"/>
  <list-row title="Greenhouse" subtitle="Selected sample" selected="yes" action="noop:"/>
  <button kind="primary" action="noop:">Continue</button>
</column>
```

The title field explicitly requests regular weight. The empty primary declaration deliberately leaves the button native. In the design handoff, list **element + kind, expected provider, output style, required IDs, native class, fallback and proof** for each variant. Inject an earlier provider with identical output and require the identity test to fail.

### Role pack coverage to specify

| Family | Examples | Decisions |
|---|---|---|
| Structure | page, card, group, row-list, nav-sidebar, nav-item | Width clamps, gutters, separators, corner grouping, collapsed navigation, active and inactive selection |
| Content | list-row, entry-row, switch-row, badge, tag, kbd | Baselines, icons, detail text, unread and selected combinations, edit behavior and focus |
| Feedback | banner, toast, empty-state, dialog | Text slots, ordering, dismiss action, destructive confirmation, timeout, placement and accessibility announcement |
| Optional inherited roles | person, avatar, avatar-group, disclosure | Demonstrate fallback and identify exactly which visual elements remain stock |

Adwaita alpha26 uses header-oriented form actions and a search button. Its pack loads on Trellis 0.13.0 with full functionality reported at 0.13.1. It intentionally inherits the four optional examples above. WinUITheme’s pack puts the primary command first in command bars and dialogs, last in form actions, and toasts at bottom-end. Its `--tr-*` tokens draw on system colors. Its `-tr-theme-style` declarations can select styles such as accent, invalid and selector-bar through `-setGSThemeStyle:`. Confirm every style name with the chosen theme. Gumdrop can preserve native gel by stopping a kind lookup explicitly. These are different design decisions on the same semantic controls.

Keep grammar, lint and role semantics with Trellis. Keep the theme’s style mapping, palette, assets and fallback examples with the theme. A standalone pack should include roles.trellis, a gallery, a compatibility note, required host symbols and actions, license inventory and expected provider traces. Reuse the same sample in the host, native gallery and design spec.

## 8. Worked responsive exercise — Open and Save

Provide a wide, intermediate and narrow rendering of one file selection. For a Trellis-enabled host, an illustrative native insertion point is `<view type="HarborFileBrowser" id="browser" keep="yes"/>`. Confirm type registration and reuse semantics on the target revision. The host provides the NSView subclass containing the native table, scroll view and delegate. Let Trellis size its frame. Keep cell reuse, focus, type selection, drag, accessibility and file operations in native code. Prototype the panel class selection before the first factory call because a cached shared instance can defeat a later change.

**Example width budget in points.** Use the usable content width, excluding frame and shadow. With 16 margins, 12 gaps and minima of 180 sidebar, 360 browser and 240 preview, all three fit at 836. Sidebar plus browser need 584. At 392 only browser and margins fit. Below 392 either enforce a minimum or define a narrower browser with lower-priority columns hidden. Recompute from measured translated labels and scaled fonts. These thresholds are proposed design inputs.

| Width | Arrangement | What must survive |
|---|---|---|
| 836 and above | Favorites, file browser, preview. Path and search above. Filename and actions below | Same item, sort, column widths and active editor |
| 584–835 | Preview moves behind Quick Look. Browser gets the spare width | Selection and keyboard access to preview |
| 392–583 | Sidebar moves behind a button. Breadcrumbs elide ancestors. Current folder remains legible | Focus, scroll anchor, filename, format, primary and cancel actions |

At each boundary resize one point either way repeatedly. Ensure layout converges, the outer window does not fight the window manager and focus does not jump. Cap any resize retries. Give long lists a bounded scroll region. Let the dialog grow once as content arrives. Keep Done reachable when new rows appear. Check that Return in a field with a specific action invokes that action before a dialog default.

**Open** must cover allowed types, selecting files vs directories, multiple selection, hidden files, packages, aliases, inaccessible locations, empty results, loading, cancellation and navigation history. Preserve selection by stable identity through sorting. A failed preview should leave the file usable. Search results arriving after navigation must be ignored.

**Save** must cover editable filename, format, extension policy, directory creation, existing file, write errors and changed destination. Specify Cancel, Keep Both and explicit Replace in an accessible confirmation. Recheck conflicts at write time in the host. Never overwrite a real file in a gallery test. Verify delegate calls, result URLs, modal return codes, completion exactly once, sheet dismissal and restoration of the previous responder. Unsupported accessory views or options should fall back to the stock panel before presenting a broken custom one.

## 9. Required design boards

Use one synthetic project called Observatory. Include a long multilingual project name, several digits, one missing image, an empty collection and an error. Give each board its viewport, logical size, capture scale, text size, palette, interaction state, data fixture and expected owner.

1. **Native control atlas.** Regular and compact at rest, with a second strip of focused, selected, pressed, disabled and invalid combinations.
2. **Work window.** Title, subtitle, Mine / Everyone, Table / List, search, two actions and overflow. Show exactly what moves into overflow first. Keep the main action and title accessible.
3. **Dense mail or project list.** Selected and unread rows, avatar fallback, badges, keyboard navigation, edit-in-place, sortable columns and long subject.
4. **Text and editor.** Selection, caret, Japanese composition and candidate placement, mixed-direction text, secure field, validation and disabled controls.
5. **Menus and transient windows.** Nested menus, tooltip, sheet, alert, dialog with dynamic children and permission error. Include the first visible frame and keyboard focus.
6. **Open and Save.** Three widths, conflict confirmation and loading failure. Show how the browser remains native.
7. **Fallback board.** Same app with stock decoration, no compositor, missing optional icon, inherited pack role, no pack and an unsupported custom style.

For each board supply labeled dimensions and state deltas. If images are unavailable, give coordinates, row and column budgets and a textual walkthrough. Clearly distinguish a design illustration, a simulated layout, a native screenshot and a desktop capture. A bitmap cannot certify window-manager shadows, Mica, input event routing or animation timing.

## 10. Verification plan the specification should generate

### Baselines and negative controls

- Record application revision, theme source and built digest, principal class, actual loaded bundle path, backend, operating system, toolkit versions, compiler/runtime, Trellis commit, registered pack order, selected provider, fonts, locale and appearance. User-library copies can shadow packaged versions. Verify class **and** path. GNUstep can report the right path and draw through plain GSTheme.
- Use the same data for stock, candidate and reference. Include the candidate with its pack disabled and a fixture with an app overlay. Prove both selected provider and expected effective value. Require the tests to reject a wrong bundle with the same filename and a visually identical override from the wrong provider.
- Place an accent-bearing selected control in the gallery. Demonstrate that valid override and palette captures differ, an invalid override uses the expected fallback and an intentionally wrong expectation fails.
- Compare whole controls and critical regions. Give each metric a unit, tolerance and reason. Example targets for a controlled build are zero logical frame displacement on selection, one physical pixel allowance for reference-edge rounding and zero missing labels. Use geometry and contrast checks alongside image differences. Do not mask a focus ring as antialiasing noise.

### Matrix and interaction scripts

| Test | Minimum evidence |
|---|---|
| Light, dark, high contrast, inactive, reduced motion, alternate accent | Paired screenshots, token values and computed contrast, including selected rows and disabled text |
| 100%, 125%, 150%, 200% display scales where supported | Edges, small radios, indicators and glyph alignment. Run text enlargement separately. Record actual device scale and font size |
| Keyboard and mouse | Tab and reverse Tab, arrows, Home/End, Shift selection, word movement/selection/deletion, select all, undo/redo, double/triple click, Linux primary selection and middle paste. Compare with the target platform |
| Input and focus | Dead keys, AltGr, CJK composition, first responder and key window, Return and Escape before clicking, Alt+F4 with menu and submenu, cancel with edits |
| Resize and refresh | Long translations, RTL, narrow/wide cycles, project switching, dynamic rows, dirty state, retained focus, stable frames, no clipped commands or lost IDs |
| Performance and lifetime | Idle draw counts, cold load, repeated open/close cycles, large-list scrolling, memory trend, observers and timers after deactivation, crash or stale-object logs |
| Backend differences | Measure scroll movement by view. Check alternate renderers and composition. Separate toolkit defects from a theme regression with the same stock control |

Check real headers and runtime behavior. One Trellis table compiled on a newer system but failed against GNUstep Base 1.31.1 because NSString lacked `localizedStandardCompare:`. A replacement compiled yet still needed runtime testing for case-insensitive numeric sorting. Use “Run 2”, “run 9”, “Run 10”. A compile check cannot certify this order. A selector guard alone cannot fix a compiler error about an undeclared method.

### Safe execution and evidence

Use disposable data and a private display. On Linux isolate the desktop bus, clipboard and input as well as Xvfb. Use a private owner-only GNUstep.conf (0600) via GNUSTEP_CONFIG_FILE with absolute user paths. Verify `GSDefaultsRootForUser(NSUserName())`, user Library and Applications resolve within scratch before launching the gallery. HOME and GNUSTEP_HOME alone failed on one Debian Base 1.31 host. Stop on a mismatch. Compare read-only defaults fingerprints before and after. Never rely on an idle user desktop for automation.

Build against pinned headers, then confirm the runtime actually loaded. In a qualified private session a gallery can request an absolute bundle using the `-GSTheme` argument. Do not change persistent preferences to conduct a test. Keep screenshots synthetic. Record skips as gaps. Separate live, imported and simulated results. File and settings operations, application adoption, public releases and upstream changes each have their own review boundary.

## 11. Optional local Theme Lab workflow

The design can be consumed without this tool. Our private prototype includes a minimal Graphite GSTheme subclass, a gallery and an independent pack starter. Its example override fills the enabled Return-key button and delegates other buttons to the superclass. That proves one drawing path. It is incomplete as a production theme.

From the prototype’s gnustep-theme directory, using a fresh output path, an implementer can run the following offline examples.

```sh
python3 scripts/theme-lab new Harbor --kind both --out ./HarborDraft
python3 scripts/theme-lab inspect ./HarborDraft
python3 scripts/theme-lab trace --pack Graphite=assets/pack/roles.trellis --element field --kind title --expect Graphite
python3 scripts/theme-lab explain "radio ring at 150%"
```

The trace models the supplied order. Validate registration again in the native host. The prototype’s top-level build and check commands report blocked. Use the project’s reviewed native commands for actual runs. Linux comparisons need independently trusted identities and can remain incomplete even with matching captures. The Windows adapter imports evidence. A successful import does not demonstrate a new run. Do not describe prototype packaging as a publicly available plugin.

## 12. Return this design package

Copy this outline into the new specification and fill every row. Give each item a stable ID so reviews can refer to it. Write “inherited”, “unsupported” or “decision needed” with the reason when appropriate.

```markdown
# [Name] design specification — [revision]
## Intent and boundaries
Primary platform and supported versions, users, workflows, visual rules,
non-goals, references and rights, target apps, assumptions, open decisions.

## Layer map
Feature | Native class or hook | Trellis role or kind | Host duty | Backend need | Fallback

## Semantic tokens
Name | Purpose | Light | Dark | Contrast | Unit | Source | Fallback | Contrast partner
Include machine-readable values and the mapping to code, palette, assets and pack.

## Component record [ID]
Anatomy, measured dimensions, drawing order, content and hit rectangles,
text metrics, state precedence, keyboard actions, accessibility, RTL,
animation endpoints, fallback, failure example and acceptance checks.
State | Trigger | Visual delta | Geometry delta | Action | Expected focus | Test ID

## Pack contract
Role or element/kind | Required IDs | Provider | Token/style | Native view | Inheritance | Fixture

## Window compositions
Width range | Visible regions | Overflow sequence | Preserved state | Focus order
Include annotated boards, long text and failure states.

## Artwork manifest
Asset | Author/source | License | Logical size | Scale | Caps/tiling | Tint | RTL | Alternative

## Verification
ID | Setup | Steps | Expected result | Tolerance | Evidence | Owner | Status
List every platform gap, how to prove the correct bundle and pack, and rollback.

## Build sequence and decisions
Milestone | Deliverable | Dependencies | Exit test | Open question
```

**Suggested implementation order.** First demonstrate a uniquely identifiable bundle and a stock fallback. Then deliver semantic colors, metrics, typography and one complete button/field pair. Add the pack and prove provider identity on one row and header. Expand to the remaining controls and responsive boards. Integrate optional platform adapters one at a time. Finish with accessibility, performance, compatibility, packaging and rollback. Keep application upgrades independent from publishing a theme.

**Final review question.** Given only the specification, can a developer draw the same focused, invalid text field in a narrow inactive window, and can a tester tell which layer caused a discrepancy? If either answer is uncertain, revise the affected component record before adding more artwork.

### Source landmarks for future verification

- GNUstep libs-gui at 66982c99b, `Headers/Additions/GNUstepGUI/GSTheme.h`, and the matching control, cell and panel sources. Recheck signatures on the installed build.
- Adwaita alpha26 e7c5134, `Source/GnomeTheme.m`, `Docs/TRELLIS_PACK_REVIEW.md`, `Resources/Trellis/roles.trellis` and the pop-up redraw probe.
- WinUITheme PRs 227, 242 and 253, the controls, caption and motion source files, and the scale and modal-alert probes. Check branch vs release status.
- Gumdrop source under `Themes/Gumdrop`, its generated ThemeImages and the Open/Save walkthrough. Distinguish installed art from local role-pack work.
- Trellis `Source/View/TRRoles.m` and `TRLoader.m`, `Tests/Packs/gallery` and the application’s exact pinned checkout. The Graphite example is pinned separately from current application branches.
- Theme Lab local prototype v3, `assets/theme/Graphite`, `assets/pack`, `references/cases` and adapter notes. These are provenance pointers. The design session can use this brief without opening them.
