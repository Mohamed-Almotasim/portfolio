# Portfolio Benchmark Improvements Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Apply four focused, non-redesign benchmark improvements to the Flutter web portfolio (perceived load/bundle deferral, compact How I Work + pricing anchors, 4-beat Problem → Constraint → Solution → Result case studies, and a compact handoff/trust proof strip) with desktop + mobile screenshot verification after every stage and no commit to `main` until the user approves screenshots.

**Architecture:** Keep the existing drafting-sheet visual identity, 6-sheet `LandingPage` structure, `AppPage` native scrolling, and bottom-left `AutomationPortal` pure overlay untouched. Split heavy Automation Lab routes into a Dart `deferred as` chunk loaded on first fold interaction, defer below-the-fold font weights past first frame, evolve the existing `ProcessLine` / `CaseStudy` / `ClientReviews` components in-place (EN + AR), and capture desktop (`1280px`) + mobile (`390px`) screenshots after every stage using `test/tool/screenshots_test.dart`.

**Tech Stack:** Flutter Web 3.47.7, Dart 3.11+, Riverpod 3, GoRouter 18, `flutter_localizations` (EN/AR RTL), bundled `ArchivoExpanded` + `IBM Plex Sans` + `IBM Plex Mono`, GitHub Pages (`/portfolio/`).

**Spec:** User prompt (2026-12-18) — 4-stage benchmark improvements based on `/last30days` developer & Flutter freelancer portfolio research.

## Global Constraints

- **Benchmark, don't replace:** Do NOT redesign the visual identity (keep `#F4F1EA` / `#0E1A22` paper/ink palette, `#EB4700` / `#FF6A2B` accent, 1px rules, IBM Plex Sans/Mono + Archivo Expanded typography).
- **Fixed concept & exclusions:**
  - Technical Flutter side stays primary.
  - Automation Lab reachable ONLY via bottom-left folded corner (`AutomationPortal`: pure overlay, zero layout space, never in top nav or footer).
  - Automate toggles on **Dukkan** and **Attend** only; **Recall** has no toggle.
  - Projects stay **Dukkan / Attend / Recall** only (**Al-Risala** NOT in portfolio; Sudanese shop app NOT in portfolio).
- **Preserved links & assets:**
  - `web/CV.pdf` link still works on `/contact` (66,585 bytes, relative `CV.pdf`).
  - Footer Fiverr link unchanged: `https://www.fiverr.com/mohamedalmotasi`.
  - Email unchanged: `moalmotasim98@gmail.com`.
  - GitHub (`https://github.com/Mohamed-Almotasim`) and LinkedIn (`https://www.linkedin.com/in/mohamed-almotasim-salih-3a712b28a/`) unchanged.
- **Localization parity:** Every new or updated visible string must have matching English and Arabic (`ar` / RTL) copy with zero layout overflow at `1280px` and `390px` (including `1.3x` text scale).
- **Layout-structure gate:** Stop and ask before making any change that alters page layout structure (Section placement options for Stage 2 and Stage 4 are flagged for explicit user confirmation below).
- **Git & publish discipline:** Do NOT merge `master` wholesale. Do NOT commit or push to `main` until the user approves all stage screenshots. Preserve the user's unrelated working-tree changes unless explicitly asked otherwise.
- **Measured baseline (`build/web/main.dart.js`):**
  - Raw: **3,867,165 bytes (3,776.5 KB)**
  - Gzip: **1,131,633 bytes (1,105.1 KB)**

## Review Focus

