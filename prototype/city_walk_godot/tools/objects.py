"""Object bundles (contracts/object_bundle.md): one folder per world object
with its properties, light + physics rules and every view, kept together.

  python tools/objects.py init <buildings_sheet.csv> [fronts_dir]   first index.csv + folders
  python tools/objects.py check                                     validate index.csv (exit 1 on error)
  python tools/objects.py sync                                      index.csv -> every object.json
  python tools/objects.py guides <fronts_dir>                       copy Godot front renders into guides/
  python tools/objects.py views <kaggle_facades_dir>                copy paintings into views/
  python tools/objects.py review <id|all> [game_shot.png ...]       write review.png

index.csv is the one place to edit. object.json is written from it (do not edit).
"""
import csv
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OBJ = ROOT / "world" / "objects"
INDEX = OBJ / "index.csv"

COLS = ["id", "type", "parent", "kind", "floors", "width_m", "depth_m", "height_m",
        "material", "shop", "upper_1", "upper_2", "neon", "notes",
        "district", "light_response", "interactive", "layer",
        "lit_windows_night", "lit_windows_dusk", "neon_broken", "neon_saved", "rain_sheen",
        "collider", "walkable_roof", "blocks_view", "cutaway",
        "paint_z", "paint_x", "paint_roof", "build_index"]
LOOK = ["material", "shop", "upper_1", "upper_2", "neon", "notes"]
ALLOWED = {
    "type": {"building", "prop", "room", "room_prop"},
    "kind": {"stage", "tall", "room", "prop"},
    "material": {"concrete", "brick", "tile", "metal", "plaster", "green tile", "steel panel", "wood",
                 "concrete block", "soot brick", "glass", "cloth"},
    "district": {"shared", "home_stacks", "neon_market", "low_docks", "old_rail_yard", "tower_row", "floor_2"},
    "light_response": {"unlit", "bounce", "emissive", "reflective"},
    "interactive": {"false", "true", "enter", "talk", "inspect", "buy", "use"},
    "layer": {"FG_", "MG_", "BG_"},
    "collider": {"box", "none"},
    "walkable_roof": {"yes", "no"}, "blocks_view": {"yes", "no"}, "cutaway": {"yes", "no"},
    "paint_z": {"yes", "no"}, "paint_x": {"yes", "no"}, "paint_roof": {"yes", "no"},
}
UNIT = ["lit_windows_night", "lit_windows_dusk", "neon_broken", "neon_saved", "rain_sheen"]
NUM = ["floors", "width_m", "depth_m", "height_m"]
ROOMS = [  # interiors from city_gen.gd _make_room (properties only for now)
    {"id": "r_noodle", "type": "room", "kind": "room", "shop": "noodle bar (Noodle Corner)", "interactive": "enter"},
    {"id": "r_shop", "type": "room", "kind": "room", "shop": "Kiosk 24 shop", "interactive": "enter"},
    {"id": "r_apt", "type": "room", "kind": "room", "shop": "Stack Apt 1B", "interactive": "enter"},
]


def read(path=INDEX):
    with Path(path).open(newline="") as f:
        return list(csv.DictReader(f))


def write(rows, path=INDEX):
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    with Path(path).open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=COLS)
        w.writeheader()
        for r in rows:
            w.writerow({c: r.get(c, "") for c in COLS})


def defaults(r):
    interactive = r.get("interactive", "false") or "false"
    base = {"type": "building", "parent": "", "district": "neon_market", "layer": "MG_",
            "light_response": "emissive" if interactive != "false" else "bounce", "interactive": interactive,
            "lit_windows_night": "0.35", "lit_windows_dusk": "0.2", "neon_broken": "0.25", "neon_saved": "1.0",
            "rain_sheen": "0.5", "collider": "box", "walkable_roof": "no", "blocks_view": "yes",
            "cutaway": "yes", "paint_z": "yes", "paint_x": "yes", "paint_roof": "no",
            "notes": "", "upper_1": "", "upper_2": "", "neon": "", "material": "concrete", "floors": "1",
            "width_m": "0", "depth_m": "0", "height_m": "0"}
    if r.get("type") in ("room", "room_prop"):
        base.update(collider="none", cutaway="no", paint_z="no", paint_x="no", blocks_view="no")
    base.update({k: v for k, v in r.items() if v not in (None,)})
    return base


def check(rows):
    """Return a list of error strings (empty = ok)."""
    import math
    errs, seen_id, seen_look = [], {}, {}
    ids = {(r.get("id") or "").strip() for r in rows}
    for n, r in enumerate(rows, start=2):
        if None in r or any(r.get(c) is None for c in COLS):
            errs.append(f"row {n} ({r.get('id') or 'no id'}): wrong number of columns")
            continue
        rid = r.get("id", "").strip()
        where = f"row {n} ({rid or 'no id'})"
        if not rid:
            errs.append(f"{where}: empty id")
        elif rid in seen_id:
            errs.append(f"{where}: id also on row {seen_id[rid]}")
        seen_id.setdefault(rid, n)
        for col, ok in ALLOWED.items():
            v = (r.get(col) or "").strip()
            if v not in ok:
                errs.append(f"{where}: {col} = '{v}' not in {sorted(ok)}")
        for col in UNIT:
            try:
                x = float(r.get(col, ""))
                if not math.isfinite(x) or not 0.0 <= x <= 1.0:
                    raise ValueError
            except ValueError:
                errs.append(f"{where}: {col} = '{r.get(col)}' must be a number 0..1")
        for col in NUM:
            try:
                x = float(r.get(col, ""))
                if not math.isfinite(x) or x < 0:
                    raise ValueError
            except ValueError:
                errs.append(f"{where}: {col} = '{r.get(col)}' must be a number >= 0")
        if (r.get("interactive") or "false") != "false" and r.get("light_response") != "emissive":
            errs.append(f"{where}: interactive '{r.get('interactive')}' needs light_response emissive (Lit = Interactive)")
        if r.get("type") == "building":
            look = tuple((r.get(c) or "").strip().lower() for c in LOOK)
            if look in seen_look:
                errs.append(f"{where}: same look as {seen_look[look]} (material, shop, upper parts, neon, notes)")
            seen_look.setdefault(look, rid)
        if r.get("type") == "room_prop" and not r.get("parent"):
            errs.append(f"{where}: room_prop needs a parent room id")
        elif r.get("parent") and r["parent"] not in ids:
            errs.append(f"{where}: parent '{r['parent']}' is not an id in the sheet")
    return errs


