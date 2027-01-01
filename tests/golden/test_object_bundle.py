"""Golden tests for contracts/object_bundle.md, via tools/objects.py `check`.

Each test works on a copy of index.csv in tmp_path; the repo is never written.
The CLI is run from a copy of tools/objects.py placed in tmp_path/tools, so its
ROOT (and world/objects/index.csv) is the temp copy.
"""
import csv
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
PROJ = REPO / "prototype" / "city_walk_godot"
REAL_INDEX = PROJ / "world" / "objects" / "index.csv"
TOOL = PROJ / "tools" / "objects.py"


@pytest.fixture()
def proj(tmp_path):
    """Temp project: tools/objects.py + world/objects/index.csv (a copy of the real sheet)."""
    (tmp_path / "tools").mkdir()
    (tmp_path / "world" / "objects").mkdir(parents=True)
    shutil.copy(TOOL, tmp_path / "tools" / "objects.py")
    shutil.copy(REAL_INDEX, tmp_path / "world" / "objects" / "index.csv")
    return tmp_path


def load_rows(p):
    with (p / "world" / "objects" / "index.csv").open(newline="") as f:
        r = csv.DictReader(f)
        return r.fieldnames, list(r)


def save_rows(p, fields, rows):
    with (p / "world" / "objects" / "index.csv").open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        w.writerows(rows)


def run_check(p):
    r = subprocess.run([sys.executable, str(p / "tools" / "objects.py"), "check"],
                       capture_output=True, text=True, timeout=30)
    return r.returncode, r.stdout + r.stderr


def edit(p, fn):
    fields, rows = load_rows(p)
    fn(rows)
    save_rows(p, fields, rows)


def first(rows, typ="building"):
    return next(r for r in rows if r["type"] == typ)


def mutate_ok_sheet(p):
    """Reduce to a tiny valid sheet: two distinct buildings + a room + a room prop."""
    fields, rows = load_rows(p)
    b = [r for r in rows if r["type"] == "building"][:2]
    room = next(r for r in rows if r["type"] == "room")
    prop = dict(room, id="p_stool", type="room_prop", parent=room["id"], shop="stool")
    save_rows(p, fields, b + [room, prop])


# ---- passes
def test_real_index_passes():
    rc, out = run_check_real()
    assert rc == 0, out


def run_check_real():
    r = subprocess.run([sys.executable, str(TOOL), "check"], capture_output=True, text=True, timeout=30)
    return r.returncode, r.stdout + r.stderr


def test_valid_small_sheet_passes(proj):
    mutate_ok_sheet(proj)
    rc, out = run_check(proj)
    assert rc == 0, out
    assert out.startswith("ok: 4")


# ---- case 3 / duplicate id
def test_duplicate_id_fails_and_names_row(proj):
    def f(rows):
        rows[1]["id"] = rows[0]["id"]
    edit(proj, f)
    rc, out = run_check(proj)
    assert rc == 1 and "also on row 2" in out


def test_duplicate_look_among_buildings_names_both_ids(proj):
    def f(rows):
        b = [r for r in rows if r["type"] == "building"]
        for c in ("material", "shop", "upper_1", "upper_2", "neon", "notes"):
            b[1][c] = b[0][c]
        f.ids = (b[0]["id"], b[1]["id"])
    edit(proj, f)
    rc, out = run_check(proj)
    assert rc == 1
    assert f.ids[0] in out and f.ids[1] in out and "same look" in out


def test_duplicate_look_ignores_case_and_spaces(proj):
    def f(rows):
        b = [r for r in rows if r["type"] == "building"]
        for c in ("material", "shop", "upper_1", "upper_2", "neon", "notes"):
            b[1][c] = " " + b[0][c].upper() + " "
    edit(proj, f)
    rc, out = run_check(proj)
    assert rc == 1 and "same look" in out


# ---- case 5
@pytest.mark.parametrize("val", ["true", "enter", "talk", "inspect", "buy", "use"])
def test_interactive_without_emissive_fails(proj, val):
    def f(rows):
        r = first(rows)
        r["interactive"], r["light_response"] = val, "bounce"
    edit(proj, f)
    rc, out = run_check(proj)
    assert rc == 1 and "emissive" in out