1. **Deferred Automation Lab + `PageRollEffect` race:** Clicking the bottom-left folded corner before the deferred Lab JS chunk finishes loading must NOT roll away into a loading spinner or freeze the snapshot overlay — `loadAutomationLab()` must complete before `switchExperience()` captures the snapshot and runs `PageRollEffect`, and direct deep links to `/automation` or `/automation/contact` must still render via `DeferredPage`.
2. **Font deferral & Arabic toggle:** Removing `IBMPlexSans-SemiBold.ttf` from `<link rel="preload">` and deferring below-fold / Arabic weights past first frame must NOT cause missing glyphs ("tofu" boxes) when the user clicks the `'ع'` language toggle or scrolls immediately; tests using `preloadFonts()` (and `screenshots_test.dart`) must keep loading all fonts deterministically.
3. **Mobile overflow & 1.3× text scale (`390px`):** Adding pricing anchors to `ProcessLine`, a 4th numbered block (`Constraint`) to `CaseStudyPage`, and the handoff/trust proof strip to Sheet 04 must pass the existing `accessibility_test.dart` (`1.3x` text at `390px`), `navigation_layout_test.dart`, and `localization_test.dart` (EN + AR) with zero `RenderFlex` overflow.
4. **Folded corner zero-height invariant:** `navigation_layout_test.dart`'s `the folded corner reserves no page height on Flutter routes` and `Automation Lab is reached through the corner, not the menu` must continue passing without modification.
5. **Existing test & CI invariants:** CI runs `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, and `flutter test` (531 tests). Also verify `web/index.html` splash hides reliably on `flutter-first-frame` and remains zero-dependency pure HTML/CSS.

---

## Layout Structure Questions to Confirm Before Implementing

No stage redesigns the visual identity or changes the 6-sheet drawing-set layout, **provided** we confirm these two placement decisions upfront:

1. **Stage 2 ("How I Work" + pricing anchors):** Home already has Sheet `05 How I work` (`ProcessLine`). Proposed plan: update Sheet `05 How I work` in-place from the 4 generic steps (`Discover/Design/Build/Ship`) to your exact 3 steps (`Scope` / `Build` / `Handover`), add a compact ruled pricing/response/hosting footer strip directly inside `ProcessLine` (no new top-level section), and update `profile.responseTime` (`Replies within one business day`) + Contact page starting-price line to stay consistent. *Prefer Home Sheet 05 (recommended), or Contact page only?*
2. **Stage 4 (Handoff / maintainability proof strip + trust signals):** Proposed plan: place this as a compact ruled spec-sheet strip (matching `_Facts` / `_TitleBlock` mono cells) directly inside existing Home Sheet `04 What clients say` right above the Fiverr reviews (with the Ireland quote first), keeping Home at 6 numbered sheets with zero layout restructure. *Does placing it inside Sheet 04 work, or would you prefer it in Hero / About?*

---

## File Structure Map

| Stage | Files | Responsibility |
|---|---|---|
| **Stage 1** | `web/index.html` | Branded instant loading screen (name, headline `"Flutter apps that run themselves"`, CSS-only progress indicator), updated meta/OG/Twitter descriptions, drop unused `IBMPlexSans-SemiBold.ttf` preload (keep 4 above-the-fold fonts). |
| **Stage 1** | `lib/core/theme/app_typography.dart`, `lib/main.dart` | Split `preloadAboveFoldFonts()` (blocks first frame) vs `preloadDeferredFonts()` (runs right after first frame); keep `preloadFonts()` for tests. |
| **Stage 1** | `lib/features/automation/automation_lab_bundle.dart` (new), `lib/core/routing/app_router.dart`, `lib/features/automation/experience_portal.dart` | Defer `AutomationShell`, `AutomationPage`, `AutomationContactPage`, `AutomationNotFoundPage` via `deferred as automation_lab`; trigger `loadLibrary()` on first fold interaction before `switchExperience()` and via `DeferredPage` on direct `/automation*` URLs. |
| **Stage 1** | `test/navigation_layout_test.dart`, `test/automation_test.dart` | Verify fold remains pure overlay, zero layout space, not in nav, and deferred Lab loads cleanly on fold tap + direct route. |
| **Stage 2** | `lib/core/content/portfolio_content.dart`, `lib/core/content/portfolio_content_ar.dart` | Update `processSteps` (3 steps: Scope, Build, Handover), update `profile.responseTime` (`Replies within one business day`), add structured pricing/hosting anchor copy (EN + AR). |
| **Stage 2** | `lib/features/landing/widgets/home_sections.dart`, `lib/features/contact/contact_page.dart`, `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb` | Render compact ruled pricing + response + hosting-not-included footer inside `ProcessLine` (EN + AR) and align Contact starting-price line. |
| **Stage 2** | `test/content_test.dart`, `test/localization_test.dart` | Verify 3 process steps, `$100` / `$150` / `+$150`, hosting disclaimer, and response copy render without overflow in EN + AR at `1280px` & `390px`. |
| **Stage 3** | `lib/core/content/case_study.dart`, `lib/core/content/portfolio_content.dart`, `lib/core/content/portfolio_content_ar.dart` | Add `constraint` field to `CaseStudy`; restructure **Dukkan**, **Attend**, and **Recall** into 4 beats (`Problem → Constraint → Solution → Result`) with concrete engineering details (Sembast offline transactional outbox + audited stock log; GPS 30m + accuracy clamping + dual high-accuracy anti-spoofing check; pure-Dart SM-2 behind `Clock` with table-driven interval tests). Leave Automate toggle content untouched. |
| **Stage 3** | `lib/features/work/case_study_page.dart`, `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb` | Render 4 numbered `_NumberedBlock`s (`01 Problem`, `02 Constraint`, `03 Solution`, `04 Result`) with localized labels. |
| **Stage 3** | `test/work_test.dart`, `test/content_test.dart` | Verify all 4 beats render for Dukkan, Attend, and Recall in EN + AR and Automate toggle presence remains Dukkan + Attend only (Recall none). |
| **Stage 4** | `lib/core/content/portfolio_content.dart`, `lib/core/content/portfolio_content_ar.dart` | Define compact handoff/maintainability proof items (clean architecture, conservative plugins, automated tests, documented code, full source ownership, Play deployment — 5 client apps published) and trust signals (Fiverr 5.0 / 9 reviews, Google Play Store Listing Certificate 96% Dec 2026, Ireland Fiverr quote). |
| **Stage 4** | `lib/features/landing/widgets/client_reviews.dart`, `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb` | Render compact ruled handoff/trust proof strip inside Sheet 04 matching existing mono rule-cell aesthetic, preserving Ireland quote attribution. |
| **Stage 4** | `test/content_test.dart`, `test/accessibility_test.dart`, `test/localization_test.dart` | Verify proof strip copy, trust metrics, CV.pdf + Fiverr + email invariants, and `390px` `1.3x` text accessibility. |

---

### Stage 1: Friction / Perceived Load

**Files:**
- Modify: `web/index.html`
- Modify: `lib/core/theme/app_typography.dart`
- Modify: `lib/main.dart`
- Create: `lib/features/automation/automation_lab_bundle.dart`
- Modify: `lib/core/routing/app_router.dart`
- Modify: `lib/features/automation/experience_portal.dart`
- Test: `test/automation_test.dart`, `test/navigation_layout_test.dart`

**Interfaces:**
- Produces: `Future<void> preloadAboveFoldFonts()` and `Future<void> preloadDeferredFonts()` in `lib/core/theme/app_typography.dart` (keeping `preloadFonts()` intact for tests).
- Produces: `Future<void> loadAutomationLab()` in `lib/core/routing/app_router.dart` (or dedicated loader helper) consumed by `AutomationPortal` in `lib/features/automation/experience_portal.dart` before `switchExperience()`.

- [ ] **Step 1: Write failing tests for Stage 1 invariants**
  - Add widget/unit tests checking:
    1. `web/index.html` contains `"Flutter apps that run themselves"`, exact updated meta/OG/Twitter description, a CSS-only progress indicator in `#splash`, zero external `<link>`/`<script>` splash assets, and 4 preloaded font files (no `IBMPlexSans-SemiBold.ttf` preload).
    2. Navigating via `AutomationPortal` fold tap loads the deferred Automation Lab and reaches `/automation` with zero layout space reserved on `/`.
    3. Direct navigation to `/automation` and `/automation/contact` loads the deferred Automation Lab cleanly.
