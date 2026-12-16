# DESIGN.md: "The Inspector"

This file is the source of truth for every UI change. If code and this file disagree, this file wins; change it first and then change the code.

Status: **chosen: signal orange and the drafting set.** Tokens are in `lib/core/theme/`. Inspector mode is `shared/layout/inspectable.dart`.

---

## 0. Product context

- **What it is:** the portfolio of a freelance Flutter developer. The site is itself a live Flutter web app, so the medium is part of the proof.
- **Who visits:**
  - founders and product leads looking for someone to build or rescue a Flutter app
  - hiring managers who skim for 30 seconds
  - developers who open developer mode to check the code
- **What the visitor should do:** see shipped work, believe the craft, then get in touch (`/contact`).
- **Mode:** Experience on `/` (the site is the artifact). Read and Operate on `/work` (a register you scan and filter).
- **Hard constraints:**
  - Flutter web only, with no HTML or CSS layer.
  - Fonts are bundled in `assets/`, and runtime fetching stays off.
  - Copy comes only from `portfolio_content.dart` through providers.
  - Never invent facts. Missing content shows a visible `TODO(me)` placeholder or is hidden.
- *Assumption, inferred from the brief, not from an interview:* the tone is calm and exact rather than playful, and there are no client logos, testimonials or real screenshots yet.

## 1. Direction

Flutter DevTools crossed with an architect's spec sheet: precise, calm, technical, confident. The page reads like a drawing set. It has a title block, numbered sheets, dimension lines and a register of drawings. Every part of it is a real widget you can inspect.

**The idea.** On this site, *the Flutter widget tree the site is built from* becomes *the drawing itself*. Inspector mode lays the real layout over the real page, so nobody else's portfolio can use this sentence.

- **Light ("paper") is primary:**
  - a warm off-white ground with near-black ink
  - hairline rules that mark real structure
  - lots of space
- **Dark ("night blueprint"):** the same system with the values inverted onto deep blue-slate. Same rules, same layout, same accent role. It is not a different style.
- **One accent,** used sparingly:
  - the primary action
  - active nav and focus
  - key links
  - inspector highlights
  - It never fills large areas, and it is never a gradient.

## 2. Color

### Neutrals (fixed for every accent option)

Ratios are WCAG contrast against the ground of the same theme, measured.

| Role | Paper (light) | Night (dark) | Use |
|---|---|---|---|
| `ground` | `#F4F1EA` | `#0E1A22` | page background |
| `ground-2` | `#ECE8DE` | `#14232D` | a tone step for panels, table hover, image wells; never a shadow |
| `ink` | `#16150F` (16.2:1) | `#E6E2D6` (13.6:1) | all running text and headlines |
| `ink-mute` | `#5C5A52` (6.1:1, and 5.7:1 on ground-2) | `#93A0A6` (6.6:1, and 6.0:1 on ground-2) | secondary metadata only, never running text |
| `rule` | `ink` at 14% | `ink` at 16% | hairlines and grid |
| `rule-strong` | `ink` at 100% | `ink` at 100% | the title block and the table header rule |
| `error` | `#B42318` | `#FF8A7A` | form errors, always shown with an icon and text |

### Accent: signal orange (chosen)

The accent has three jobs, and each job needs its own value to pass contrast:

| Job | Paper (light) | Night (dark) | Token |
|---|---|---|---|
| **fill:** buttons and highlights, with ink text on top | `#EB4700` (ink on it: 4.7:1) | `#FF6A2B` (night on it: 6.2:1) | `accent` / `onAccent` |
| **line:** outlines, focus rings, inspector boxes. Needs 3:1. | `#EB4700`, 3.4:1 | `#FF6A2B`, 6.2:1 | `accent` |
| **text:** links and active labels. Needs 4.5:1. | `#B83A00`, 5.1:1 | `#FF6A2B`, 6.2:1 | `accentText`, and `ColorScheme.primary` |

