# Automation experience: architecture handoff

Canonical reference for the Automation expansion. The Flutter site itself is documented in `architecture.md` and `DESIGN.md`; this file only records what the expansion adds.

## Decisions (locked)

- **URLs.** `/` is the existing Flutter landing page (the primary experience, no chooser page); `/automation` is the Automation experience; `/flutter` redirects to `/`. Visitors get direct links to either. Flutter subroutes (`/work`, `/work/:slug`, `/playground`, `/playground/:slug`, `/about`, `/contact`) and the old redirects (`/ui-showcase`, `/widget-gallery`, `/app-demos`, `/architecture`, `/services`) are unchanged. Nothing moved under `/flutter/`.
- **Separate shells.** `AppShell` (Flutter) is untouched. Automation has `AutomationShell` (`features/automation/`). Do not generalise `AppShell` to serve both.
- **English and Arabic** (Phase 6C). Automation strings stay English in code; widgets translate them when shown with `context.lab(...)` (`features/automation/automation_copy.dart`: exact entries plus `{0}` templates, translated part by part; idempotent). The Arabic is a draft for the owner's review. `test/automation_copy_test.dart` fails on any English word left on the Arabic bench. Layout uses no left/right assumptions that RTL would break (Material widgets, no hard-coded `Positioned(left:)`). The Flutter Arabic experience and the dust language transition are unchanged.
- **URL is the source of truth** for which experience is active. There is no experience provider.
- **The Inspector is Flutter-only.** `AutomationShell` renders no `InspectorLayer`, no `Inspectable`, and hides the inspector's MaterialBanner on entry. A future Automation workflow inspector is a separate feature.

## Routing

`AppRoutes.home = '/'` (the Flutter home: wordmark, drawer logo, 404 button), `AppRoutes.flutter = '/flutter'` (redirect to home), `AppRoutes.automation = '/automation'`. `isAutomationPath()` decides which shell the router's `errorBuilder` uses, so an unknown `/automation/...` path gets an Automation 404 and everything else gets the Flutter 404.

| Path | Page | Shell |
|---|---|---|
| `/` | `LandingPage` | `AppShell` |
| `/flutter` | redirects to `/` | `AppShell` |
| `/work`, `/work/:slug`, `/playground`, `/playground/:slug`, `/about`, `/contact` | unchanged | `AppShell` |
| old redirect URLs | redirect as before | `AppShell` |
| `/automation` | `AutomationPage` (the laboratory) | `AutomationShell` |
| `/automation/playground` | redirects to `/automation` | `AutomationShell` |
| `/automation/case-studies` | redirects to `/automation?open=projects` (the project drawer) | `AutomationShell` |
| `/automation/contact` | `AutomationContactPage` | `AutomationShell` |
| `/automation/<unknown>` | `AutomationNotFoundPage` | `AutomationShell` |
| any other unknown path | `NotFoundPage` | `AppShell` |

## Shared vs feature-specific

Shared: router, `AppRoutes`, theme and providers (theme mode, profile), `MaterialApp.router`, the locale transition host. Feature-specific: everything in `features/automation/`.

## Experience switch

Two sides of one sheet (DESIGN.md §12.7). Both portals are a dog-eared `PageCorner` (`features/automation/bench_fixtures.dart`): on Flutter, `AutomationPortal` (`experience_portal.dart`, passed to `AppShell` by the router), spoken "Switch to Automation Laboratory"; on the bench, spoken "Switch to Flutter Engineering". Both call `switchExperience`, which runs `router.go` under the snapshot host with `PageRollEffect` (to Automation) or `PageFlipEffect` (to Flutter) from `shared/layout/page_turn_effects.dart`. Automation has its own theme (DESIGN.md §12), applied by `AutomationShell` with a `Theme` widget, so `MaterialApp` and the Flutter theme are untouched.

## Deployment