- [ ] **Step 2: Run targeted tests to verify new assertions fail**
  - Run: `flutter test test/navigation_layout_test.dart test/automation_test.dart`
  - Expected: FAIL on new `index.html` / deferred-loader assertions.
- [ ] **Step 3: Update `web/index.html`**
  - Replace `#splash` markup/CSS with a pure HTML/CSS branded loading screen: monogram `MA`, name `Mohamed Almotasim Salih`, headline `Flutter apps that run themselves`, and a lightweight CSS-only progress bar (`@keyframes` transform, respects `prefers-reduced-motion: reduce`, light + dark `prefers-color-scheme`), removed cleanly on `flutter-first-frame`.
  - Update `<meta name="description">`, `<meta property="og:description">`, and `<meta name="twitter:description">` to the exact copy:
    `Flutter developer building apps with automation wired in — order alerts, daily reports, follow-ups that happen on their own. Google Play Store Listing Certificate. Case studies: Dukkan, Attend, Recall.`
  - Remove `<link rel="preload" href="assets/assets/google_fonts/IBMPlexSans-SemiBold.ttf" as="fetch" crossorigin>` (unused above the fold; keep `IBMPlexSans-Regular`, `IBMPlexMono-Regular`, `IBMPlexMono-Medium`, `ArchivoExpanded-SemiBold`).
