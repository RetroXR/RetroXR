#!/usr/bin/env python3
"""Turn a room you furnished and saved into a layout everybody can load (RoomLayouts).

    python Tools/make_room_layout.py bedroom "90s Bedroom" RetroXR/imported-assets/room_layouts/bedroom_90s
    python Tools/make_room_layout.py bedroom "My Den" RetroXR/mods/me.den/den --keep-mod-objects

The slot is found by its name or its id in the game's own save folder. What comes out is <folder>/layout.json and the
pictures its posters show, copied beside it (as JPEG where nothing in them is transparent, 2048 px at most, both sides
a multiple of 4 so that the GPU can compress them). Give their .import files the settings tools.md asks of a texture. Left out, each with a line saying so:

  - anything that needs a mod (a console's model, a pad's scene, a namespaced prop), unless --keep-mod-objects;
  - every console, and the pads, media and cards that go with one, unless --keep-systems;
  - anything holding a file from your library (a game, a book, a tape), always: nobody else has it;
  - a lead left hanging because the thing it was plugged into went. (A player whose tape went only loses the tape.)

The furniture and the rugs are LOCKED IN PLACE (the object menu's own lock), so that nobody drags a bed across the room
reaching for what stands on it; what lies on the furniture and hangs on the walls stays free to take. --leave-unlocked
keeps the locks as you saved them. A locked piece stands exactly where the file puts it and never settles, which a saved
room has done already.

It ends with an error if a path into your own folders is still in the file.
"""
import argparse
import json
import os
import re
import sys
from pathlib import Path

from PIL import Image

LIBRARY_FIELDS = ("rom_path", "pdf_path", "video_path", "dvd_path", "album_path", "media_path")
SYSTEM_TYPES = ("system", "retro_controller", "cartridge", "disc", "expansion", "expansion_cover", "port_cover",
                "memory_card", "vmu", "controller_pak", "rumble_pak", "transfer_pak", "jump_pack", "xbox_mu", "pocketstation")
# Fields that hold another object's id (ScenePersistence._ref), alone or in a list.
REFERENCES = ("system", "tv", "device", "to", "console", "host", "speaker", "tape", "disc", "media", "media_b", "accessory",
              "cartridge", "cartridge_b", "memcard", "memcard_b", "expansion_cover", "bay", "board", "mic", "pad", "gamepad",
              "pak", "remote", "nunchuk", "motion_plus", "extension", "power_unit", "sight", "gb_cart")
REFERENCE_LISTS = ("sockets", "cards", "expansions", "extra_tvs")
# Slots by name, each with an id (or, in cell_slots, a record with the cell's). A slot whose thing was left out is
# taken out of the record, never set to null: null says the player had that cover OFF, and a slot not named gets a
# fresh cover when the room loads (CoverSlots, ArcadeCoinEntries).
SLOT_RECORDS = ("cover_slots", "port_covers", "coin_entries", "cell_slots")


# What is furniture, by ScenePersistence's own lists, and the pieces it names one at a time.
FURNITURE_LISTS = ("LIVING_ROOM_IDS", "SEAT_FURNITURE_IDS")
FURNITURE = ("table", "nightstand", "mission_nightstand", "mission_chest", "wall_shelf", "corkboard")
PERSISTENCE = Path(__file__).resolve().parent.parent / "RetroXR/Scripts/Data/scene_persistence.gd"


def furniture_types() -> set:
    source = PERSISTENCE.read_text(encoding="utf-8")
    types = set(FURNITURE)
    for name in FURNITURE_LISTS:
        types.update(re.findall(r'"(\w+)"', re.search(rf"^const {name} := \[(.*?)\]", source, re.M | re.S).group(1)))
    return types


def is_rug(entry: dict) -> bool:
    """A poster lying on the floor, face up."""
    return entry["type"] == "poster" and entry.get("stuck", False) and abs(entry["rotation"][0] + 90.0) < 5.0 \
        and abs(entry["position"][1]) < 0.05


def lock_furniture(objects: list) -> list:
    """Lock every piece of furniture and every rug; the types of what was locked."""
    types = furniture_types()
    out = []
    for o in objects:
        if (o["type"] in types or is_rug(o)) and not o.get("locked", False):
            o["locked"] = True
            out.append("rug" if is_rug(o) else o["type"])
    return out


def saves_root() -> Path:
    if sys.platform == "win32":
        base = Path(os.environ["APPDATA"]) / "Godot"
    elif sys.platform == "darwin":
        base = Path.home() / "Library/Application Support/Godot"
    else:
        base = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot"
    return base / "app_userdata/RetroXR/scenes"


def find_slot(room: str, wanted: str) -> Path:
    folder = saves_root() / room
    slots = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))["slots"]
    hits = [s["id"] for s in slots if wanted in (s["id"], s["name"])]
    if len(hits) != 1:
        sys.exit(f"{len(hits)} slots called '{wanted}' in {folder}: " + ", ".join(f"{s['id']} {s['name']}" for s in slots))
    return folder / f"{hits[0]}.json"