def sync(rows):
    for r in rows:
        d = OBJ / r["id"]
        for sub in ("guides", "views"):
            (d / sub).mkdir(parents=True, exist_ok=True)
        (d / "object.json").write_text(json.dumps({c: r.get(c, "") for c in COLS}, indent=1) + "\n")


def init(sheet, fronts=None):
    if INDEX.exists():
        raise SystemExit(f"{INDEX} exists; edit it instead of re-running init")
    rows = []
    for s in read(sheet):
        n = int(s["id"])
        rows.append(defaults({
            "id": f"b_{n:03d}", "kind": s["kind"], "floors": s["floors"], "width_m": s["width_m"],
            "depth_m": s["depth_m"], "height_m": s["height_m"], "material": s["material"], "shop": s["shop"],
            "upper_1": s["upper_1"], "upper_2": s["upper_2"], "neon": s["neon"], "notes": s["notes"],
            "district": s["district"], "interactive": s["interactive"], "layer": s["layer"],
            "paint_z": s["paint_z"], "paint_x": s["paint_x"], "build_index": str(n)}))
    rows += [defaults(dict(r, build_index="")) for r in ROOMS]
    errs = check(rows)
    if errs:
        raise SystemExit("\n".join(errs))
    write(rows)
    sync(rows)
    if fronts:
        guides(fronts)
    print("wrote", INDEX, len(rows), "objects")


def guides(fronts):
    n = 0
    for r in read():
        if r["build_index"] == "":
            continue
        bi = int(r["build_index"])
        for src, dst in ((f"front_{bi:03d}_z.png", "front_z.png"), (f"front_{bi:03d}_x.png", "front_x.png"),
                         (f"roof_{bi:03d}.png", "roof.png"), (f"iso_{bi:03d}.png", "iso.png")):
            if (Path(fronts) / src).exists():
                shutil.copy(Path(fronts) / src, OBJ / r["id"] / "guides" / dst)
                n += 1
    print("guides copied:", n)


def views(kdir):
    n = 0
    for r in read():
        if r["build_index"] == "":
            continue
        for face in ("z", "x"):
            src = Path(kdir) / f"f{int(r['build_index']):03d}_{face}.png"
            if src.exists() and r[f"paint_{face}"] == "yes":
                shutil.copy(src, OBJ / r["id"] / "views" / f"front_{face}.png")
                n += 1
    print("views copied:", n)


def review(which, shots):
    from PIL import Image, ImageDraw
    rows = read()
    for r in rows:
        if which != "all" and r["id"] != which:
            continue
        d = OBJ / r["id"]
        tiles = [(f"{k}/{f}", d / k / f) for k in ("guides", "views") for f in ("front_z.png", "front_x.png", "roof.png", "iso.png")]
        tiles += [(Path(s).name, Path(s)) for s in shots]
        tiles = [(t, p) for t, p in tiles if p.exists()]
        if not tiles:
            continue
        cw, ch = 420, 300
        sheet = Image.new("RGB", (cw * min(3, len(tiles)), (ch + 24) * ((len(tiles) + 2) // 3) + 70), (12, 12, 22))
        dr = ImageDraw.Draw(sheet)
        dr.text((8, 8), f"{r['id']}  {r['kind']}  {r['floors']} fl  {r['material']}  {r['shop']}", fill=(230, 230, 240))
        dr.text((8, 28), f"{r['upper_1']} / {r['upper_2']}  neon {r['neon']}  light {r['light_response']}  "
                         f"collider {r['collider']}  cutaway {r['cutaway']}", fill=(170, 170, 200))
        for k, (t, p) in enumerate(tiles):
            im = Image.open(p).convert("RGB")
            im.thumbnail((cw - 8, ch - 8))
            x, y = (k % 3) * cw, 70 + (k // 3) * (ch + 24)
            sheet.paste(im, (x + 4, y + 4))
            dr.text((x + 6, y + ch), t, fill=(200, 200, 220))
        sheet.save(d / "review.png")
    print("review done:", which)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "init":
        init(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None)
    elif cmd == "check":
        e = check(read())
        print("\n".join(e) if e else f"ok: {len(read())} objects")
        sys.exit(1 if e else 0)
    elif cmd == "sync":
        rows = read()
        e = check(rows)
        if e:
            raise SystemExit("\n".join(e))
        sync(rows)
        print("synced", len(rows))
    elif cmd == "guides":
        guides(sys.argv[2])
    elif cmd == "views":
        views(sys.argv[2])
    elif cmd == "review":
        review(sys.argv[2], sys.argv[3:])
    else:
        print(__doc__)