- [ ] **Step 4: Split above-the-fold vs deferred font loading**
  - In `lib/core/theme/app_typography.dart`: add `preloadAboveFoldFonts()` (loads `IBMPlexSans` w400, `IBMPlexMono` w400/w500, `ArchivoExpanded-SemiBold`, and `IBMPlexSansArabic` w600 for the navbar `'ع'` glyph) and `preloadDeferredFonts()` (loads `IBMPlexSans` w600 and `IBMPlexSansArabic` w400/w500).
  - In `lib/main.dart`: await `preloadAboveFoldFonts()` before `binding.allowFirstFrame()`, then fire `preloadDeferredFonts().ignore()` immediately after first frame.
- [ ] **Step 5: Defer Automation Lab library**
  - Create `lib/features/automation/automation_lab_bundle.dart` re-exporting `AutomationShell`, `AutomationPage`, `AutomationContactPage`, and `AutomationNotFoundPage`.
  - In `lib/core/routing/app_router.dart`: import `automation_lab_bundle.dart deferred as automation_lab`; wrap `/automation` shell & routes + `/automation/*` error builder in `DeferredPage(load: loadAutomationLab, builder: ...)`.
  - In `lib/features/automation/experience_portal.dart`: invoke `loadAutomationLab()` on fold press (awaited before `switchExperience()` so `PageRollEffect` never reveals a loading spinner; optional hover prewarm). Keep `AutomationPortal` pure overlay, zero layout space, bottom-left only.
- [ ] **Step 6: Verify scroll physics & mobile CTA reachability**
  - Confirm zero scroll hijacking or smooth-scroll overrides in `lib/` & `web/` (`AppPage` uses standard `SingleChildScrollView`), and confirm `Hire me` CTA is pinned in the mobile navbar + `Start a project` is above the fold in `HeroSection`.