def needs_mod(value) -> bool:
    if isinstance(value, dict):
        return any(needs_mod(v) for v in value.values())
    if isinstance(value, list):
        return any(needs_mod(v) for v in value)
    # "xenu.snes:sns001", or a scene inside a pack.
    return isinstance(value, str) and (value.startswith("res://mods/") or bool(re.match(r"^[a-z0-9_]+\.[a-z0-9_.]+:\w", value)))


def is_id(value, ids) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool) and int(value) in ids


def plugged_into(entry: dict, ids) -> bool:
    """A lead with an end in one of `ids`, or a thing that belongs to one of them (a pad to its console)."""
    return is_id(entry.get("system"), ids) or any(is_id(p.get("device"), ids) for p in entry.get("plugs", []))


def forget_slots(entry: dict, ids) -> dict:
    """`entry` without the slots that held one of `ids`, and without a record that has none left."""
    out = dict(entry)
    for field in SLOT_RECORDS:
        if isinstance(entry.get(field), dict):
            left = {k: v for k, v in entry[field].items() if not is_id(v.get("cell") if isinstance(v, dict) else v, ids)}
            if left:
                out[field] = left
            elif entry[field]:
                del out[field]
    return out


def forget(value, ids):
    """`value` with every reference to one of `ids` emptied."""
    if isinstance(value, dict):
        value = forget_slots(value, ids)
        return {k: None if k in REFERENCES and is_id(v, ids)
                else [None if is_id(i, ids) else forget(i, ids) for i in v] if k in REFERENCE_LISTS and isinstance(v, list)
                else forget(v, ids) for k, v in value.items() if not (k == "attached" and is_id((v or {}).get("to"), ids))}
    if isinstance(value, list):
        return [forget(v, ids) for v in value]
    return value


def ship_picture(src: Path, folder: Path) -> str:
    image = Image.open(src)
    image.thumbnail((2048, 2048), Image.LANCZOS)
    size = (max(4, image.width // 4 * 4), max(4, image.height // 4 * 4))
    if size != image.size:
        image = image.resize(size, Image.LANCZOS)
    solid = not image.has_transparency_data or image.convert("RGBA").getchannel("A").getextrema()[0] == 255
    name = re.sub(r"[^a-z0-9]+", "_", src.stem.lower()).strip("_") + (".jpg" if solid else ".png")
    if solid:
        image.convert("RGB").save(folder / name, quality=92, subsampling=0)
    else:
        image.save(folder / name)
    return name


def res_path(folder: Path) -> str:
    parts = folder.resolve().parts
    at = len(parts) - 1 - parts[::-1].index("RetroXR")
    return "res://" + "/".join(parts[at + 1:])


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("room")
    ap.add_argument("slot", help="the slot's name or id")
    ap.add_argument("out", type=Path, help="a folder inside RetroXR/")
    ap.add_argument("--keep-mod-objects", action="store_true")
    ap.add_argument("--keep-systems", action="store_true")
    ap.add_argument("--leave-unlocked", action="store_true")
    a = ap.parse_args()

    slot = json.loads(find_slot(a.room, a.slot).read_text(encoding="utf-8"))
    kept, gone = [], {}
    for o in slot["objects"]:
        why = ""
        if any(o.get(f) for f in LIBRARY_FIELDS):
            why = "holds a file of your own"
        elif not a.keep_systems and o["type"] in SYSTEM_TYPES:
            why = "a console or a part of one"
        elif not a.keep_mod_objects and needs_mod(o):
            why = "needs a mod"
        if why:
            gone[o["id"]] = why
        else:
            kept.append(o)
    names = {o["id"]: o["type"] for o in slot["objects"]}
    # What hung on something that went, until nothing more goes.
    while True:
        loose = [o for o in kept if plugged_into(o, gone)]
        if not loose:
            break
        for o in loose:
            gone[o["id"]] = "was plugged into something left out"
        kept = [o for o in kept if o["id"] not in gone]
    for i, why in gone.items():
        print(f"left out: {names[i]} ({i}): {why}")

    a.out.mkdir(parents=True, exist_ok=True)
    base = res_path(a.out)
    for o in kept:
        picture = o.get("image_path", "")
        if picture and not picture.startswith("res://"):
            name = ship_picture(Path(picture), a.out)
            o["image_path"] = f"{base}/{name}"
            print(f"picture: {name}")
    slot["objects"] = [forget(o, gone) for o in kept]
    if not a.leave_unlocked:
        print("locked in place: " + (", ".join(lock_furniture(slot["objects"])) or "nothing"))
    text = json.dumps(slot, indent="\t", ensure_ascii=False) + "\n"
    stray = [s for s in re.findall(r'"([^"]*)"', text) if re.match(r"^([A-Za-z]:[\\/]|/|user://)", s)]
    if stray:
        sys.exit("still names files only you have: " + ", ".join(sorted(set(stray))))
    (a.out / "layout.json").write_text(text, encoding="utf-8", newline="\n")
    print(f"{len(kept)} objects -> {a.out / 'layout.json'}")


if __name__ == "__main__":
    main()