`ColorScheme.primary` is the text-safe orange, so any legacy use of `primary` as text passes AA. Filled buttons get the brighter fill from the button theme. Red is left free for errors.

## 3. Typography: drafting set (chosen)

| Role | Face | Weights | Loaded by |
|---|---|---|---|
| **display:** headlines only | Archivo Expanded | SemiBold | `FontLoader('ArchivoExpanded')` in `preloadFonts`, because `google_fonts` can't select the width |
| **text:** body and UI | IBM Plex Sans | 400/600 | `google_fonts`, bundled |
| **mono:** metadata, section numbers, captions, nav, buttons, inspector tags, code | IBM Plex Mono | 400/500 | `google_fonts`, bundled |

- All three faces are SIL OFL, with their licences in `assets/google_fonts/`. Inter, Space Grotesk and JetBrains Mono are gone.
- Plex Sans and Plex Mono read as one family, so the page has two voices.
- Mono is now part of the main UI, so it loads before the first frame together with the other faces. It is no longer lazy.

### Type scale

Body sits on a 16px base. Only five sizes do visible work.

| Token | Phone | Desktop (≥1024) | Face / weight | Leading | Tracking |
|---|---|---|---|---|---|
| `display` | 44 | 88 | display | 0.95 | -0.03em |
| `heading` | 28 | 40 | display | 1.05 | -0.02em |
| `lead` | 19 | 22 | text 400 | 1.45 | 0 |
| `body` | 16 | 17 | text 400 (600 for emphasis) | 1.55 | 0 |
| `label` | 12 | 13 | mono 400 (500 when active) | 1.35 | +0.02em, sentence case or real identifiers, never tracked all-caps |

- **Measure:** 45–72 characters.
- **Alignment:** left-aligned everywhere, except one centred moment per page at most.
- **Headlines:** two lines or fewer at every width from 320 to 1920, and at text scale 1.3 they may grow to three.
- **Figures:** tabular figures in the register and the metadata.

## 4. Space, grid and shape

- **Base unit:** 4. The scale is `4 8 12 16 24 32 48 64 96 128 160`. Any other value has to be justified in code review.
- **Grid:**

  | | Phone | Tablet | Desktop |
  |---|---|---|---|
  | Columns | 4 | 8 | 12 |
  | Gutter | 16 | 24 | 24 |
  | Outer margin | 16 | 32 | 48 |

  Content max width is 1280 and the frame centres it. Margins are equal on both sides at every width.
- **Section rhythm:** 128–160 between sections on desktop and 80 on phone. Gaps inside a section stay at 48 or less, so sections read as separate blocks.
- **Asymmetry** lives inside the grid, for example a 5/7 split or an offset start column. It never lives in the frame.
- **Radius:**
  - `0` by default: images, frames, panels, the register
  - `2` for buttons, inputs and chips
  - `4` at most, for the inspector tag
  - No pills except the focus ring around a pill-shaped control, and there shouldn't be any of those.
  - One exception: the bench's phone (`ProjectPhone`) draws a device, so its frame and screen corners follow the device, not this scale.
- **Elevation:** none at rest. A shadow appears only on things that really float: menus, dialogs, the mobile drawer and the inspector tag.

## 5. Lines and spec-sheet marks

Lines mark structure. They are not ornament. Every line separates two real regions, or measures something that is really there.