- [ ] **Step 7: Run tests, build web, measure bundle delta, and capture Stage 1 screenshots**
  - Run: `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, `flutter test`, `flutter build web --release --base-href "/portfolio/"`.
  - Measure `build/web/main.dart.js` raw + gzip bytes vs baseline (`1,131,633` B gzip) and inspect generated deferred `main.dart.js_*.part.js` chunks.
  - Capture desktop (`1280px`) + mobile (`390px`) screenshots of `/` and `/automation` (plus live/HTML splash preview) via `test/tool/screenshots_test.dart`, inspect them, and **pause for user approval before Stage 2**.

---

### Stage 2: Process / Pricing / How I Work

**Files:**
- Modify: `lib/core/content/portfolio_content.dart`
- Modify: `lib/core/content/portfolio_content_ar.dart`
- Modify: `lib/features/landing/widgets/home_sections.dart`
- Modify: `lib/features/contact/contact_page.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb` (+ `flutter gen-l10n`)
- Test: `test/content_test.dart`, `test/contact_test.dart`, `test/localization_test.dart`

**Interfaces:**
- Produces: updated 3-step `processSteps` (EN/AR) and `pricingAnchors` model/list (or localized getters) consumed by `ProcessLine` in `lib/features/landing/widgets/home_sections.dart`.

- [ ] **Step 1: Write failing tests for Stage 2 copy & layout**
  - Assert `processSteps.length == 3` covering: (1) short call to scope before any offer, (2) milestone-based build with demos and feedback within 48 hours, (3) testing, store publishing on client's accounts, and documented source handover.
  - Assert pricing anchors (`$100`, `$150`, `+$150`), plain hosting-not-included statement, and `Replies within one business day` render in both EN and AR without overflow at `1280px` and `390px`.
- [ ] **Step 2: Run tests to verify failure**
  - Run: `flutter test test/content_test.dart test/contact_test.dart`
  - Expected: FAIL (`processSteps` currently has 4 steps and no pricing anchors).
- [ ] **Step 3: Update content and localizations (EN + AR)**
  - Replace `processSteps` (EN & AR) with the 3 concrete steps:
    1. **Scope** — Short call to scope requirements, timeline, and deliverables before any offer.
    2. **Build** — Milestone-based build with working demos; feedback incorporated within 48 hours.
    3. **Handover** — Testing, Google Play publishing on your own accounts, and documented source handover.
  - Update `profile.responseTime` to `'Replies within one business day'` (AR: `'الرد خلال يوم عمل واحد'`).
  - Add compact pricing anchors (EN + AR):
    - Small app: from `$100`
    - Custom app: from `$150`
    - Automation / AI add-on: `+$150`
    - Plain note: `Hosting not included.` + `Replies within one business day.`
- [ ] **Step 4: Render compact ruled pricing/response strip inside `ProcessLine` (and align Contact starting-price copy)**
  - Match existing 1px rule / mono label styling (`deco.rule`, `text.labelSmall` / `text.labelLarge`) — zero new cards, zero layout restructure.
- [ ] **Step 5: Verify Stage 2 with tests & desktop + mobile screenshots**
  - Run `flutter gen-l10n`, `dart format`, `flutter analyze`, `flutter test`.
  - Capture `1280px` + `390px` screenshots of `/` (How I Work section) and `/contact`, inspect them, and **pause for user approval before Stage 3**.

---

### Stage 3: Case Studies — Problem → Constraint → Solution → Result

**Files:**
- Modify: `lib/core/content/case_study.dart`
- Modify: `lib/core/content/portfolio_content.dart`
- Modify: `lib/core/content/portfolio_content_ar.dart`
- Modify: `lib/features/work/case_study_page.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb` (+ `flutter gen-l10n`)
- Test: `test/work_test.dart`, `test/content_test.dart`, `test/bench_test.dart`

**Interfaces:**
- Produces: `CaseStudy.constraint` (`final String constraint`) rendered as numbered block `02` (`l10n.csConstraint` -> `"Constraint"` / `"القيد"`) between `01 Problem` and `03 Solution` (`l10n.csSolution` -> `"Solution"` / `"الحل"`), followed by `04 Result`.

- [ ] **Step 1: Write failing tests for 4-beat case studies & Automate toggle invariants**
  - Assert every `CaseStudy` in EN and AR has non-empty `problem`, `constraint`, `solution`, `result`.
  - Assert `/work/dukkan`, `/work/attend`, and `/work/recall` render all 4 headings (`Problem`, `Constraint`, `Solution`, `Result` and Arabic equivalents) and concrete engineering terms:
    - Dukkan: Sembast offline-first local storage choice & why, atomic stock decrement + audited stock movement / transactional outbox.
    - Attend: 30 m classroom GPS check + accuracy tolerance clamping + high-accuracy re-check anti-spoofing/edge-case handling.
    - Recall: pure-Dart SM-2 spaced-repetition scheduler behind a `Clock` interface with table-driven interval tests.
  - Assert Automate toggles remain on **Dukkan** and **Attend** only (none on **Recall**), and Al-Risala / Sudanese shop app remain absent.
- [ ] **Step 2: Run tests to verify failure**
  - Run: `flutter test test/work_test.dart test/content_test.dart`
  - Expected: FAIL (`CaseStudy.constraint` not defined).
- [ ] **Step 3: Add `constraint` to `CaseStudy` and restructure EN + AR copy**
  - Add `required this.constraint` to `CaseStudy` in `lib/core/content/case_study.dart` (and update any test fixtures constructing `CaseStudy`).
  - Restructure **Dukkan**, **Attend**, and **Recall** in `portfolio_content.dart` and `portfolio_content_ar.dart` cleanly into the four beats without changing project order, slugs, links, media, or Automate toggle content.
  - Update `CaseStudyPage` (`lib/features/work/case_study_page.dart:39-51`) to render 4 `_NumberedBlock`s: `Problem`, `Constraint`, `Solution`, `Result`.
- [ ] **Step 4: Verify Stage 3 with tests & desktop + mobile screenshots**
  - Run `flutter gen-l10n`, `dart format`, `flutter analyze`, `flutter test`.
  - Capture `1280px` + `390px` screenshots of `/work/dukkan`, `/work/attend`, and `/work/recall`, inspect them, and **pause for user approval before Stage 4**.

---

### Stage 4: Handoff / Maintainability Proof Strip & Final Verification

**Files:**
- Modify: `lib/core/content/portfolio_content.dart`
- Modify: `lib/core/content/portfolio_content_ar.dart`
- Modify: `lib/features/landing/widgets/client_reviews.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_ar.arb` (+ `flutter gen-l10n`)
- Test: `test/content_test.dart`, `test/accessibility_test.dart`, `test/localization_test.dart`

**Interfaces:**
- Produces: `handoffGuarantees` and `trustSignals` data (EN + AR) rendered by a compact `_HandoffProofStrip` widget at the top of `ClientReviews` (Sheet `04`), matching `_Facts` / `_TitleBlock` 1px rule cells.

- [ ] **Step 1: Write failing tests for handoff proof strip, trust signals, and preserved link invariants**
  - Assert the proof strip renders all 6 handoff guarantees (clean architecture, conservative plugin choices, automated tests, documented code, full source ownership, Google Play deployment — 5 client apps published), Fiverr `5.0` from `9` reviews, Google Play Store Listing Certificate (`96%`, `Dec 2026`), and the verbatim Ireland quote (`"Brilliant seller, app is perfectly as I described and the seller understood my idea."`).
  - Re-assert `CV.pdf`, `https://www.fiverr.com/mohamedalmotasi`, `moalmotasim98@gmail.com`, and folded-corner zero-layout-space invariants.
