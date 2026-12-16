# Automation Lab assets

Provisional art for the Model-Maker's Bench, cut from four generated sheets.

- `assets/automation/source/1-4.png`: the original sheets, untouched (not bundled).
- `assets/automation/<category>/<id>.png`: one transparent PNG per object (bundled, listed per folder in `pubspec.yaml`).
- `assets/automation/manifest.json`: id, path, source sheet, crop rectangle, sizes, method, limitations, intended use. Sizes are informational only: Flutter decides the rendered size.
- `assets/automation/previews/`: `sheetN_preview.png` (source + its extracts on a checkerboard) and `contact_sheet.png` (everything by category). For review only, not bundled.

## Regenerating

```bash
python docs/tools/extract_automation_assets.py extract   # needs Pillow, numpy, scipy (dev machine only)
```

To replace one asset, either drop a new PNG at the same path (keep the id) or edit its entry in `SPECS` in the script and rerun. Every output is rewritten from the sources, so manual edits to extracted PNGs are lost on rerun.

## What each sheet needed

| Sheet | Background found | Technique |
|---|---|---|
| 1 vehicles, characters | Opaque RGB with a **fake checkerboard** baked in (not transparent) | Mask from saturation/darkness, enclosed checker holes removed, 1px erode + feather; contact shadows rebuilt as soft dark alpha |
| 2 town | Genuine alpha | Alpha kept as is |
| 3 stations | Genuine alpha, junk RGB under alpha 0, faint glow (alpha 1-15) | Alpha kept; RGB under alpha 0 zeroed; glow beyond the crop dropped |
| 4 workbench | Opaque white with soft shadows and lamp glow | Solid core opaque; colour-to-alpha from white outside it, so shadows and glow become real translucency |

## Known limitations

- `van_*_moving`, `van_*_braking`: speed lines and dust were semi-transparent over the checkerboard and keep grey speckle. Use the plain vans with Flutter-drawn motion, or regenerate these on real alpha.
- Sheet 1 vans: the ground shadow is a thin rough dark line. Fine at small sizes; Flutter can draw a cleaner shadow.
- `beacon_amber` / `beacon_blue`: shared a shadow on the sheet, split by a straight cut.
- `customer_house` includes its tree and mailbox (one diorama base).
- `blueprint_roll` keeps its lower brass clip attached.
- `receipt_printer`: near-white paper on a white sheet, cut with a local low threshold. Check the serrated top edge on light backgrounds.
- Tiny items (`signal_icon`, `paper_clips`, `bolts_scatter`) are under about 100px.

## Consistency notes (for the refinement pass)

- Sheets 1-3 are glossy toy-like 3D renders lit from top-left; sheet 4 is a matte, painterly illustration. Sheet 4 is the closest to the intended matte wood / brass / sage direction. Sheets 1-3 are more saturated (primary yellow/blue) than the teal/amber palette.
- Camera: sheets 2-3 are three-quarter isometric dioramas on bases; sheet 1 vans are pure side/front/rear views; sheet 4 is a high three-quarter top-down. Mixing side-view vans with isometric buildings will need a deliberate layout choice (or regenerated vans).
- Scale differs between sheets (sheet 2 buildings are small relative to sheet 1 vans). Size everything in Flutter, not from the PNG pixels.
- Duplicates across sheets (cones, hand trucks, pallets, boxes, mailboxes) differ in style. Pick one family per scene.
- No recolouring, filtering or redrawing was applied.