| Mark | Spec | Where |
|---|---|---|
| Hairline rule | 1px `rule` | register rows, the title-block cells, the top of each numbered section |
| Strong rule | 1px `rule-strong` | the top and bottom of the title block (navbar and case-study header), the register header |
| Dimension line | 1px `ink-mute`, dashed 4/3, with 6px end ticks and a centred mono label (e.g. `1280`) | at most one per section, measuring a real box |
| Ruler ticks | minor 4px every 8, major 8px every 64, 1px `rule`, labels in mono `label` at majors | along the hero's top edge only |
| Crop marks | 10px L-shaped corners in 1px `ink`, offset 4px outside the frame (inside the 16px phone margin) | image and preview frames, and the live-demo frame only |
| Section number | mono `label` in `ink-mute`, on the heading's baseline, e.g. `01 Selected work` | numbered sections only (see the Taste notes) |
| Annotation | mono `label` in `ink-mute`, e.g. `padding: 24` or `Column → 3 children` | 0–1 per section in normal mode. Inspector mode adds the rest. |

## 6. Motion

Minimal and precise, like a measuring tool snapping into place.

| Token | Duration | Curve | Use |
|---|---|---|---|
| `instant` | 0 | n/a | reduced motion: every token collapses to this |
| `snap` | 120ms | `Cubic(0.2, 0, 0, 1)` | hover, press, focus, chip toggle |
| `measure` | 200ms | `Curves.linear` | drawing a dimension line, the inspector outline and tag appearing |
| `settle` | 240ms | `Cubic(0.2, 0, 0, 1)` | a section's parts entering, once: a 0→1 opacity fade plus at most an 8px rise, staggered 60ms |
| `route` | 200ms | `Cubic(0.2, 0, 0, 1)` | page change (cross-fade only), plus the existing Hero image transition from the index to the case study |

- **Banned:** floating idle loops, glows, parallax, spring overshoot, scale-on-hover, card lift.
- **Reduced motion:** `MediaQuery.disableAnimationsOf(context)` sets every duration to zero, and content is never hidden waiting for an animation.
- Built-in Flutter animation widgets only (`AnimatedContainer`, `AnimatedOpacity`, `TweenAnimationBuilder`, `Hero`).

## 7. Inspector mode (developer mode, restyled)

When developer mode is on, the real site shows its own layout:
- **Outlines:** a 1px accent `line` around each `Inspectable` box. When it's active, the outline becomes 2px and the box gets a 4% accent fill.
- **Padding:** shown as 45° hatching (1px accent at 35%, 6px pitch) in the area between the box and its child.
- **Tag:** a small mono tag at the box's top-left, outside the box when there's room, reading `<label> <w>×<h>` with the size rounded to whole logical pixels, e.g. `Card 352×240`. It uses ink on the accent fill (A and B) or white on the accent fill (C), with radius 4. The tag is the one thing that has a shadow.
- **Interaction:**
  - Desktop: hovering highlights the box and shows its tag. The innermost hovered box wins.
  - Touch: a tap highlights the innermost box under it. The tap still reaches the control, so nothing has to be pressed twice.
  - Keyboard: focus inside a box highlights it.
- **Engine:** `shared/layout/inspectable.dart`, with `Inspectable(label: 'HeroSection', padding: …, child: …)`. It is one custom `RenderProxyBox` that is always in the tree, so turning developer mode on or off never remounts the child or loses its state.
  - When off, `paint` only paints the child: no extra layer, no extra composited layer, and no mouse annotation (`validForMouseTracker` is false).
  - It does not rebuild on toggle. It reads the provider with `ref.listen` and flips a field on the render object, which calls `markNeedsPaint`.
  - It works in release builds and never uses `debugPaintSizeEnabled`.