`.github/workflows/deploy.yml` writes a real `index.html` per known route (now including `flutter` and `automation`) and copies `index.html` to `404.html`, so unknown paths, including `/automation/...`, still boot the app. The `--base-href "/<repo>/"` behaviour is unchanged.

## Phases

1. **Routing foundation and Automation shell** (done): this document's routes, placeholder pages, switch links, tests in `test/routing_test.dart`. A first version had a chooser at `/`; it was removed so Flutter stays the landing page.
2. **Generalised transition infrastructure** (done): see "Transition infrastructure" below; tests in `test/snapshot_transition_test.dart` and `test/localization_test.dart`. No mechanical effect yet.
3. **Automation identity and laboratory** (done, revised): see "Phase 3 (revised)" below; tests in `test/automation_test.dart`.
4. Race and workflow engine behind the laboratory's entry points (not started).
5. Case studies: the data-driven archive exists (Phase 6), empty until there is real work.
6. The model-maker's bench (done): see "Phase 6" below.
7. Mode-switch transition (see below), not started.
8. Automation localisation (Phase 6C, done): see "Language change on the bench" below.

## Transition infrastructure (Phase 2)

Two layers, in `shared/layout/`:

- **`SnapshotTransitionHost`** (`snapshot_transition.dart`), the lifecycle. Mounted once through `MaterialApp.builder` (inside `LocaleTransitionHost`). `run(effect:, reducedMotion:, change:)` waits for a clean frame, captures the `RepaintBoundary` (`toImageSync`, pixel ratio capped at 2), covers the screen with an `AbsorbPointer` overlay, calls `change` once, animates `0→1` over `effect.duration`, then disposes the run and the image. Owns sequencing, capture, input blocking, reduced motion, errors and cleanup. It knows nothing about locale, routes or experiences.
- **`SnapshotEffect` / `SnapshotEffectRun`**, the look. `start(snapshot, size)` builds per-run state; `run.paint(canvas, size, t)` draws the old screen's picture for progress `t`; `run.dispose()` frees effect-owned resources (called exactly once). The snapshot belongs to the host: effects read it, never dispose it. `CrossfadeEffect` (250 ms fade) is the shared restrained option.

`LocaleTransitionHost` is now a thin adapter: `switchLocale(locale)` calls `run` with a `DustEffect` (RTL sweep from the target language) and `change: () => onLocaleChanged(locale)`. Public API (`of`, `switchLocale`, `running`) is unchanged, except `running` is now a read-only `ValueListenable<bool>`. The dust painter and timings are moved verbatim.

Policies:

- **Overlap:** `run` returns `false` and does nothing while a transition runs. No queueing, no cancellation.
- **Reduced motion:** the caller picks `reducedMotion` per call (default `CrossfadeEffect`; `null` = change at once, no overlay).
- **Failures:** capture or `effect.start` throws → error reported, `change` still runs, no overlay. `change` throws → reported, overlay removed at once. Host disposed before the capture frame → `change` never runs; disposed mid-run → everything freed. `running` always ends `false`.

**Extension point for the mechanical effect:** a new `SnapshotEffect` subclass in `features/automation/` (or wherever it is used), plus a caller that does `run(effect: MechanicalEffect(), reducedMotion: <own choice>, change: () => context.go(...))`. It must reach the `SnapshotTransitionHostState`: either expose it beside `LocaleTransitionHost.of` or give the host a `GlobalKey`. Do not add mode logic to the host.

Limits a future phase must respect:

- An effect only paints on a canvas over the live app. It sees the old screen as one flat image, not as widgets. Wherever it doesn't paint, the new (live) screen shows through. That is how "the Automation UI assembles" can be real UI: animate the old picture apart and let the live page show in the gaps. Separating real components would need per-region captures or a second, post-change capture; add that to the host only when the effect needs it.
- Effects have no `BuildContext`; pass theme colours into the effect's constructor.
- Completion is time-based (`duration`). There is no effect-driven "done" signal.
- One transition at a time across the whole app (language and mode share one host).

