"""Extract the Automation Lab assets from the four generated sheets.

Usage (needs Pillow, numpy, scipy; not an app dependency):
    python docs/tools/extract_automation_assets.py cutouts   # sheet-wide alpha + component list
    python docs/tools/extract_automation_assets.py extract   # crops, manifest, previews

The source sheets in assets/automation/source/ are read only. Each sheet has a
different background, so each gets its own alpha strategy (see docs/automation_assets.md).
"""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[2]
AUTO = ROOT / "assets" / "automation"
SRC = AUTO / "source"
SCRATCH = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "build" / "automation_assets"

SHEETS = {
    "1.png": "Vehicles and delivery characters",
    "2.png": "Delivery town environment, buildings and scenery",
    "3.png": "Workflow stations and logistics props",
    "4.png": "Laboratory workbench props and interface objects",
}


def load(name):
    return np.asarray(Image.open(SRC / name).convert("RGBA")).astype(np.float32)


def disk(r):
    y, x = np.ogrid[-r : r + 1, -r : r + 1]
    return x * x + y * y <= r * r


def solid_core(rgb, dark_t, sat_t, neutral_shadow=False):
    """Opaque object pixels: clearly darker than the light background, or clearly coloured.

    neutral_shadow: grey pixels (low saturation) only count when very dark, so soft
    grey drop shadows stay out of the core and become alpha instead.
    """
    darkness = 255 - rgb.min(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    dark = (darkness > dark_t) & (sat > 14) | (darkness > 110) if neutral_shadow else darkness > dark_t
    core = dark | (sat > sat_t)
    core = ndi.binary_closing(core, disk(2))
    return ndi.binary_fill_holes(core)


def drop_checker_holes(filled, closed, rgb):
    """Undo hole-filling where the enclosed hole is just checkerboard (between legs, under vans)."""
    lum = rgb.mean(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)
    lab, n = ndi.label(filled & ~closed)
    for i, sl in enumerate(ndi.find_objects(lab), 1):
        m = lab[sl] == i
        if m.sum() > 30 and sat[sl][m].mean() < 12 and lum[sl][m].mean() > 222 and lum[sl][m].std() > 6:
            filled[sl][m] = False
    return filled


def cut_sheet1(px, soft_shadow=True):
    # Opaque RGB with a baked fake checkerboard (~222/~253 neutral greys); no alpha to recover.
    # solid: clearly coloured or dark pixels (+ enclosed holes that are not checker).
    # shadow: neutral, lighter pixels hugging the object (contact shadows) -> turned into
    #   a smoothed semi-transparent shadow (colour-to-alpha against the checker's mean grey)
    #   so the checker pattern does not survive inside them.
    rgb = px[..., :3]
    darkness = 255 - rgb.min(axis=2)
    sat = rgb.max(axis=2) - rgb.min(axis=2)

    def region(dark_t, sat_t):
        closed = ndi.binary_closing((darkness > dark_t) | (sat > sat_t), disk(2))
        return drop_checker_holes(ndi.binary_fill_holes(closed), closed, rgb)

    loose = region(48, 26)
    solid = region(110, 26) if soft_shadow else loose
    alpha = ndi.gaussian_filter(ndi.binary_erosion(solid, disk(1)).astype(np.float32), 0.8)
    out = rgb.copy()
    if soft_shadow:
        shadow = loose & ~solid
        lum = ndi.gaussian_filter(rgb.mean(axis=2), 1.5)
        sa = np.clip((236 - lum) / 236 * 1.4, 0, 0.85) * ndi.gaussian_filter(shadow.astype(np.float32), 1.0)
        take = sa > alpha
        out[take] = np.array([40, 34, 32])  # warm near-black, matches the sheet's contact shadows
        alpha = np.maximum(alpha, sa)
    alpha[alpha < 0.04] = 0
    return np.dstack([out, alpha * 255])


def cut_sheet4(px):
    # Opaque white with baked soft shadows and a lamp glow. Inside the solid core the
    # object stays opaque; outside it, "colour to alpha" against white turns shadows
    # and glow into genuine semi-transparent pixels and decontaminates edges.
    rgb = px[..., :3]
    core = solid_core(rgb, dark_t=50, sat_t=60, neutral_shadow=True)
    # Bare steel props are light grey themselves: keep the plain threshold there.
    for x0, y0, x1, y1 in STEEL_BOXES:
        core[y0:y1, x0:x1] |= solid_core(rgb[y0:y1, x0:x1], dark_t=50, sat_t=60)
    # The receipt is near-white paper on a white sheet: use a far lower threshold there.
    x0, y0, x1, y1 = RECEIPT_BOX
    core[y0:y1, x0:x1] |= solid_core(rgb[y0:y1, x0:x1], dark_t=14, sat_t=60)
    a = ((255 - rgb) / 255).max(axis=2)
    a = np.clip((a - 0.02) / 0.98, 0, 1)  # drop near-white JPEG noise
    a[core] = 1
    safe = np.maximum(a, 1e-6)[..., None]
    out = np.where(core[..., None], rgb, np.clip((rgb - (1 - a[..., None]) * 255) / safe, 0, 255))
    return np.dstack([out, a * 255])


def cut_alpha(px):
    # Genuine alpha already: keep it. Zero RGB under alpha 0 (invisible junk on sheet 3).
    px = px.copy()
    px[px[..., 3] == 0, :3] = 0
    return px


RECEIPT_BOX = (840, 30, 975, 165)
# pen, ruler, paper clips, bolts on sheet 4
STEEL_BOXES = [(926, 420, 1082, 522), (1244, 439, 1320, 492), (1040, 594, 1120, 722)]

CUTTERS = {"1.png": cut_sheet1, "2.png": cut_alpha, "3.png": cut_alpha, "4.png": cut_sheet4}

# Background of each sheet as found on inspection (recorded in the manifest).
BACKGROUNDS = {
    "1.png": "Opaque RGB. Fake checkerboard baked in (neutral ~222/~253 greys, ~12px squares) plus faint ghost strokes. Not transparent.",
    "2.png": "Genuine RGBA alpha. RGB under alpha 0 is black; low-alpha edge pixels carry saturated colour (invisible once composited).",
    "3.png": "Genuine RGBA alpha. Junk dark gradient RGB under alpha 0; faint coloured glow at alpha 1-15 around objects.",
    "4.png": "Opaque white (sRGB). Soft grey drop shadows and a warm lamp glow baked into the white.",
}

# id, category, sheet, select boxes (x0, y0, x1, y1) in sheet pixels, usage, limitations, options.
# An asset keeps the solid components whose centroid falls in a select box (plus their soft
# edges/shadows); "split" crops the box as-is when two objects share one component.
SPECS = [
    # sheet 1: vehicles, characters, logistics, accessories
    ("van_manual", "vehicles", "1.png", [(65, 36, 587, 322)], "Manual-flow delivery van, side view (amber).", "", {}),
    ("van_automated", "vehicles", "1.png", [(595, 36, 1120, 323)], "Automated-flow delivery van, side view (blue).", "", {}),
    ("van_manual_compact", "vehicles", "1.png", [(1153, 93, 1449, 261)], "Shorter manual van, side view; distant/small placements.", "", {}),
    ("van_automated_compact", "vehicles", "1.png", [(1475, 100, 1748, 262)], "Shorter automated van, side view.", "", {}),
    ("van_manual_moving", "vehicles", "1.png", [(21, 354, 406, 518)], "Manual van with speed lines and dust (driving).",
     "Speed lines and dust were semi-transparent over the fake checkerboard: they are kept as opaque-ish streaks with some grey speckle. Prefer van_manual + Flutter-drawn motion, or regenerate on true alpha.", {}),
    ("van_automated_moving", "vehicles", "1.png", [(436, 355, 806, 517)], "Automated van with speed lines and dust (driving).",
     "Same as van_manual_moving: blur/dust effects could not be separated cleanly from the checkerboard.", {}),
    ("van_manual_braking", "vehicles", "1.png", [(829, 364, 1099, 516)], "Manual van braking, with alert marks and dust puff.",
     "Dust puff at the rear keeps some checker speckle.", {}),
    ("van_automated_braking", "vehicles", "1.png", [(1107, 364, 1391, 512)], "Automated van braking, with alert marks and dust puff.",
     "Dust puff at the rear keeps some checker speckle.", {}),
    ("van_manual_front", "vehicles", "1.png", [(1421, 338, 1579, 520)], "Manual van, front view (headlights on).", "", {}),
    ("van_manual_rear", "vehicles", "1.png", [(1589, 344, 1745, 518)], "Manual van, rear view (tail lights on).", "", {}),
    ("worker_manual", "characters", "1.png", [(41, 538, 192, 844)], "Courier with clipboard (manual flow).", "", {}),
    ("worker_automated", "characters", "1.png", [(214, 542, 357, 842)], "Courier with tablet (automated flow).", "", {}),
    ("box_large", "logistics", "1.png", [(411, 584, 580, 755)], "Large cardboard parcel.", "", {}),
    ("box_medium", "logistics", "1.png", [(589, 620, 726, 752)], "Medium cardboard parcel.", "", {}),
    ("box_small", "logistics", "1.png", [(736, 638, 855, 750)], "Small cardboard parcel.", "", {}),
    ("box_square", "logistics", "1.png", [(914, 702, 1068, 832)], "Square cardboard parcel, front-on.", "", {}),
    ("parcel_mailer", "logistics", "1.png", [(654, 760, 845, 855)], "Padded yellow mailer envelope.", "", {}),
    ("hand_truck_loaded", "logistics", "1.png", [(1150, 680, 1329, 843)], "Yellow hand truck with a parcel.", "", {}),
    ("pallet_loaded", "logistics", "1.png", [(1309, 622, 1531, 805)], "Wooden pallet stacked with parcels.", "", {}),
    ("beacon_amber", "accessories", "1.png", [(926, 598, 1012, 684)], "Amber rotating beacon (manual / warning state).",
     "Touched the blue beacon through a shared shadow; split by a straight cut.", {"split": True}),
    ("beacon_blue", "accessories", "1.png", [(1012, 598, 1116, 684)], "Blue rotating beacon (automated state).",
     "Touched the amber beacon through a shared shadow; split by a straight cut.", {"split": True}),
    ("signal_icon", "accessories", "1.png", [(1145, 618, 1195, 678)], "Small wireless-signal glyph (sits above the hand truck on the sheet).",
     "Tiny (about 50px); best redrawn as an icon if used large.", {}),
    ("traffic_cone", "accessories", "1.png", [(1527, 645, 1642, 804)], "Traffic cone.", "", {}),
    ("finish_flag", "accessories", "1.png", [(1630, 608, 1745, 805)], "Chequered finish flag on a pole.", "", {}),
    # sheet 2: town
    ("warehouse", "buildings", "2.png", [(12, 24, 874, 389)], "Distribution warehouse with loading bay and forklift (route start).", "", {}),
    ("customer_house", "buildings", "2.png", [(874, 34, 1382, 395)], "Customer house with garden, tree and mailbox (route end).",
     "Tree and mailbox are part of the same diorama base and cannot be separated.", {}),
    ("gatehouse", "buildings", "2.png", [(1388, 144, 1654, 371)], "Gatehouse with beacon and lifting barrier.", "", {}),
    ("checkpoint_booth", "buildings", "2.png", [(3, 426, 313, 638)], "Town checkpoint booth with card reader and barrier (payment stop).", "", {}),
    ("approval_office", "buildings", "2.png", [(308, 426, 537, 641)], "Town booth with a person sign (approval stop).", "", {}),
    ("post_kiosk", "buildings", "2.png", [(556, 415, 811, 649)], "Town post kiosk with envelope sign and parcel counter (courier stop).", "", {}),
    ("mailbox_post", "scenery", "2.png", [(825, 481, 936, 638)], "Red post mailbox on a grass tile.", "", {}),
    ("street_lamp", "scenery", "2.png", [(950, 402, 1076, 637)], "Street lamp (lit) on a grass tile.", "", {}),
    ("bench", "scenery", "2.png", [(1063, 517, 1258, 650)], "Park bench on a paved tile.", "", {}),
    ("hedge", "scenery", "2.png", [(1265, 533, 1480, 655)], "Box hedge on a kerb.", "", {}),
    ("tree_large", "scenery", "2.png", [(1447, 401, 1666, 679)], "Large round tree on a grass tile.", "", {}),
    ("tree_pine", "scenery", "2.png", [(20, 643, 193, 915)], "Pine tree on a grass tile.", "", {}),
    ("tree_round", "scenery", "2.png", [(207, 659, 409, 913)], "Round tree on a grass tile.", "", {}),
    ("pallet_stack", "logistics", "2.png", [(410, 742, 600, 902)], "Stack of empty pallets.", "", {}),
    ("crate_wooden", "logistics", "2.png", [(604, 762, 787, 904)], "Wooden shipping crate.", "", {}),
    ("wire_cage", "logistics", "2.png", [(796, 753, 972, 897)], "Wire mesh cage with parcels.", "", {}),
    ("hand_truck_town", "logistics", "2.png", [(972, 720, 1142, 899)], "Blue hand truck with a parcel, on a ground tile.", "", {}),
    ("road_barricade", "scenery", "2.png", [(1157, 739, 1402, 905)], "Road barricade with two warning lights.", "", {}),
    ("traffic_cone_town", "scenery", "2.png", [(1419, 757, 1536, 899)], "Traffic cone (town style).", "", {}),
    ("signpost", "scenery", "2.png", [(1544, 709, 1646, 898)], "Direction signpost.", "", {}),
    # sheet 3: workflow stations
    ("order_kiosk", "stations", "3.png", [(15, 52, 284, 500)], "Order kiosk with cart screen and beacon (step 1: order).", "", {}),
    ("payment_barrier", "stations", "3.png", [(284, 176, 641, 497)], "Payment barrier pillar with card reader, arm closed (step 2: payment).", "", {}),
    ("approval_booth", "stations", "3.png", [(626, 46, 930, 506)], "Approval booth with operator and check mark (step 3: approval).", "", {}),
    ("courier_station", "stations", "3.png", [(946, 103, 1244, 516)], "Courier dispatch station with truck screen (step 4: courier).", "", {}),
    ("delivery_mailbox", "stations", "3.png", [(1248, 135, 1518, 520)], "Mailbox on a garden tile (step 5: delivered).", "", {}),
    ("status_plate_order", "stations", "3.png", [(48, 541, 209, 622)], "Status plate: cart icon, yellow indicator.", "", {}),
    ("status_plate_approved", "stations", "3.png", [(49, 626, 210, 702)], "Status plate: check mark, green indicator.", "", {}),
    ("status_plate_approval", "stations", "3.png", [(49, 704, 210, 781)], "Status plate: person icon, purple indicator.", "", {}),
    ("status_plate_courier", "stations", "3.png", [(49, 780, 210, 858)], "Status plate: truck icon, blue indicator.", "", {}),
    ("status_plate_delivered", "stations", "3.png", [(50, 862, 210, 939)], "Status plate: envelope icon, amber indicator.", "", {}),
    ("barrier_arm_closed", "stations", "3.png", [(252, 561, 700, 683)], "Barrier arm on its post, closed (horizontal).", "", {}),
    ("barrier_arm_open", "stations", "3.png", [(253, 692, 621, 911)], "Barrier arm on its post, raised.", "", {}),
    ("payment_pillar", "stations", "3.png", [(681, 579, 848, 922)], "Payment pillar with amber light, no arm (pairs with barrier_arm_*).", "", {}),
    ("crate_labeled", "logistics", "3.png", [(879, 579, 1064, 734)], "Wooden crate with label.", "", {}),
    ("parcel_small", "logistics", "3.png", [(898, 744, 1014, 824)], "Small cardboard parcel.", "", {}),
    ("pallet", "logistics", "3.png", [(870, 830, 1077, 923)], "Empty wooden pallet.", "", {}),
    ("roll_cage", "logistics", "3.png", [(1112, 579, 1331, 900)], "Roll cage trolley with a parcel.", "", {}),
    ("hand_truck_station", "logistics", "3.png", [(1345, 623, 1517, 893)], "Blue hand truck with a parcel (station style).", "", {}),
    # sheet 4: workbench
    ("blueprint_roll", "workbench", "4.png", [(37, 165, 679, 372)], "Unrolled blueprint with a brass clip (project sheet).",
     "The lower-right brass clip is part of the blueprint and stays attached.", {}),
    ("binder_clip", "workbench", "4.png", [(466, 29, 633, 161)], "Loose brass binder clip.", "", {}),
    ("receipt_printer", "workbench", "4.png", [(749, 33, 1039, 321)], "Receipt printer printing a chart receipt.",
     "Receipt paper is near-white on a white sheet; extracted with a local low threshold. Check its serrated top edge on dark backgrounds.", {}),
    ("project_drawer", "workbench", "4.png", [(1055, 30, 1361, 320)], "Wooden card-catalogue drawer with file cards (project index).", "", {}),
    ("contact_tag", "workbench", "4.png", [(36, 337, 248, 560)], "Brass name tag with leather strap (contact).", "", {}),
    ("lamp_pull_chain", "workbench", "4.png", [(328, 409, 415, 704)], "Brass ball-chain pull switch (theme toggle).", "", {}),
    ("page_corner_portal", "workbench", "4.png", [(453, 382, 824, 727)], "Book with a curling page revealing a mechanism (page turn / portal).", "", {}),
    ("magnifier", "workbench", "4.png", [(857, 344, 960, 440)], "Brass magnifying glass (inspect).", "", {}),
    ("pen", "workbench", "4.png", [(926, 420, 1000, 509)], "Mechanical pen.", "Overlaps the ruler; separated by component.", {}),
    ("ruler", "workbench", "4.png", [(1000, 435, 1082, 522)], "Steel ruler.", "Overlaps the pen; separated by component.", {}),
    ("notebook", "workbench", "4.png", [(1066, 344, 1240, 503)], "Green clothbound notebook with ribbon.", "", {}),
    ("tool_tray", "workbench", "4.png", [(1223, 330, 1359, 429)], "Graphite tool tray.", "", {}),
    ("paper_clips", "workbench", "4.png", [(1244, 439, 1320, 492)], "Two paper clips.", "Small (about 80px wide).", {}),
    ("gears_scatter", "workbench", "4.png", [(889, 597, 1057, 726)], "Four small brass gears.", "", {}),
    ("bolts_scatter", "workbench", "4.png", [(1040, 594, 1120, 722)], "Three steel bolts.", "Small (about 80px wide).", {}),
    ("desk_lamp", "workbench", "4.png", [(1175, 504, 1337, 746)], "Sage-green desk lamp, lit, with warm glow.",
     "The warm glow is kept as semi-transparent amber (colour-to-alpha from white).", {}),
    ("gear_pair", "workbench", "4.png", [(30, 609, 260, 738)], "Meshed steel and brass gears.", "", {}),
]


def cutout(name):
    return CUTTERS[name](load(name))


def components(rgba, alpha_t=40, merge=6, min_area=150):
    mask = rgba[..., 3] > alpha_t
    lab, _ = ndi.label(ndi.binary_dilation(mask, disk(merge)))
    out = []
    for i, sl in enumerate(ndi.find_objects(lab), 1):
        area = int((mask[sl] & (lab[sl] == i)).sum())
        if area >= min_area:
            out.append((sl[1].start, sl[0].start, sl[1].stop, sl[0].stop, area))
    return sorted(out, key=lambda b: (b[1] // 150, b[0]))


def cmd_cutouts():
    SCRATCH.mkdir(parents=True, exist_ok=True)
    for name in SHEETS:
        rgba = cutout(name)
        Image.fromarray(rgba.round().astype(np.uint8)).save(SCRATCH / f"cut_{name}")
        print(name)
        for b in components(rgba):
            print("   ", b)


PAD = 10
REACH = 90  # px: how far soft shadow/glow pixels may sit from their object


def select(rgba, boxes, split):
    """Alpha restricted to the object(s) chosen by the select boxes."""
    h, w = rgba.shape[:2]
    if split:
        keep = np.zeros((h, w), bool)
        for x0, y0, x1, y1 in boxes:
            keep[y0:y1, x0:x1] = True
        return np.where(keep, rgba[..., 3], 0)
    solid = rgba[..., 3] > 120
    lab, n = ndi.label(ndi.binary_dilation(solid, disk(1)))
    lab[~solid] = 0
    cents = ndi.center_of_mass(solid, lab, range(1, n + 1))
    chosen = np.zeros(n + 1, bool)
    for i, (cy, cx) in enumerate(cents, 1):
        chosen[i] = any(x0 <= cx < x1 and y0 <= cy < y1 for x0, y0, x1, y1 in boxes)
    # Every pixel belongs to its nearest solid component, within REACH.
    dist, (iy, ix) = ndi.distance_transform_edt(lab == 0, return_indices=True)
    owner = lab[iy, ix]
    return np.where(chosen[owner] & (dist <= REACH), rgba[..., 3], 0)


def bbox(alpha, t=16):
    ys, xs = np.nonzero(alpha > t)
    h, w = alpha.shape
    return (max(int(xs.min()) - PAD, 0), max(int(ys.min()) - PAD, 0),
            min(int(xs.max()) + 1 + PAD, w), min(int(ys.max()) + 1 + PAD, h))


def checker(size, sq=10):
    w, h = size
    y, x = np.mgrid[0:h, 0:w]
    v = np.where(((x // sq) + (y // sq)) % 2 == 0, 236, 204).astype(np.uint8)
    return Image.fromarray(np.dstack([v, v, v, np.full_like(v, 255)]))


def tile(path, label, cell=220, font=None):
    im = Image.open(path)
    im.thumbnail((cell - 12, cell - 36))
    t = Image.new("RGBA", (cell, cell), (250, 248, 243, 255))
    bg = checker(im.size)
    bg.alpha_composite(im)
    t.paste(bg, ((cell - im.width) // 2, 6 + (cell - 36 - im.height) // 2))
    d = ImageDraw.Draw(t)
    d.rectangle([0, 0, cell - 1, cell - 1], outline=(200, 196, 188))
    d.text((6, cell - 26), label, fill=(30, 30, 30), font=font)
    return t


def grid(items, cols, font, cell=220):
    rows = (len(items) + cols - 1) // cols
    g = Image.new("RGBA", (cols * cell, rows * cell), (250, 248, 243, 255))
    for k, (path, label) in enumerate(items):
        g.paste(tile(path, label, cell, font), ((k % cols) * cell, (k // cols) * cell))
    return g


def cmd_extract():
    font = ImageFont.load_default(size=12)
    head = ImageFont.load_default(size=20)
    cuts = {name: cutout(name) for name in SHEETS}
    cuts["1.png:hard"] = cut_sheet1(load("1.png"), soft_shadow=False)
    manifest = {
        "about": "Automation Lab art, extracted by docs/tools/extract_automation_assets.py. Sizes are informational; render size is decided in Flutter.",
        "sheets": {
            n: {"path": f"assets/automation/source/{n}", "subject": SHEETS[n], "background": BACKGROUNDS[n],
                "size": list(Image.open(SRC / n).size)}
            for n in SHEETS
        },
        "assets": [],
    }
    seen = set()
    for aid, cat, sheet, boxes, usage, limits, opts in SPECS:
        assert aid not in seen, aid
        seen.add(aid)
        rgba = cuts[f"{sheet}:hard" if opts.get("hard") else sheet]
        alpha = select(rgba, boxes, opts.get("split", False))
        x0, y0, x1, y1 = bbox(alpha)
        out = np.dstack([rgba[y0:y1, x0:x1, :3], alpha[y0:y1, x0:x1]])
        out[out[..., 3] < 1, :3] = 0
        rel = f"assets/automation/{cat}/{aid}.png"
        (ROOT / rel).parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(out.round().astype(np.uint8), "RGBA").save(ROOT / rel, optimize=True)
        manifest["assets"].append({
            "id": aid, "path": rel, "category": cat, "source": f"assets/automation/source/{sheet}",
            "crop": {"x": x0, "y": y0, "width": x1 - x0, "height": y1 - y0},
            "source_size": manifest["sheets"][sheet]["size"],
            "size": [x1 - x0, y1 - y0],
            "transparent": True,
            "method": {"1.png": "mask from colour/darkness over fake checkerboard; contact shadows rebuilt as soft alpha",
                       "2.png": "original alpha kept", "3.png": "original alpha kept",
                       "4.png": "solid core opaque + colour-to-alpha from white for shadows/glow"}[sheet],
            "limitations": limits or None,
            "usage": usage,
        })
    (AUTO / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    prev = AUTO / "previews"
    prev.mkdir(exist_ok=True)
    for sheet in SHEETS:
        items = [(ROOT / a["path"], f"{a['id']}  {a['size'][0]}x{a['size'][1]}") for a in manifest["assets"] if a["source"].endswith(sheet)]
        g = grid(items, 7, font)
        src = Image.open(SRC / sheet).convert("RGBA")
        src.thumbnail((g.width, 10_000))
        shown = checker(src.size)
        shown.alpha_composite(src)
        page = Image.new("RGBA", (g.width, src.height + g.height + 80), (250, 248, 243, 255))
        d = ImageDraw.Draw(page)
        d.text((10, 8), f"source/{sheet}: {SHEETS[sheet]} (checker shows real alpha only)", fill=(0, 0, 0), font=head)
        page.paste(shown, (0, 36))
        d.text((10, src.height + 46), f"extracted ({len(items)})", fill=(0, 0, 0), font=head)
        page.paste(g, (0, src.height + 76))
        page.convert("RGB").save(prev / f"sheet{sheet[0]}_preview.png", optimize=True)
    cats = sorted({a["category"] for a in manifest["assets"]})
    parts = []
    for c in cats:
        items = [(ROOT / a["path"], a["id"]) for a in manifest["assets"] if a["category"] == c]
        parts.append((c, grid(items, 10, font, cell=180)))
    width = max(p.width for _, p in parts)
    page = Image.new("RGBA", (width, sum(p.height + 34 for _, p in parts)), (250, 248, 243, 255))
    y = 0
    for c, p in parts:
        ImageDraw.Draw(page).text((10, y + 6), f"{c}/", fill=(0, 0, 0), font=head)
        page.paste(p, (0, y + 34))
        y += p.height + 34
    page.convert("RGB").save(prev / "contact_sheet.png", optimize=True)
    print(f"{len(manifest['assets'])} assets")


if __name__ == "__main__":
    {"cutouts": cmd_cutouts, "extract": cmd_extract}[sys.argv[1]]()