- **What gets wrapped:** sections, cards, frames and the hero's live element, about 6–12 per page. Never text runs or icons.
- **Metadata:** every box carries an explicit `label`, and key boxes add a one-line `note` (why it's built this way), a `source` (`lib/…:line` of the `Inspectable(` call, checked by a test) and the `tokens` it uses. Nothing is read from `runtimeType`, which release web builds minify. The path is built from the enclosing Inspectables.
- **Panel** (`shared/layout/inspector_panel.dart`): hovering shows only the tag; a click or tap without a drag selects the innermost box and opens one panel, docked right at ≥1024 (380 wide, below the navbar, a strong left rule, no shadow) and a bottom sheet below that (the one place it floats, so it gets `shadowElevated`). Esc, the close button or a click outside any box closes it. The panel is `ground-2`, with mono tabs marked like the active nav link:
  - **Layout:** path, note, incoming constraints → size (live from the render box), padding, margin inside the parent box, tokens, "View source" (GitHub link from `sourceRepoUrl` in `portfolio_content.dart`) and the real code at that line.
  - **Tokens:** accent (the three options from the brief), section rhythm, control radius (0/2/4) and type scale, applied through `themeTokensProvider`. Never saved; switching Inspect off resets them.
  - **Perf:** rebuilt boxes flash while the tab is open, rebuild counts per label, and a frame-time graph from `SchedulerBinding` timings with a 16.7 ms line.
  - **A11y:** tap targets under 44 px outlined in `error` on the page (semantics are switched on only while this tab is open), the semantics labels inside the box, and contrast ratios of its text against the ground.
- **Zero cost when off:** AppShell only builds the panel layer while Inspect is on; keyboard, pointer, timing and semantics hooks exist only while the panel (or its tab) is open.
- The existing per-demo "Show code" source viewer stays as it is and is restyled with the mono face.

## 8. Components (rules shared across pages)

- **Navbar:**
  - The wordmark in display or mono, then the existing destinations in mono `label`, then three small 48 px keys (language `ع`/`EN`, theme moon/sun, Inspect magnifier, filled while on), then one strong action: **Start a project** (accent fill, arrow), `Hire me` on phones and tablets.
  - Phones keep only Hire me and the menu in the bar; theme, Inspect and language live in the drawer.
  - The switch into Automation is not in the bar: it floats at the bottom-left corner (the full plate on desktop, the gear alone below 1024 px).
  - The active link is accent text with a 2px accent underline.
  - The bar is a plain ground strip with a strong bottom rule. No blur and no glass.
- **Buttons:**
  - Primary is the accent fill with ink text (or white for C), radius 2, height ≥ 44.
  - Secondary is ink text with a 1px ink border.
  - No gradients, no icons for decoration, no lift on hover. Hover only steps the fill tone.
- **Focus:** a 2px accent `line` ring with a 2px offset on every interactive element, in both themes.
- **Tap targets:** ≥ 44×44 with an 8px gap between them.
- **Images and previews:** square corners, crop marks, and a mono caption below (`Fig. 2 · Booking flow`). A missing image shows a `ground-2` well with crop marks and the caption `TODO(me): screenshot`, never an icon in a box.

## 9. Banned (generic AI UI)

- purple, indigo or blue gradients, and any gradient at all
- glow blobs and radial background lighting
- glassmorphism and backdrop blur
- green "available" dot pills
- floating code-card collages
- icon-in-rounded-square card grids
- three identical feature cards in a row
- hover lift on cards
- emoji
- self-referential stats ("6 demos on this site")
- filler copy ("passionate developer with a keen eye")
- shadows on things at rest
- a styled accent word inside a headline
- tracked tiny all-caps eyebrows above headings

## 10. Taste guardrail: conflicts with this brief, resolved

The Taste skill's house rules ban mono outside code, index numbering, hairline rules, grid lines and crop marks, which are this brief's signature. Impeccable's rule is that *the brief wins*, so they stay, with discipline that keeps them functional rather than costume:
1. **Mono** is used for things that really are metadata or identifiers: the year, the stack, sizes, widget names, nav and captions. It is never used for running text or headlines.
2. **Numbers** go only where the order is real: the numbered sections of the home page and the case study, the drawing register and the 4 process steps.
3. **Lines** must separate two real regions or measure a real box (§5). There are no decorative boxes and no full-page background grid. Ruler ticks appear only along the hero's top edge.
4. **Crop marks** go only on media frames.
5. **Annotations:** at most one per section in normal mode.

Taste rules that apply unchanged:
- no eyebrows
- running text in full ink
- headlines of two lines or fewer
- one primary action per screen
- flat colour
- a section never shares its neighbour's layout
- the footer is a designed close

## 11. Content gaps (owner to fill, never invented)

These show as `TODO(me)` until real values exist, or are hidden:
- the real name and monogram
- the email
- case-study images and outcomes
- proof stats (hidden until real)
- repository and demo links (shown only when real)


## 12. The Automation Laboratory: "The model-maker's bench"

`/automation` is a second environment, not another Flutter page. It shares infrastructure with this site (routing, localization, accessibility helpers, theme plumbing, the snapshot transition) but **none of §1–§10's presentation**: no Archivo Expanded, no drafting corners, no Inspector, no orange accent (except where the bench shows the Flutter page underneath, §12.7). Sections 12.1–12.10 are its rules; inside `/automation` they win. Code: `features/automation/automation_theme.dart` (`BenchColors`, `BlueprintColors`, `LabTokens`, `LabShape`, `LabType`). Product and architecture notes: `docs/automation.md`.

**Identity.** A miniature delivery town on a plywood board, on a model-maker's workbench. Visitors look down at a small world someone built by hand and fitted with instruments: brass hardware, a cable conduit, a flip clock, labelled stations. Then they find out it runs.

**Personality.** Patient, precise, slightly wry. Things move with small physical tells (a van settling, a barrier lifting, a driver drumming on the roof while a hand-over is missing). Playful, never childish: no faces on vehicles, no speech bubbles, no confetti. Technical, never a dashboard: no cards in a grid, no tabs, no KPI tiles.

**Avoid:** generic dashboard cards and tabs, a navbar, neon, glows, decorative gradients, random decoration, technical grids on the board, filling every space.

### 12.1 Materials and colour

Materials, not UI greys. Light falls from the **top left**: top faces are lighter (`LabTokens.topOf`), contact shadows fall down and to the right, everything is matte.

| Material | Use | Light | Dark (after hours) |
|---|---|---|---|
| Workshop wall (`ground`) | the page | `#E8E4DA` | `#121416` |
| Birch ply (`ply`, `plyEdge`) | board rim and front edge, drawer, wooden details | `#E0C79B` / `#BF9F72` | `#8A7454` / `#5F4F3A` |
| Sage paint (`terrain`, `terrainShade`) | the board's terrain, the median | `#B4C49A` / `#9EB083` | `#55634A` / `#48553F` |
| Matte asphalt (`road`) | roads, the console, the printer | `#3A3F45` | `#1E2226` |
| Chalk (`roadMark`) | road markings, signs, console text | `#F1ECE0` | `#D2CBB9` |
| Brass (`brass`, `brassShade`) | screws, nameplate, lamp chain, contact tag | `#C1924A` | `#CB9C50` |
| Paper (`paper`) | receipt, index cards (stays light, lamp-lit; text always `paperInk`) | `#FAF7F0` | `#EDE7DA` |
| Lamp (`lamp`) | windows, street lamp, headlights, beacon, the lamp pool | `#FFD27A` | `#FFCF73` |

Process identities, each with a **cue that is not colour**:

| Identity | Colour | On the board | In the blueprint / receipt |
|---|---|---|---|
| By hand | amber `#E3A21A` (dark `#F0BC43`) | a worker in amber overalls with a clipboard beside the station; amber striped stop line | hand icon + "By hand"; amber header |
| Workflow | cobalt `#2A55D6` (dark `#7D9CFF`) | a cobalt module with a bolt fitted on the station, a drop cable, the conduit beside car B's road; no stop line | bolt icon + "Workflow"; solid wire with what it carries |
| A person deciding | violet `#7450CF` (dark `#B39AFF`) | a booth with a violet roof, a seated person behind the window, a diamond on the roof; violet stop line; a cable socket when it joins the workflow | person icon + "Person" |

Contrast ratios are in `automation_theme.dart` beside each colour (WCAG, against the ground of the same theme).

**Dark is the same bench after hours**, not an inversion: the wall goes dark, the board dims but keeps its materials, a faint warm lamp pool sits around the board, the warehouse lamps, the house window, the street lamp and both vans' headlights come on. Paper stays paper.

### 12.2 Typography

IBM Plex Sans throughout, sentence case. IBM Plex Mono only for instruments and stamped hardware: the flip clock, the van slates, the receipt, the nameplate and contact tag. Anything in mono is a measurement or a label stamped on an object.

### 12.3 The miniature world (`lab/bench_world.dart`)

- **Board:** a plywood slab with a darker front edge, brass screws in the corners and a soft contact shadow; inside the rim, painted sage terrain. No grid. Its aspect is capped (height ≤ 0.58 × width on desktop) so the wall around it stays as breathing room.
- **Scale:** the world is laid out on a logical board and scaled up to fill the real one (`RaceStage`, factor 1–1.5), so a bigger screen is a closer look, not a sparser town.
- **Roads:** asphalt with chalk kerbs and dashed centre lines, checkered start and finish. One road per van, a planted median between them with bush clumps and the checkpoint signs (chalk on slate, pressable).
- **Warehouse:** painted sheet metal with an eave, ribbed cladding, a roll-up door and a lamp where each road leaves, pallets on its apron.
- **Customer's house:** walls, a terracotta roof, a door, a window that lights after hours, a mailbox at the gate, the customer at the door: waiting, then holding the parcel, then waving once both vans have arrived.
- **Stations:** order kiosk (screen lights up in the workflow), payment booth and barrier (the arm lifts in the workflow), approval booth (always a person), parcel scale, post box (the flag goes up in the workflow). Fittings as in §12.1.
- **Conduit:** car B's hand-overs, from the same `wireStateOf` the blueprint uses: a laid cobalt cable with clamps (flowing), dashed amber (wired but someone carries it), two unplugged ends (missing). Board and graph cannot disagree.
- **Vans:** one body for both (rounded-nose step van, parcel strapped on the roof, plate letter A/B). Van A: amber, a clipboard on the dash. Van B: cobalt, a roof beacon and a side cable socket. Tells: wheels turn with distance, a small bob while driving, a nose dip and brake lights at a stop, the beacon lights at an automated check, the driver stands out with the clipboard while working by hand, drums on the roof while a hand-over is missing, headlights after hours. All derived from the race clock: nothing moves while the vans wait.
- **Scenery:** a few trees, a bench, a street lamp, pallets. About 40 % of the board stays plain terrain.

### 12.4 Controls

| Control | Treatment |
|---|---|
| **Race / Race again** | `LabButton` start key: chalk fill, asphalt text, flag, on the asphalt console. |
| **Automate it** | `LabButton` automate key: cobalt. Starts the website-wide sequence (§12.9). |
| Flip clock | three dark flip digits in chalk mono, "Time N units" to screen readers. |
| Van slates | per van: a coloured letter tile and its status in chalk mono. |
| Checkpoint signs | chalk on slate in the median; press to open the task in the blueprint (lamp-coloured edge when selected). |
| Back to the start | a chalk icon key on the console after a race. |

All keys ≥ 44 px, visible focus (brass ring on bench objects, the theme focus ring on keys).

### 12.5 Motion

Every motion shows a state change: vans move because the clock runs; a station is refitted when its task changes owner; a wire draws when a hand-over is wired; tools slide when they open. Durations come from `AutomateTimings` (§12.9). Reduced motion: the race completes at once, wires and nodes appear without travel, tools appear without sliding, the camera never moves; every step still gets its turn.

### 12.6 The bench instead of a navbar (`features/automation/bench_fixtures.dart`, shell)

No bar, no links. Fixed to the bench:

- **Brass nameplate** (top start): `MA · Automation Laboratory` stamped in mono between two screws; back to the bench.
- **Brass contact tag** (top end): `Hire me` on a brass tag hanging from a screw, always visible; on `/automation` it opens the contact card, elsewhere the contact page. It swings slightly on hover and glows while the sequence points at it.
- **Desk lamp pull-chain** (top end): the theme switch. A tug drops the bead and lets it spring back; spoken as "Desk lamp: switch to dark/light theme".
- **Page corner** (bottom start): §12.7.
- **Language key** (top end, between the tag and the chain): a small brass key stamped `ع` or `EN`, the other language; spoken with its full name. It takes the bench apart and rebuilds it in that language (§12.11).

### 12.7 Experience portal

The Flutter site is the **paper face**; the laboratory is the **bench under it**. One `PageCorner` widget (`features/automation/bench_fixtures.dart`) draws both portals; each shows the other experience underneath.

- **Automation side** (bottom start): the bench's sheet is dog-eared, showing Flutter paper, a ruler, the ember and `Flutter`. Hover or focus peels it further (72 → 96 px). "Switch to Flutter Engineering", button.
- **Flutter side** (`AutomationPortal`, `features/automation/experience_portal.dart`, passed to `AppShell` as `portal`): the Flutter page's bottom left corner is dog-eared, showing birch ply, a ruler, brass and `Automation` (84 → 108 px). Always bottom left, in both languages (bottom right holds scroll-to-top). "Switch to Automation Laboratory", button, accent focus ring. No floating button, no navbar item.
- **The switch** (`switchExperience`): `SnapshotTransitionHost` pictures the screen, `router.go` runs underneath (one history entry), and an effect from `shared/layout/page_turn_effects.dart` takes the picture away. The shells have no page animation of their own (`NoTransitionPage`), so what is uncovered is the settled destination.
  - **Flutter → Automation, `PageRollEffect`** (1.7 s, `easeInOutCubic`): the page rolls up from the bottom left corner on a 45° line into a paper roll that thickens as it goes (radius 16 → 60 px), the sheet's back outside with the print faintly showing through mirrored, shadows ahead of and behind the roll.
  - **Automation → Flutter, `PageFlipEffect`** (1.5 s): the bench's corner lifts and curls (first quarter), then the sheet folds over on itself and is carried off, the fold swinging from 45° to 15° off upright like a book page; the flap shows the sheet's back with a soft shadow on the page below. Mirrored from the bottom right in Arabic.
- Browser back and forward switch at once, without the turn. Reduced motion: the host's 250 ms crossfade; corners don't peel.

### 12.8 Artwork

Code-drawn first, replaceable later. `BenchArt` (`lab/bench_art.dart`) holds optional decoded images by id; each drawing in `RaceBoardPainter` asks for its id (and state) first and paints the code version when there is none. The commission spec is in `docs/automation.md` ("Custom assets").

### 12.9 The bench layout, the tools and the sequence

`/automation` is one screen with no page scroll: the fixtures strip, the board, the console in front of it, and three tools at rest on the bench:

| Tool | At rest | Open | The board |
|---|---|---|---|
| **Process** | a blueprint roll at the start edge | an unrolled blueprint (Prussian blue, chalk lines, the one place with a grid), car B's node editor | moves aside (start side, 36 %, 360–480 px) |
| **Results** | a receipt printer at the end edge; its paper tongue grows with each race, its lamp lights when there is a receipt | a receipt with a torn edge, feeding out (900 ms): winner, totals, difference, breakdown, previous run, the units note, "Bring one process you repeat" | moves aside (end side, 30 %, 320–400 px) |
| **Projects** | a birch card drawer at the front end corner | index cards from the automation archive, or the empty-state card | shrinks above it (36 % of the height) |
| Contact | the brass tag | a brass-framed card | shrinks below it |

One tool at a time; it slides in 480 ms `easeInOutCubic` while the board resizes on the same curve. Phones: the board runs top to bottom, the tools lie in a tray under the console and open as bottom sheets (64 % of the height).

**Automate it** (`lab/site_sequence.dart`): the website runs its own workflow. The website's graph (Experiment → Process → Execution → Results → Projects, Results → Contact) is laid over the board on blueprint paper: nodes appear one by one, wires draw from output to input pin and latch, one lamp-coloured pulse runs through. Then the graph folds into a strip above the board and the page executes it: the camera leans in on the start line (experiment), the blueprint opens and car B is wired task by task (process), the board gets the whole bench and the race runs (execution), the receipt prints (results), the drawer opens (projects), the brass tag glows (contact). It finishes at the results with Replay, Back to the start, and Explore (Process, Results, Projects, Contact). Next skips a beat; Stop, Esc, opening a tool by hand or leaving the page ends it. Node states: placed (ring), connected (link), armed (bolt), running (play, white), done (tick).

### 12.10 Words

The question lives in the console (`Same process. Who wins?`), the result in one sentence, everything else is shown. The receipt and the drawer say plainly that these are simulated units and that there are no automation projects yet.

### 12.11 Changing language: the bench comes apart (`lab/mechanical_transition.dart`)

The Flutter side keeps its dust. On the bench, a language change lifts a random handful of the bench's own pieces (props on the board, signs, fixtures, desk tools, console parts), scatters them, and brings each back to wherever the new language's layout puts it. The rest stay put, so the bench always holds together.

- **Which:** usually 12–24 pieces, sometimes 6–11, now and then 25–32; never more than 70 % of what is on screen; spread over the manifest categories (at least three; at most one building); never the same set twice in a row.
- **How:** lift with a short shiver and a shadow (250 ms), out 450–700 ms (straight, diagonal, up; some turn, a few flip), a short drift, back 550–850 ms on a bowed path, a touch past and settle (200 ms). Vans drive off and back with a skid, parcels and workers hop, the blueprint roll rolls, the receipt and tags flutter, the page corner curls. A few amber sparks (lamp colour) where a piece comes off and lands; thin brass outlines mark the empty mounts. No flash, no glow, no shake.
- **Language:** the old screen fades into the new one while the pieces are away; they land on the new layout (measured after it is laid out, and again just before they return).
- **Reduced motion:** the host's short crossfade, nothing flies.

### 12.12 The phone bench: focus (`lab/phone_focus.dart`)

Below 720 px (where the roads already turn to run down the board and the tools move into a tray) the bench rearranges itself around what the visitor is using. Wide benches never do: every piece stays in view there.

| Focus | Board | Console | Tray | Fixtures strip |
|---|---|---|---|---|
| Resting | leads, full width | short: keys, clock, status | at rest | in place |
| Race (brass tag "Closer", or a tap on the board) | takes the freed room | full: keys, clock, both slates, status; docked at the bottom beside the page corner | slides down out of view | folds up |
| Tool (Process, Results, Projects from the tray) | stays, set back (94 %) and dimmed; a tap on it brings the race forward | slides down | slides down | in place |

- One focus at a time (`StageState.panel` or `StageState.raceFocused`, never both). Racing, editing the blueprint or reading the receipt inside a focus never re-triggers one.
- The way back is always the same place: the brass tag on the board's corner reads "Back to bench" in the race focus; a tool keeps its ✕; Esc works in both. Race state, the wiring and the receipts are untouched by any focus change.
- Movement: the panels' own 480 ms `easeInOutCubic` (`AutomateTimings.panelMove`); everything moves together, nothing jumps. Reduced motion: the same arrangement, no movement.
- The contact card stays its small sheet; it is not a focus. The page corner never moves.
- Automate it is its own guided sequence: starting it ends any focus and the phone bench keeps its plain arrangement (full console, tray, sheets) for the whole run.