def test_interactive_with_emissive_passes(proj):
    mutate_ok_sheet(proj)
    def f(rows):
        r = first(rows)
        r["interactive"], r["light_response"] = "enter", "emissive"
    edit(proj, f)
    assert run_check(proj)[0] == 0


# ---- malformed rows
@pytest.mark.parametrize("col,val", [("material", "marble"), ("district", "mars"), ("type", "boat"),
                                     ("light_response", "glowy"), ("collider", "sphere"),
                                     ("cutaway", "maybe"), ("paint_x", "YES"), ("layer", "XX_")])
def test_bad_enum_value_fails_and_names_row(proj, col, val):
    def f(rows):
        first(rows)[col] = val
    edit(proj, f)
    rc, out = run_check(proj)
    assert rc == 1 and f"{col} = '{val}'" in out and "row 2" in out


@pytest.mark.parametrize("col", ["lit_windows_night", "lit_windows_dusk", "neon_broken", "neon_saved", "rain_sheen"])
@pytest.mark.parametrize("val", ["1.5", "-0.1", "2"])
def test_unit_field_outside_0_1_fails(proj, col, val):
    def f(rows):
        first(rows)[col] = val
    edit(proj, f)
    rc, out = run_check(proj)
    assert rc == 1 and col in out


@pytest.mark.parametrize("val", ["0", "1", "0.0", "1.0"])
def test_unit_field_boundaries_pass(proj, val):
    mutate_ok_sheet(proj)
    edit(proj, lambda rows: first(rows).update(rain_sheen=val))
    assert run_check(proj)[0] == 0


@pytest.mark.parametrize("col", ["floors", "width_m", "depth_m", "height_m"])
def test_negative_size_fails(proj, col):
    edit(proj, lambda rows: first(rows).update({col: "-3"}))
    rc, out = run_check(proj)
    assert rc == 1 and col in out and ">= 0" in out


@pytest.mark.parametrize("col,val", [("width_m", "abc"), ("height_m", ""), ("rain_sheen", "0,5"),
                                     ("neon_saved", "")])
def test_malformed_number_fails(proj, col, val):
    edit(proj, lambda rows: first(rows).update({col: val}))
    rc, out = run_check(proj)
    assert rc == 1 and col in out


@pytest.mark.parametrize("col", ["width_m", "rain_sheen"])
def test_nan_is_not_a_valid_number(proj, col):
    edit(proj, lambda rows: first(rows).update({col: "nan"}))
    rc, out = run_check(proj)
    assert rc == 1 and col in out


def test_short_row_reports_error_not_traceback(proj):
    """A row with fewer columns than the header must be reported as an error, not crash."""
    p = proj / "world" / "objects" / "index.csv"
    with p.open("a") as f:
        f.write("b_999,building\n")
    rc, out = run_check(proj)
    assert rc == 1 and "Traceback" not in out


def test_empty_id_fails(proj):
    edit(proj, lambda rows: first(rows).update(id=""))
    rc, out = run_check(proj)
    assert rc == 1 and "empty id" in out


# ---- room_prop
def test_room_prop_without_parent_fails(proj):
    mutate_ok_sheet(proj)
    edit(proj, lambda rows: rows[-1].update(parent=""))
    rc, out = run_check(proj)
    assert rc == 1 and "room_prop needs a parent" in out and "p_stool" in out


def test_room_prop_with_unknown_parent_fails(proj):
    mutate_ok_sheet(proj)
    edit(proj, lambda rows: rows[-1].update(parent="r_nowhere"))
    rc, out = run_check(proj)
    assert rc == 1 and "r_nowhere" in out


def test_room_prop_with_existing_parent_passes(proj):
    mutate_ok_sheet(proj)
    assert run_check(proj)[0] == 0


# ---- edge cases from the contract
def test_room_prop_may_have_no_outside_face(proj):
    mutate_ok_sheet(proj)
    edit(proj, lambda rows: rows[-1].update(paint_z="no", paint_x="no", paint_roof="no"))
    assert run_check(proj)[0] == 0


def test_one_street_face_building_passes(proj):
    mutate_ok_sheet(proj)
    edit(proj, lambda rows: first(rows).update(paint_x="no"))
    assert run_check(proj)[0] == 0