## Design direction, not implemented

- **Mode transition.** Switching Flutter to Automation should feel like the site mechanically reconfiguring itself: the interface separates into components, panels and layers move apart, gears and mechanisms show, parts reposition and connect, and the Automation interface assembles from them. It must end by revealing the real Automation UI, not a decorative animation. No copyrighted footage, characters or assets. Respect reduced motion. The language-switch dust transition stays as is.
- **Automation identity.** Own look, navigation, workflow playground and case studies, still clearly the same person's portfolio.

## Must stay untouched

Flutter pages and content, the Inspector, the language transition and Arabic support, existing providers and the ShellRoute setup.

## The laboratory (Phase 3, revised twice)

`/automation` is a two-car delivery race. The race is the first screen; car B's process and the results support it below. Contact, projects, about and the Flutter switch live in the support dock.

**Layers** (`features/automation/lab/`):

| File | Role | Flutter? |
|---|---|---|
| `lab_process.dart` | the process: five tasks (label, kind, simulated effort, what each car does) and the real hand-overs between them | no |
| `lab_sim.dart` | the simulation: `Workflow` (each task by hand, automated, or a person in the workflow), `planRun` → timed `Leg`s, `frameAt` → where a car is, `automationSteps` → what Automate it does | no |
| `lab_controller.dart` | application layer: `LabController` (Riverpod Notifier) owns the workflow, the race clock, phases (ready / automating / running / finished), the Automate it sequence and the results | Riverpod only |
| `race_stage.dart` | rendering: `RaceStage` (legend, board, checkpoint labels), `StageGeometry`, `RaceBoardPainter`, `drawVan`, and `_RaceDriver`, a Ticker that only calls `advance` | yes |
| `workflow_panel.dart` | car B's process: flip tasks, hand-over states, Automate it log, `CheckpointDetails` | yes |
| `results_panel.dart` | the last race's breakdown, from the legs each car ran | yes |

**Timing rules** (`lab_sim.dart`, simulated units, not measurements): each road segment 4; a task by hand takes its effort (order 6, payment 5, approval 4, courier 6, email 3); a task in the workflow 1; the approval always takes 4 because a person decides; a hand-over that is not connected (either side outside the workflow) adds 3 waiting for someone to pass the work on. The clock runs at 8 units a second.

**Flow:** both cars start at the line with car B on the baseline (everything by hand), so the first race is a tie, and the page says why. **Automate it** rebuilds car B's process one task every 600 ms (log, highlighted prop and row, links appearing on the board): repetitive work, the payment check and the courier booking go to the workflow; the approval stays with a person but joins the workflow; only the process's real hand-overs connect. **Start experiment** runs both cars from their current processes; **Back to the start** returns them; **Race again** reruns; **Restore the manual process** undoes car B. Visitors can also flip single tasks; a half-automated process is not an error, the car just waits at unconnected hand-overs. Reduced motion: the race and Automate it complete at once.

**Real vs deferred.** Real: the simulation, the race, Automate it, flipping, results and the previous-run comparison. Deferred: dragging or rearranging tasks, adding or removing steps, any randomness or real integrations, sound, the mechanical transition.

**Visuals are provisional and replaceable.** Everything on the board is painted in `RaceBoardPainter`: the vans in `drawVan`, the props in `_prop`, the warehouse and customer in `_warehouse` / `_customer`. Swapping in image assets means changing those functions; the simulation and geometry stay.

**Shell:** a 56 px lab strip (brand, theme toggle), no nav. **Support dock** (`support_dock.dart`): "Contact & more" at the bottom end; Contact me, Projects and case studies, About the engineer (`/about`), the experience switch. Opening focuses the first item; Esc closes.

**Routes:** `/automation/playground` redirects to `/automation`.

The old stubs (`lab/experiment_stage.dart`, `lab/workflow_panel.dart`, `site/`, `support_dock.dart`, `widgets/workflow_chain.dart`) were deleted in Phase 6.