- [ ] **Step 2: Run tests to verify failure**
  - Run: `flutter test test/content_test.dart`
  - Expected: FAIL on missing proof strip / certificate percentage copy.
- [ ] **Step 3: Implement compact handoff/maintainability proof strip (EN + AR)**
  - Add EN + AR copy for the 6 handoff points + trust metrics (Fiverr `5.0 / 9 reviews`, `Google Play Store Listing Certificate — 96%, Dec 2026`, `5 client apps published`).
  - Render as a compact ruled mono grid directly inside `ClientReviews` above the client quotes (with the Ireland Fiverr review first). Keep the exact drafting-sheet visual language.
- [ ] **Step 4: Run full verification suite & final screenshot pack**
  - Run: `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, full `flutter test`, `flutter build web --release --base-href "/portfolio/"`.
  - Report final `main.dart.js` raw + gzip bytes vs baseline (`3,867,165` B raw / `1,131,633` B gzip) and deferred chunk sizes.
  - Capture final desktop (`1280px`) + mobile (`390px`) screenshots of:
    - `/` (Home, showing hero, fold overlay, How I Work + pricing, Handoff/Trust proof strip)
    - `/work/dukkan`, `/work/attend`, `/work/recall`
    - `/contact` (including Download CV button)
    - `/automation` (Lab fold destination)
  - Present all screenshots + bundle comparison to the user and **wait for explicit approval before committing or pushing to `main`**.