## Phase 4: visual identity ("Bench")

The laboratory now has its own design system (docs/DESIGN.md §12): the Bench palette with three process identities (amber by hand, cobalt workflow, violet person) each paired with a non-colour cue, IBM Plex Sans + Plex Mono instruments (no Archivo Expanded), rounded tactile surfaces with hard lips instead of 2 px drafting corners, and its own keys. `AutomationTheme` still starts from `AppTheme.withPalette` for Material plumbing and `AppDecorations` (read by shared widgets), then overrides the text theme, component themes and adds `LabTokens`.

New: `lab/lab_widgets.dart` (`LabButton` with start / automate / quiet keys, `LabPlate`, `ModeBadge`). Restyled: the board (cutting mat, kerbed roads, raised props, lettered vans with the package on the roof, van B's roof sensor, hatched stop bars, ring markers by kind), the legend (lane cards + clock well), controls (stacked full-width on phones, explanation moved below them), car B's process (mode stripes and keys), results (per-car totals and stacked time bars), the lab strip (lab mark), the dock. Not changed: the simulation, controller, timing rules, keys used by tests.

## The table (replaces Phase 5's page-as-a-workflow)

> Superseded by Phase 6 for the shell (no Automation bar), the projects (no Flutter work in the lab), Automate it (now the website-wide `SiteSequence`, not the tour) and the visuals. Kept as history.

Owner feedback after Phase 5: too many words, a newspaper instead of a scrapbook, and the node graph should be something visitors edit. Now:

- `/automation` is one screen: the race in the middle, pieces that come in from their own sides (docs/DESIGN.md §12.9). `automation_home_page.dart` (`AutomationPage`, `StageLayout`, the pieces, the tour bar).
- `lab/process_graph.dart`: car B's process as an editable node graph. `lab/stage_controller.dart`: which piece is open, and the tour (`TourStep`: wiring, racing, results, projects, contact, done). The tour asks the race controller to automate and to start, and moves on only when the race reports back; it never touches the clock or writes a result.
- Model: `Workflow` now stores **wires** (`LabConnection.id`s). A hand-over is connected only when it is wired and both tasks are in the workflow; otherwise car B waits `SimCosts.handover`. `LabController.setMode` / `setWire` / `toggleWire`; Automate it wires the real hand-overs it connects and repairs only what is missing.
- Results are a compact card (`results_panel.dart`) with a `Simulation` tag; projects are the real Flutter case studies plus an Automation case studies card that says they come when real.
- Shells: the Automation bar (`AutomationBar` in `automation_shell.dart`) replaces the lab strip and the "Contact & more" dock. The Flutter navbar has three icon keys and Start a project; the switch into Automation floats at the bottom-left (`app_shell.dart`).
- Removed: `site/` (the page graph), `support_dock.dart`, `lab/workflow_panel.dart`, `lab/experiment_stage.dart`, `widgets/workflow_chain.dart`.

Tests: `test/automation_test.dart`, `test/lab_sim_test.dart`. Screenshots: `SHOT_DIR=out SHOT_LAB=1 flutter test test/tool/automation_shots_test.dart`.

## Phase 6: the model-maker's bench

Visual identity and interaction model: DESIGN.md §12. This section is the architecture.

**Responsibilities (each in one place):**

| Concern | Where | Notes |
|---|---|---|
| Race simulation | `lab/lab_process.dart`, `lab/lab_sim.dart` | unchanged rules; `WireState` / `wireStateOf` moved here so the board and the blueprint read one value |
| Workflow + race state | `lab/lab_controller.dart` (`LabController`) | unchanged, plus `automateIt(interval:)` and `completeAutomation()` (used by Next) |
| Tool presentation | `lab/stage_controller.dart` (`StageController`) | only which tool is open; the tour logic moved out |
| Website-wide sequence | `lab/site_sequence.dart` (`SiteSequence`, `siteWires`, `NodeState`) | one timer; talks to the race and the tools only through their public methods; moves on when the race reports back |
| Pacing | `lab/automate_timings.dart` (`AutomateTimings`, `automateTimingsProvider`) | every duration in one const object; `AutomateTimings.instant` for reduced motion |
| Blueprint graphs | `lab/process_graph.dart` (car B), `lab/site_graph.dart` (the website: sheet over the board, then the strip) | |
| Miniature world | `lab/bench_world.dart` (`RaceBoardPainter`, `paintVan`), `lab/race_stage.dart` (`RaceStage`, `StageGeometry`, the race ticker) | |
| Asset loading | `lab/bench_art.dart` (`BenchArt`, `BenchArtIds`, `benchArtProvider`) | empty by default; see "Custom assets" |
| Desk tools | `lab/desk_tools.dart` (`DeskTool`, `ToolPanel`, `ProjectDrawer`), `lab/results_panel.dart` (the receipt) | |
| Bench fixtures | `bench_fixtures.dart` (`Nameplate`, `LampChain`, `ContactTag`, `PageCorner`), `automation_shell.dart` | the Automation navbar (`AutomationBar`) is gone |
| Project archive | `core/content/automation_projects.dart` (model + `automationProjects`), `core/state/automation_projects_provider.dart` | Flutter case studies are not read anywhere in the lab |

**The race stays independent.** Race and Process › "Wire car B for me" (`process-auto`) drive `LabController` directly and never touch `SiteSequence`. `SiteSequence` calls `automateIt`, `start`, `finishNow`, `completeAutomation`, `reset`, `restoreManual` and reads `LabState.phase`; it never advances the clock or writes a result. Both controllers can be tested alone (`test/lab_sim_test.dart` covers the sequence's state rules without widgets).

**The website-wide sequence.**

1. Assemble: six nodes (`SiteNode`: experiment, process, execution, results, projects, contact) appear one by one on a blueprint sheet over the board.
2. Connect: five real relationships (`siteWires`: question, workflow, timings, evidence, next step) draw from output to input pin and latch; a node shows "connected" once a wire touching it has latched.
3. Arm: one pulse at `signalSpeed` over the graph's logical length (`sitePulseLength`).
4. Guide: the sheet folds into a strip above the board and each node runs in turn. Experiment: the camera leans in on the start line. Process: the blueprint opens and the race controller wires car B (one task per `taskConfigure`); the next step waits for the race to say it is done. Execution: tools close and the race runs on its own clock; the next step waits for the finish. Results: the receipt prints. Projects: the drawer opens. Contact: the contact card opens and the brass tag glows.
5. Done: the receipt stays open; the strip offers Replay (car B back to manual, then from the top), Back to the start, and Explore (Process, Results, Projects, Contact).

Next skips the current beat (its state change happens at once); Stop, Esc, opening a tool by hand or leaving the page ends it, and a race already running finishes on its own. Automate it and Race are disabled while it runs.

**Pacing (default `AutomateTimings`; measured end to end in the test suite and screenshots: about 31 s, of which 7.5 s is the race itself):**

| Beat | Duration |
|---|---|
| Node appearance / stagger | 240 ms / 180 ms (6 nodes ≈ 2.6 s) |
| Wire draw + latch | 420 ms + 160 ms (5 wires ≈ 2.9 s) |
| Pulse | 860 px at 520 px/s ≈ 1.65 s |
| Experiment | 1.8 s |
| Process (car B wired) | 5 × 700 ms + the last tick + 480 ms panel ≈ 4.7 s |
| Execution | the race: 60 units at 8 units/s = 7.5 s, then 1.2 s |
| Results | 900 ms print + 3 s reading |
| Projects / Contact | 2.2 s / 2 s |

Reduced motion uses `AutomateTimings.instant`: zero movement, shorter holds kept so each step is announced (live region captions), the race finishes at once.

**Projects.** Add an `AutomationProject` to `automationProjects`; the drawer lists it as an index card (category, status stamp, title, summary) and opens it in place (description paragraphs split on a blank line, technology chips, images with alt text, links through `openLink`). Images must also be listed under `assets:` in pubspec.yaml. With the list empty, the drawer shows "Nothing filed yet." and why.

## Custom assets (optional; the code-drawn world ships as is)

One family, so pieces can arrive one at a time:

- **Camera:** side-on, about 25° above the horizon (the front and a sliver of the top of every object).
- **Light:** top left. **Line:** about 2 px dark outline (`#1B2024`) at 1×. **Fill:** flat, at most two tones per material, from the palette in DESIGN.md §12.1.
- **No** baked shadows, ground or text. Transparent background.
- **Format:** SVG preferred (named groups per state), else PNG at 1×/2×/3×.
- **States** are separate files: `<id>.<state>.svg` (or `.png`). The painter asks for `id.state`, then `id`, then paints its own version.

| # | Id | Purpose | Look | Size 1× | States |
|---|---|---|---|---|---|
| 1 | `van_a` | Car A | rounded-nose step van, amber, driver at the wheel, clipboard on the dash, parcel strapped on the roof, nose to the right | 52×40 | default, `brake` |
| 2 | `van_b` | Car B | the same body in cobalt, roof beacon, side cable socket | 52×40 | default, `brake` |
| 3 | `warehouse` | start | painted sheet-metal depot, two roll-up doors (one per road), loading lamps, pallets | 80×200 (wide boards), 200×60 (narrow) | `day`, `night` (lamps lit) |
| 4 | `customer_house` | finish | small house, terracotta roof, door, window, mailbox at the gate | 60×56 | `waiting`, `received`; window lit at night by the renderer |
| 5 | `station_order` | order entry | kiosk with a screen on a short pedestal | 44×40 | `manual`, `automated` (screen lit, module fitted) |
| 6 | `station_payment` | payment check | booth with a window and a barrier | 44×40 | `manual` (arm down), `automated` (arm up, module fitted) |
| 7 | `station_approval` | approval | booth with a violet roof, a seated person behind the window, a diamond on the roof | 44×40 | `manual`, `person` (cable socket fitted); the person is always there |
| 8 | `station_courier` | courier booking | parcel scale with parcels | 44×40 | `manual`, `automated` |
| 9 | `station_notify` | customer email | post box on a post with a flag | 44×40 | `manual` (flag down), `automated` (flag up) |
| 10 | `worker` | manual work | person in amber overalls, clipboard | 12×22 | `clipboard` |
| 11 | `parcel` | the package | box with a tape line | 12×8 | one |
| 12 | `scenery_tree`, `scenery_lamp`, `scenery_bench`, `scenery_pallets`, `scenery_hedge` | breathing room | round tree; street lamp; park bench; two pallets with a parcel; a clump of three bushes | 30×34, 20×46, 30×14, 30×18, 26×12 | lamp: `off`, `on` |
| 13 | nameplate | brand | brass plate, two screw heads, blank face (text is live) | 260×40 | one (not wired yet: the widget is code) |
| 14 | blueprint roll | Process at rest | rolled Prussian-blue sheet, ply end caps, string | 48×200 | one (not wired yet) |
| 15 | receipt printer | Results at rest | small dark printer with a paper slot | 70×100 | one (not wired yet) |
| 16 | card drawer | Projects at rest | birch drawer front, brass pull, label frame | 180×68 | one (not wired yet) |
| 17 | portal | page corner and hatch | dog-eared paper corner; screwed hatch plate with four screws | 96×96; 140×56 | one each (not wired yet) |

Items 1–12 are drawn through `BenchArt` today: decode images (for example `ui.instantiateImageCodec` over an asset) into a `Map<String, ui.Image>` and override `benchArtProvider`. Items 13–17 are widgets; they would take an `Image.asset` in place of their painter, with the same semantics and hit area. Nothing in the simulation, geometry or tests depends on artwork.

## Transition regions (prepared, not used)

`shared/layout/transition_region.dart`: `TransitionRegion(id:, child:)` is a pass-through marker (no layer, no state, no registration); `TransitionRegion.locate(context)` walks the element tree and returns `{id: global Rect}`. Ids: `header`, `hero`, `content`, `footer`.

Marked in both experiences: Flutter `AppShell` (header = `AppNavbar`, content = page), `AppPage` (footer), `LandingPage` (hero); Automation `AutomationShell` (header = the Automation bar, content), `AutomationPageFrame` (footer) or, on `/automation`, the race keys (footer), `AutomationPage` (hero = the race). Only `/` and `/automation` have a hero.

## Requirements for the mechanical transition (Phase 4)

- Caller: the two switch controls replace `context.go` with a `SnapshotTransitionHost.run(effect: MechanicalEffect(...), reducedMotion: CrossfadeEffect(), change: () => context.go(...))`. Needs a way to reach the host (expose `of` beside `LocaleTransitionHost.of`).
- Per-region pieces: call `TransitionRegion.locate` in the capture frame and cut the single snapshot into those rects (cheapest), or add `RepaintBoundary`s inside the markers and capture each (sharper, more memory). Destination rects need a second `locate` after `change`, which means the host must let the effect read layout after the first post-change frame. That is the one host change to plan for.
- Ember colour and teal accent must be passed into the effect (effects have no `BuildContext`).
- Keep the language dust transition and the one-transition-at-a-time rule.

## Deferred decisions

- Whether the Automation playground and case studies get real routes or stay placeholders until built (they are placeholders, marked `soon`).
- A shared contact form inside the Automation shell (currently mailto + link to `/contact`).
- Automation type: shares Archivo Expanded / Plex. A distinct display face was considered and rejected to keep one identity.

## Language change on the bench (Phase 6C)

The bench's language key (`LanguageKey`, `bench_fixtures.dart`) calls `LocaleTransitionHost.switchLocale(locale, effect: MechanicalEffect(...))`; the Flutter `LanguageToggle` still gets the dust (the `effect` argument is optional). Lifecycle, capture, input blocking, reduced motion (crossfade) and the one-transition-at-a-time rule stay in `SnapshotTransitionHost`. Look: docs/DESIGN.md §12.11.

`lab/mechanical_transition.dart`:

| Part | What it does |
|---|---|
| `MechanicalPiece(id:, kind:, motion:)` | marks a widget piece (fixtures, desk tools, checkpoint and end signs, console keys, slates, clock). Pass-through: `Opacity(1)` until hidden. |
| `boardPieces` + `PieceBoard` | `RaceBoardPainter` records every prop it draws through `_art` (id `board:<art id>[#n]`, rect under the canvas transform) and skips the ones in `hiddenPieces`; `PieceBoard` marks the board's box so the rects can be made global. |
| `locatePieces()` | walks the element tree from the root (once per measurement, never per frame), skipping anything under `Offstage`, `Visibility(false)`, `IgnorePointer(ignoring)` or zero opacity. |
| `selectPieces()` / `pieceCount()` | the random, category-aware pick (pure, seeded in tests). |
| `MechanicalEffect` / `_MechanicalRun` | a `SnapshotEffect`: clones cut from the host's snapshot, one timeline (the host's controller) for every piece, `MechanicalTimings` for the numbers. |

Sequence: capture (host) → `start`: locate, select, hide the picked pieces → the host applies the locale → after the next frame, measure destinations (again on resize and ~60 ms before the return) → each piece lands, its real widget reappears under the clone (a post-frame update, never during paint) and the clone fades. `dispose` (end, or host torn down) un-hides every piece it hid. A piece whose destination disappears (the visitor left the page) fades where it is.

The pieces are the **painted** pieces, not the PNGs in `assets/automation/` (owner decision, 2026-12-01: the bench does not draw the PNG art yet). Categories follow the manifest (`PieceKind`).
