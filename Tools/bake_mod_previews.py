#!/usr/bin/env python3
"""Bake the menu's 3D copies and pictures of what mods add and change INTO their packs.

    python Tools/bake_mod_previews.py --packs <folder of .zip packs> --out <folder>
    python Tools/bake_mod_previews.py --packs <folder> --out <folder> --only xenu.ngpc,xenu.gb
    python Tools/bake_mod_previews.py --packs <folder> --out <folder> --base-only   # the game's signatures

A headset must not build a thing to show it in the menu. The game ships a copy of
each of its own; a pack ships its own under mods/<id>/menu_copies/ (what is in it
and when it is used: RetroXR/Scripts/UI/spawn_menu/mod_previews.gd). This builds
them, on a desk, WINDOWED, from the finished packs, as a player would run them.

The packs in --packs are baked as a FAMILY, because mods meet on one thing (a pad's
shell and its plug), and because a hook matches far more than it changes:

  list   every token the menu stands for with all of them running
  base   the game's things with no mods          -> what each draws, in a word
  alone  each mod with only what it depends on   -> what it changes, what it only matches
  sets   each set of mods that shape one thing together, where no mod alone shows it
  full   everything with all of them running     -> the CHECK: each thing must draw
         what the copy chosen for it draws, or that copy is not written (the thing is
         then built on the player's machine, as before) and the run says so

Every run is its own process (a mounted pack cannot be unmounted), in a scratch
user:// so the player's is not touched. A finished run is kept under --work and not
made again (--fresh makes them all again). The checkout's mod build lock is held
throughout: the copies are written at res://mods/<id>/menu_copies, the paths they
will have in the pack, and taken away again at the end.

--only writes just those packs (the family is still needed beside them).

--one <id> bakes ONE mod with nothing beside it but what it depends on, in one launch
(under a minute; a second launch when it depends on mods and matches things it does not own): what it adds, and what it changes of the game's own things, against
the signatures the game ships. No copy for a thing it shapes together with another mod and no
check against every mod running (bake_one says what it leaves out); the family bake is for that.

    python Tools/bake_mod_previews.py --packs <folder> --out <folder> --one xenu.gbcart
"""

from __future__ import annotations

import argparse
import concurrent.futures as cf
import contextlib
import hashlib
import itertools
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import zipfile
from collections import defaultdict
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
PROJECT = REPO / "RetroXR"
GAME_MANIFEST = PROJECT / "Textures" / "menu_copies" / "manifest.json"
GODOT = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Programs", "Godot", "Godot_v4.8-retroxr_win64", "Godot_v4.8-retroxr_win64_console.exe") \
    if os.name == "nt" else str(Path.home() / "Godot" / "Godot_v4.8-retroxr_linux.x86_64")
ERROR_RE = re.compile(r"SCRIPT ERROR|Parse Error|SHADER ERROR")
# A thing shaped by more mods than this is baked for all of them together and each alone.
MOST_SUBSETS = 3
# One process for several runs (Family.merged): how many things and how many mods at most. Its
# own numbers and not --jobs: a merged run is kept by what was in it.
MOST_TOKENS = 120
# What a --one run does in its launch (bake_previews.gd --mine): raise it when that changes, so
# a run kept from before is made again.
ONE_RUN = 3
MOST_MODS = 60


def say(text: str) -> None:
    print(text, flush=True)


class Lock:
    """RetroXR-models' build_mod.checkout_lock: one mod build, probe or bake at a time."""

    def __enter__(self):
        path = PROJECT / "mods" / ".lock"
        path.parent.mkdir(parents=True, exist_ok=True)
        self.handle = open(path, "a+")
        told = False
        while True:
            try:
                if os.name == "nt":
                    import msvcrt
                    self.handle.seek(0)
                    msvcrt.locking(self.handle.fileno(), msvcrt.LK_NBLCK, 1)
                else:
                    import fcntl
                    fcntl.flock(self.handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
                return self
            except OSError:
                if not told:
                    say("waiting for another mod build or probe in this checkout to finish")
                    told = True
                time.sleep(0.1)

    def __exit__(self, *_):
        self.handle.close()


class Family:
    def __init__(self, packs: Path, work: Path, godot: str, jobs: int, shards: int = 0, only: set | None = None):
        self.work, self.godot, self.jobs = work, godot, jobs
        # How many processes a shared pass (base, full) is split over. Its own number, not --jobs:
        # a finished shard is kept by its name and its tokens, so the same split is needed to take
        # it again, and a bake stopped and started with more jobs made both passes a second time.
        self.shards = shards or jobs
        self.pack: dict[str, Path] = {}
        self.version: dict[str, str] = {}
        self.content: dict[str, str] = {}
        self.fingerprint: dict[str, str] = {}
        # The zip as it was given (self.pack may be a copy with its previews taken out).
        self.source: dict[str, Path] = {}
        self.deps: dict[str, set[str]] = {}
        for z in sorted(packs.glob("*.zip")):
            # --one: the mod and what it depends on are the whole family.
            if only is not None and z.stem not in only:
                continue
            with zipfile.ZipFile(z) as f:
                names = [n for n in f.namelist() if re.fullmatch(r"mods/[^/]+/mod\.json", n)]
                data = json.loads(f.read(names[0]))
                mod = data["id"]
                own = [i for i in f.infolist() if not i.filename.startswith(f"mods/{mod}/menu_copies/")]
                # What the pack IS, its previews aside: a baked pack is baked again as it was.
                self.content[mod] = hashlib.md5(json.dumps(sorted((i.filename, i.CRC) for i in own)).encode()).hexdigest()
                # The fingerprint the packer's check takes again from the zip (ModPreviewCheck.fingerprint):
                # the mod's own files less its previews, its mod.json (the version is a label) and thumbnail.
                root = f"mods/{mod}/"
                lines = sorted(f"{i.filename}\t{i.file_size}\t{hashlib.md5(f.read(i.filename)).hexdigest()}"
                               for i in own if i.filename.startswith(root) and not i.filename.endswith("/")
                               and i.filename[len(root):] not in ("mod.json", "thumbnail.png"))
                self.fingerprint[mod] = hashlib.md5(("\n".join(lines) + "\n").encode("utf-8")).hexdigest()
                self.pack[mod] = z
                self.source[mod] = z
                if len(own) != len(f.infolist()):
                    bare = work / "_bare" / f"{mod}_{self.content[mod][:8]}.zip"
                    if not bare.exists():
                        bare.parent.mkdir(parents=True, exist_ok=True)
                        with zipfile.ZipFile(bare.with_suffix(".tmp"), "w", zipfile.ZIP_DEFLATED) as new:
                            for i in own:
                                new.writestr(i, f.read(i.filename))
                        bare.with_suffix(".tmp").replace(bare)
                    self.pack[mod] = bare
            self.version[mod] = f"{mod}@{data['version']}"
            self.deps[mod] = {d.split(">=")[0].strip() for d in data.get("dependencies", [])}
        # The game the runs were made with: a commit's worth of change makes them all again.
        self.game = subprocess.run(["git", "rev-parse", "HEAD:RetroXR/Scripts", "HEAD:RetroXR/Scenes",
                                    "HEAD:RetroXR/imported-assets"], cwd=REPO, capture_output=True, text=True).stdout
        self.owner_locks: dict[str, threading.Lock] = defaultdict(threading.Lock)
        self.errors: list[str] = []

    def closure(self, mods) -> frozenset[str]:
        out, todo = set(), list(mods)
        while todo:
            m = todo.pop()
            if m in out:
                continue
            if m not in self.pack:
                raise SystemExit(f"error: {m} is needed and is not among the packs")
            out.add(m)
            todo += self.deps[m]
        return frozenset(out)

    def run(self, name: str, mods, owner: str, tokens, list_only=False, tag="", groups=None, mine="") -> dict:
        """One Godot run; its report. Kept, and not made again for the same packs and tokens.
        `groups` ([{"owner", "tag", "tokens"}]): several owners' things in the one run."""
        stamp = hashlib.md5(json.dumps([sorted((m, self.content[m]) for m in mods), owner, tokens, tag,
                                        self.game] + ([groups] if groups else []) + ([mine, ONE_RUN] if mine else [])).encode()).hexdigest()
        here = self.work / f"{name}_{stamp[:6]}"
        report = here / "report.json"
        done = here / "done.txt"
        if done.exists() and done.read_text() == stamp and report.exists():
            return json.loads(report.read_text(encoding="utf-8"))
        shutil.rmtree(here, ignore_errors=True)
        (here / "packs").mkdir(parents=True, exist_ok=True)
        for m in mods:
            dest = here / "packs" / f"{m}.zip"
            try:
                os.link(self.pack[m], dest)
            except OSError:
                shutil.copy2(self.pack[m], dest)
        arg = "walk"
        if tokens != "walk":
            (here / "tokens.json").write_text(json.dumps(tokens), encoding="utf-8")
            arg = (here / "tokens.json").as_posix()
        env = dict(os.environ)
        # Short on purpose: the shader cache's paths pass Windows' 260 under a deep folder.
        home = tempfile.mkdtemp(prefix="rxb_")
        env["APPDATA"] = home
        env["XDG_DATA_HOME"] = home
        cmd = [self.godot, "--path", str(PROJECT), "--resolution", "320x240", "--position", "20,20",
               "--disable-vsync", "--fixed-fps", "60",
               "res://DevTools/mods/bake_previews.tscn", "--", f"--bake-mods={(here / 'packs').as_posix()}",
               f"--owner={owner}", f"--tokens={arg}", f"--report={report.as_posix()}", f"--tag={tag}"]
        if list_only:
            cmd.append("--list-only")
        if mine:
            cmd.append(f"--mine={mine}")
        if groups:
            (here / "groups.json").write_text(json.dumps(groups), encoding="utf-8")
            cmd.append(f"--groups={(here / 'groups.json').as_posix()}")
        began = time.time()
        # Every owner it writes beside, taken in one order: two runs never wait on each other.
        owners = sorted({g["owner"] for g in groups}) if groups else [owner]
        with contextlib.ExitStack() as held, open(here / "log.txt", "w", encoding="utf-8", errors="replace") as log:
            for o in owners:
                held.enter_context(self.owner_locks[o])
            proc = subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, env=env)
            try:
                proc.wait(timeout=3300)
            except subprocess.TimeoutExpired:
                if os.name == "nt":
                    subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"], capture_output=True)
                proc.kill()
        shutil.rmtree(home, ignore_errors=True)
        shutil.rmtree(here / "packs", ignore_errors=True)
        text = (here / "log.txt").read_text(encoding="utf-8", errors="replace")
        if "[bake] DONE" not in text or not report.exists():
            self.errors.append(f"run {name} did not finish (see {here / 'log.txt'})")
            say(f"  FAILED {name}")
            return {"things": {}, "failed": tokens if tokens != "walk" else [], "running": []}
        data = json.loads(report.read_text(encoding="utf-8"))
        want = {self.version[m] for m in mods}
        if set(data["running"]) != want:
            self.errors.append(f"run {name}: mods running differ: missing {sorted(want - set(data['running']))}")
            say(f"  FAILED {name}: not every mod loaded")
            return {"things": {}, "failed": tokens if tokens != "walk" else [], "running": []}
        # A copy that refers into another owner's folder is no copy to ship: as if not built.
        for t in [t for t, row in data["things"].items() if row.get("stray")]:
            self.errors.append(f"run {name}: {t} refers outside its owner's folder: {data['things'][t]['stray'][:3]}")
            del data["things"][t]
            data["failed"].append(t)
        n_err = len(ERROR_RE.findall(text))
        say(f"  {name}: {len(data['things'])} things, {len(data['failed'])} failed, {time.time() - began:.0f} s"
            + (f", {len(groups)} runs in one, {len(mods)} mods" if groups and len(groups) > 1 else "")
            + (f", {n_err} script errors" if n_err else ""))
        done.write_text(stamp)
        return data

    def merged(self, label: str, jobs: list[dict], matching: dict) -> dict:
        """Many runs in few processes. `jobs`: [{"key", "closure" (the mods it runs), "owner", "tag",
        "tokens"}]; returns {key: {token: row}}, each as that run alone would have reported it.

        A run is 40 s of the game starting and under a second for each thing, so a run a mod
        was nearly all waiting. Two runs go into one process when neither's mods MATCH any of
        the other's things beyond what that run has running itself (`matching`, the game's own
        rule for which mods can change a thing, which a pack's copies are chosen by too): each
        thing is then built with exactly the mods that can shape it that its own run had. The
        check against the run with every mod on stands as before behind every look taken here."""
        for j in jobs:
            j["closure"] = frozenset(j["closure"])
            j["avoid"] = frozenset(m for t in j["tokens"] for m in matching.get(t, ())) - j["closure"]
        bins: list[dict] = []
        for j in sorted(jobs, key=lambda j: (-len(j["avoid"]), -len(j["tokens"]), sorted(j["closure"]), j["owner"], j["tag"])):
            mine = set(j["tokens"])
            for b in bins:
                if (len(b["tokens"]) + len(mine) <= MOST_TOKENS and len(b["mods"] | j["closure"]) <= MOST_MODS
                        and not (j["closure"] & b["avoid"]) and not (b["mods"] & j["avoid"])
                        and not (b["tokens"] & mine) and (j["owner"], j["tag"]) not in b["owners"]):
                    break
            else:
                b = {"jobs": [], "mods": set(), "avoid": set(), "tokens": set(), "owners": set()}
                bins.append(b)
            b["jobs"].append(j)
            b["mods"] |= j["closure"]
            b["avoid"] |= j["avoid"]
            b["tokens"] |= mine
            b["owners"].add((j["owner"], j["tag"]))
        if jobs:
            say(f"  {len(jobs)} runs in {len(bins)} processes")

        def one(b: dict) -> dict:
            def go(js: list[dict]) -> dict:
                groups = [{"owner": j["owner"], "tag": j["tag"], "tokens": sorted(j["tokens"])} for j in js]
                mods = sorted(set().union(*(j["closure"] for j in js)))
                tag = hashlib.md5(json.dumps([mods, groups]).encode()).hexdigest()[:6]
                return self.run(f"{label}_{tag}", mods, groups[0]["owner"], sorted(t for g in groups for t in g["tokens"]),
                                groups=groups)
            r = go(b["jobs"])
            if r["running"] or len(b["jobs"]) == 1:
                return {j["key"]: {t: r["things"][t] for t in j["tokens"] if t in r["things"]} for j in b["jobs"]}
            say(f"  that process did not finish: its {len(b['jobs'])} runs one at a time")
            return {j["key"]: go([j])["things"] for j in b["jobs"]}

        out: dict = {}
        with cf.ThreadPoolExecutor(self.jobs) as ex:
            for got in ex.map(one, sorted(bins, key=lambda b: -len(b["tokens"]))):
                out.update(got)
        return out

    def sharded(self, name: str, mods, tokens: list[str]) -> dict:
        """The same set of mods over many tokens, in several processes."""
        n = self.shards
        shards = [tokens[i::n] for i in range(n) if tokens[i::n]]
        things, failed = {}, []
        with cf.ThreadPoolExecutor(min(n, self.jobs)) as ex:
            for r in ex.map(lambda p: self.run(f"{name}{p[0]}", mods, f"_bake_{name}{p[0]}", p[1]), enumerate(shards)):
                things.update(r["things"])
                failed += r["failed"]
        return {"things": things, "failed": failed}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--packs", required=True, type=Path)
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--work", type=Path, default=REPO / "build_out" / "mod_previews")
    ap.add_argument("--only", default="")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--shards", type=int, default=0,
                    help="processes a shared pass (base, full) is split over; default --jobs. Give the number an "
                         "interrupted bake used to take its finished passes again with another --jobs")
    ap.add_argument("--godot", default=GODOT)
    ap.add_argument("--fresh", action="store_true")
    ap.add_argument("--reuse", action="store_true", help="take finished --reuse runs though the game has new commits")
    ap.add_argument("--base-only", action="store_true")
    ap.add_argument("--one", default="", help="bake this one mod with what it depends on, and no family (bake_one)")
    args = ap.parse_args()
    if args.fresh and args.work.exists():
        shutil.rmtree(args.work)
    args.work.mkdir(parents=True, exist_ok=True)
    args.out.mkdir(parents=True, exist_ok=True)
    if args.reuse:
        say("reusing finished runs whatever the game's commit")
    fam = Family(args.packs.resolve(), args.work.resolve(), args.godot, args.jobs, args.shards,
                 needed_packs(args.packs.resolve(), args.one) if args.one else None)
    if args.reuse:
        fam.game = ""
    everyone = sorted(fam.pack)
    say(f"{len(everyone)} packs")
    with Lock():
        try:
            return bake_one(fam, args.one, args) if args.one else bake(fam, everyone, args)
        finally:
            for d in (PROJECT / "mods").iterdir():
                if d.is_dir() and d.name.startswith("_bake_"):
                    shutil.rmtree(d, ignore_errors=True)
            if not getattr(args, "keep", False):
                take_away(fam)


def take_away(fam: Family) -> None:
    """The written copies go to --work (a run kept there can be packed again) and leave the project."""
    for m in fam.pack:
        d = PROJECT / "mods" / m
        if (d / "menu_copies").is_dir():
            kept = fam.work / "_written" / m
            if kept.exists():
                shutil.rmtree(kept)
            kept.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(d / "menu_copies"), str(kept))
            if not any(d.iterdir()):
                d.rmdir()


def bring_back(fam: Family) -> None:
    for m in fam.pack:
        kept = fam.work / "_written" / m
        d = PROJECT / "mods" / m
        if d.exists():
            raise SystemExit(f"error: {d} exists (a staged mod?); move it away first")
        if kept.is_dir():
            d.mkdir(parents=True)
            shutil.move(str(kept), str(d / "menu_copies"))


def write_pack(fam: Family, out_dir: Path, m: str, copies: list, noop: dict, listed: dict, game_base):
    """`m`'s pack written again with its previews: `copies` [(token, with, closure, row)] and the
    things it only matches. How much the zip grew; None (and an error kept) when a file is missing."""
    src = PROJECT / "mods" / m / "menu_copies"
    names, index, rows, files = [], {}, [], set()
    # Of two copies told apart only by a mod the menu cannot see change the thing, the one made with
    # it first: a game that does not read `not` (0.19.0 and older) takes the first that fits.
    for t, with_, closure, row in sorted(copies, key=lambda x: (x[0], sorted(x[1]), -len(x[2]), sorted(x[2]))):
        # By id: which mods, not which versions of them (ModPreviews.mod_id).
        out = {"token": t, "with": sorted(with_),
               "needs": sorted(closure), "file": row["file"],
               "picture": row.get("picture", ""), "base": game_base(t)}
        if row.get("not"):
            out["not"] = row["not"]
        if row.get("r"):
            out["r"] = 1
        for key in ("c", "l"):
            out[key] = []
            for n in row[key]:
                if n not in index:
                    index[n] = len(names)
                    names.append(n)
                out[key].append(index[n])
        rows.append(out)
        files.add(row["file"])
        if row.get("picture"):
            files.add(row["picture"])
        files.update("parts/" + p for p in row.get("parts", []))
    missing = [f for f in files if not (src / f).is_file()]
    if missing:
        fam.errors.append(f"{m}: written files are missing: {missing[:4]}")
        return None
    manifest = {"format": listed["format"], "twin": listed["twin"], "picture": listed["picture"],
                "mod": fam.version[m], "content": fam.fingerprint[m], "region": listed["region"],
                "names": names, "noop": noop,
                "copies": rows}
    dest = out_dir / f"{m}.zip"
    tmp = dest.with_suffix(".tmp")
    prefix = f"mods/{m}/menu_copies/"
    with zipfile.ZipFile(fam.pack[m]) as old, zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as new:
        for item in old.infolist():
            if not item.filename.startswith(prefix):
                new.writestr(item, old.read(item.filename))
        for f in sorted(files):
            new.write(src / f, prefix + f)
        new.writestr(prefix + "manifest.json", json.dumps(manifest, separators=(",", ":")))
    tmp.replace(dest)
    # Kept beside the runs: what --one carries over when a pack comes back from a build bare.
    kept = fam.work / "_manifests" / f"{m}.json"
    kept.parent.mkdir(parents=True, exist_ok=True)
    kept.write_text(json.dumps(manifest, separators=(",", ":")), encoding="utf-8")
    grew = dest.stat().st_size - fam.pack[m].stat().st_size
    say(f"  {m}: {len(rows)} copies, {len(noop)} things it only matches, +{grew / 1e6:.2f} MB")
    return grew


def needed_packs(packs: Path, mod: str) -> set[str]:
    """`mod` and every mod it depends on, read from the packs' own mod.json (<id>.zip each)."""
    out, todo = set(), [mod]
    while todo:
        m = todo.pop()
        if m in out:
            continue
        z = packs / f"{m}.zip"
        if not z.exists():
            raise SystemExit(f"error: {m} is needed and {z} is not there")
        with zipfile.ZipFile(z) as f:
            data = json.loads(f.read(f"mods/{m}/mod.json"))
        out.add(m)
        todo += [d.split(">=")[0].strip() for d in data.get("dependencies", [])]
    return out


def last_manifest(fam: Family, mod: str) -> dict:
    """The previews manifest `mod` had before this bake: in the zip as given, else the last one written here."""
    try:
        with zipfile.ZipFile(fam.source[mod]) as f:
            return json.loads(f.read(f"mods/{mod}/menu_copies/manifest.json"))
    except KeyError:
        pass
    kept = fam.work / "_manifests" / f"{mod}.json"
    return json.loads(kept.read_text(encoding="utf-8")) if kept.exists() else {}


def bake_one(fam: Family, mod: str, args) -> int:
    """ONE mod's previews, in ONE launch (a second for a mod with dependencies) and no family: the mod with what it depends
    on, against the signatures the game ships (Textures/menu_copies/manifest.json's `s`, the
    very ones the menu compares a copy's `base` to).

    What it leaves out is what only the family can know: a thing this mod and ANOTHER mod shape
    together gets no copy for the pair (the menu builds it when both run, as before), no other
    pack's `noop` list learns of a thing this mod adds, and nothing is checked against a run with
    every mod on. Right for a mod that adds or changes things nothing else shapes; a mod whose
    things others dress is the family bake's."""
    bring_back(fam)
    game = json.loads(GAME_MANIFEST.read_text(encoding="utf-8"))["things"]
    closure = fam.closure([mod])
    below = fam.closure(fam.deps[mod]) if fam.deps[mod] else frozenset()

    def owner_of(token: str) -> str:
        return next((p for p in token.split(":") if p in fam.pack), "")

    # ONE launch: the game walks its pages, keeps what this mod matches or adds, builds those.
    say(f"walk and build ({', '.join(sorted(closure))})")
    listed = fam.run(f"one_{mod}", sorted(closure), mod, "walk", mine=mod)
    if not listed["running"] or fam.errors or listed["failed"]:
        for e in fam.errors + [f"{t}: could not be built" for t in listed["failed"]]:
            say("ERROR " + e)
        return 1
    built = listed["things"]
    mine = sorted(built)
    say(f"  {listed.get('listed', '?')} things in the menu, {len(mine)} of them {mod} matches or adds")
    # What each thing draws before this mod: with only what it depends on, else as the game ships it.
    start = {t: game[t]["s"] for t in mine if t in game and game[t].get("s")}
    shaped_below = set()
    if below:
        under = sorted(t for t in mine if owner_of(t) != mod)
        if under:
            say(f"what it depends on alone ({', '.join(sorted(below))})")
            for t, row in fam.run(f"one_below_{mod}", sorted(below), f"_bake_below_{mod}", under)["things"].items():
                if t in start and row["s"] != start[t]:
                    shaped_below.add(t)
                start[t] = row["s"]
    else:
        # A thing can draw otherwise on this desk than where the game's signatures were taken. Before the
        # mod is said to have changed one of the game's, it is drawn here without the mod.
        under = [t for t in mine if t in start and owner_of(t) != mod and built[t] and built[t]["s"] != start[t]]
        if under:
            say(f"the same without it ({len(under)} things)")
            plain = fam.run(f"one_without_{mod}", [], f"_bake_without_{mod}", under)["things"]
            as_here = [t for t in under if t in plain and plain[t]["s"] == built[t]["s"]]
            for t in as_here:
                start[t] = built[t]["s"]
            say(f"  {len(as_here)} of them draw the same: this desk's, not the mod's")

    def game_base(t: str) -> str:
        return str(game[t].get("s", "")) if t in game else ""

    copies, noop, left = [], {}, []
    for t in mine:
        row = built.get(t)
        owner = owner_of(t)
        if row is None:
            left.append(f"{t}: not built")
        elif owner == mod:
            copies.append((t, frozenset([mod]), closure, row))
        elif t not in start:
            left.append(f"{t}: not the game's and not this mod's, nothing to compare it with")
        elif row["s"] == start[t]:
            noop[t] = game_base(t)
        elif owner or t in shaped_below:
            # Shaped by this mod ON TOP of another: which mods the copy is `with` is the family's to say.
            left.append(f"{t}: {owner or 'a mod it depends on'} shapes it too")
        else:
            copies.append((t, frozenset([mod]), closure, row))
    for line in left:
        say(f"  NOT BAKED {line} (the menu builds it; the family bake can)")
    # What only the family could see is carried over from the last bake: the things OTHER mods
    # add that this one matches and leaves alone. Without them, running this mod beside another
    # would have the menu refuse the other's copy of each such thing and build it.
    before = last_manifest(fam, mod)
    # Every one this run did not build: the things other mods add, and the few of the game's own
    # this mod is only seen to match once the thing is BUILT (its row names its classes; the
    # walk has no row yet), which the family's every-mod pass found.
    carried = {t: s for t, s in before.get("noop", {}).items() if t not in built}
    noop.update(carried)
    pairs = sum(1 for r in before.get("copies", []) if r.get("with") != [mod])
    say(f"  carried over from the last bake: {len(carried)} things it only matches that this run did not build"
        + (f"; {pairs} copies it had made together with other mods are NOT (the family bake's)" if pairs else "")
        + ("" if before else " (no earlier manifest: none known)"))
    say("write")
    write_pack(fam, args.out, mod, copies, noop, listed, game_base)
    for e in fam.errors:
        say("ERROR " + e)
    return 1 if fam.errors else 0


def bake(fam: Family, everyone: list[str], args) -> int:
    bring_back(fam)
    game = json.loads(GAME_MANIFEST.read_text(encoding="utf-8"))
    game_tokens = set(game["things"])

    say("list")
    listed = fam.run("list", everyone, "_bake_list", "walk", list_only=True)
    tokens = sorted(set(listed["things"]) | game_tokens)
    say(f"  {len(tokens)} things, {len(set(tokens) - game_tokens)} of them the mods' own")

    def named_owner(token: str) -> str:
        return next((p for p in token.split(":") if p in fam.pack), "")

    say("base")
    plain = sorted(t for t in tokens if not named_owner(t))
    base = fam.sharded("base", [], plain)
    base_sig = {t: r["s"] for t, r in base["things"].items()}
    changed = 0
    for t, row in game["things"].items():
        if t in base_sig and row.get("s") != base_sig[t]:
            row["s"] = base_sig[t]
            changed += 1
    if changed:
        GAME_MANIFEST.write_text(json.dumps(game, separators=(",", ":"), ensure_ascii=False), encoding="utf-8",
                                 newline="\n")
        say(f"  wrote {changed} signatures into the game's manifest")
    if args.base_only:
        return 0

    say("full")
    full = fam.sharded("full", everyone, tokens)

    def game_base(t: str) -> str:
        return base_sig.get(t, "") if t in game_tokens else ""

    # ── alone ──
    say("alone")
    matching = {t: set(r["matching"]) for t, r in full["things"].items()}
    for t in matching:
        if named_owner(t):
            matching[t].add(named_owner(t))

    # A mod can change a thing by a way the menu's own rule does not match (a board's model inside a
    # cabinet, a memory cartridge whose tile is named after its family). What the thing loads names it.
    # Here it counts as matching, so every run below treats it as one; in a pack it is never in `with`
    # (the menu would not put it there) but in `needs`, or in `not`.
    hidden: dict[str, set[str]] = defaultdict(set)
    for t, r in full["things"].items():
        loaded = {p.split("/")[3] for k in ("l", "f") for p in r.get(k, []) if p.startswith("res://mods/")}
        # What a matching mod depends on always runs with it: nothing to find out.
        known = fam.closure(matching[t])
        hidden[t] = {m for m in loaded if m in fam.pack} - known
        matching[t] |= hidden[t]
    say(f"  {sum(1 for h in hidden.values() if h)} things load from a mod that does not match them")

    def can_exist(t: str, mods: frozenset[str]) -> bool:
        return not named_owner(t) or named_owner(t) in mods

    alone_tokens = {m: sorted(t for t in matching if m in matching[t] and can_exist(t, fam.closure([m])))
                    for m in everyone}
    alone: dict[str, dict] = fam.merged("alone", [
        {"key": m, "closure": fam.closure([m]), "owner": m, "tag": "", "tokens": alone_tokens[m]}
        for m in everyone if alone_tokens[m]], matching)

    # A look: what one set of mods (closed under dependencies) makes of one thing.
    looks: dict[tuple[str, frozenset[str]], tuple[str, dict]] = {}   # -> (carrier, report row)
    for m, things in alone.items():
        for t, row in things.items():
            looks[(t, fam.closure([m]))] = (m, row)

    def start_sig(t: str) -> str:
        owner = named_owner(t)
        if not owner:
            return base_sig.get(t, "")
        got = looks.get((t, fam.closure([owner])))
        return got[1]["s"] if got else ""

    # Which mods shape each thing: those that alone draw it otherwise than it starts.
    shaping: dict[str, set[str]] = {}
    for t in matching:
        owner = named_owner(t)
        e = {owner} if owner else set()
        for m in matching[t]:
            got = looks.get((t, fam.closure([m])))
            if got and m != owner and got[1]["s"] != start_sig(t):
                # What it depends on may be what changed it, and not the mod itself.
                below = fam.closure(fam.deps[m]) if fam.deps[m] else frozenset()
                under = [looks[(t, fam.closure([d]))][1]["s"] for d in below if (t, fam.closure([d])) in looks]
                if got[1]["s"] not in under:
                    e.add(m)
        shaping[t] = e

    def closed_subsets(t: str):
        """Every set of running mods that can shape `t`, as (shaping mods in it, the closure to run)."""
        e = sorted(shaping[t])
        owner = named_owner(t)
        sizes = range(1, len(e) + 1) if len(e) <= MOST_SUBSETS else [1, len(e)]
        seen = set()
        for n in sizes:
            for combo in itertools.combinations(e, n):
                if owner and owner not in fam.closure(combo):
                    combo = combo + (owner,)
                closure = fam.closure(combo)
                with_ = frozenset(m for m in e if m in closure)
                if with_ in seen:
                    continue
                seen.add(with_)
                yield with_, closure

    def carrier_of(t: str, with_: frozenset[str]) -> str:
        # Copies told apart by a mod the menu cannot see have an order (write_pack), so one pack holds them.
        owner = named_owner(t)
        return owner if hidden[t] and owner in with_ else max(with_)

    def sets_needed() -> dict:
        need = defaultdict(list)
        for t in shaping:
            for with_, closure in closed_subsets(t):
                if (t, closure) not in looks:
                    need[closure].append((t, carrier_of(t, with_)))
        return need

    def run_sets(label: str) -> None:
        need = sets_needed()
        say(f"{label}: {len(need)} sets of mods, {sum(len(v) for v in need.values())} things")
        jobs = []
        for closure, items in need.items():
            by_carrier = defaultdict(list)
            for t, carrier in items:
                by_carrier[carrier].append(t)
            for carrier, ts in by_carrier.items():
                tag = "_" + hashlib.md5(",".join(sorted(closure)).encode()).hexdigest()[:6]
                jobs.append((closure, carrier, sorted(ts), tag))
        got = fam.merged("set", [{"key": (j[0], j[1]), "closure": j[0], "owner": j[1], "tag": j[3], "tokens": j[2]}
                                 for j in jobs], matching)
        for (closure, carrier), things in got.items():
            for t, row in things.items():
                looks[(t, closure)] = (carrier, row)

    run_sets("sets")

    # ── the check: with everything running, each thing must draw what was chosen for it ──
    def expected(t: str) -> str:
        e = shaping[t]
        if not e:
            return base_sig.get(t, "")
        got = looks.get((t, fam.closure(e)))
        return got[1]["s"] if got else "?"

    def wrong() -> list[str]:
        return sorted(t for t in shaping if expected(t) != full["things"][t]["s"])

    # A mod that changes a thing only once another has (it hooks the other's parts) shows
    # in no run alone. Each matching mod is tried on top of those known to shape it.
    for round_ in range(2):
        bad = wrong()
        say(f"check {round_ + 1}: {len(bad)} of {len(shaping)} do not yet draw as with every mod running")
        trial = defaultdict(list)
        for t in bad:
            for m in sorted(matching[t] - shaping[t]):
                closure = fam.closure(shaping[t] | {m})
                if (t, closure) not in looks:
                    trial[closure].append(t)
        if not trial:
            break
        say(f"  trying {len(trial)} more sets")
        trials = []
        for closure, ts in trial.items():
            tag = "_" + hashlib.md5(",".join(sorted(closure)).encode()).hexdigest()[:6]
            trials.append({"key": closure, "closure": closure, "owner": f"_bake_try{tag}", "tag": tag, "tokens": sorted(ts)})
        tried = {}
        for closure, things in fam.merged("try", trials, matching).items():
            for t, row in things.items():
                tried[(t, closure)] = row["s"]
        for t in bad:
            now = expected(t)
            for m in sorted(matching[t] - shaping[t]):
                got = tried.get((t, fam.closure(shaping[t] | {m})))
                if got and got != now:
                    say(f"  {t}: {m} changes it once {', '.join(sorted(shaping[t])) or 'nothing'} has")
                    shaping[t].add(m)
        run_sets("  sets")
    # Still wrong, and no file says why (a mod's sizes, not its model): the one mod behind it is hunted by halves.
    def hunt(t: str) -> str:
        have = fam.closure(shaping[t])
        rest = [m for m in everyone if m not in have]

        def draws_it(some: list[str]) -> bool:
            mods = sorted(fam.closure(shaping[t] | set(some)))
            name = "hunt_" + hashlib.md5((t + "|" + ",".join(mods)).encode()).hexdigest()[:8]
            got = fam.run(name, mods, "_bake_hunt", [t])["things"].get(t)
            return bool(got) and got["s"] == full["things"][t]["s"]

        while len(rest) > 1:
            half = rest[:len(rest) // 2]
            rest = half if draws_it(half) else rest[len(rest) // 2:]
        return rest[0] if rest and draws_it(rest) else ""

    for t in wrong():
        if t not in listed["things"]:
            continue
        m = hunt(t)
        say(f"  {t}: " + (f"{m} changes it, found by halves" if m else "no one mod accounts for it"))
        if m:
            if m not in matching[t]:
                hidden[t].add(m)
                matching[t].add(m)
            shaping[t].add(m)
    run_sets("  found")
    bad = set(wrong())
    for t in sorted(bad):
        say(f"  NOT BAKED {t}: with every mod {full['things'][t]['s']}, chosen {expected(t)} "
            f"(shaped by {', '.join(sorted(shaping[t])) or 'no mod'}; matched by {len(matching[t])})")

    # ── write ──
    # The game's own things the menu offers only with some mod running (a lead for a
    # socket only a mod's console has): no pack's to ship. The game's ship step takes
    # this list (DevTools/room/menu_extra_tokens.json).
    extras = sorted(t for t in shaping if t not in game_tokens and not shaping[t] and t not in bad)
    if extras:
        (fam.work / "game_extras.json").write_text(json.dumps(extras), encoding="utf-8")
        say(f"{len(extras)} things are the game's own and it ships no copy of them "
            f"({fam.work / 'game_extras.json'}): {', '.join(extras)}")
    say("write")
    only = {x for x in args.only.split(",") if x}
    copies, noops = defaultdict(list), defaultdict(dict)
    for t in shaping:
        if t in bad:
            continue
        for m in matching[t] - shaping[t]:
            noops[m][t] = game_base(t)
        for with_, closure in closed_subsets(t):
            got = looks.get((t, closure))
            if not got:
                continue
            carrier, row = got
            if carrier not in with_:
                continue
            unseen = shaping[t] & hidden[t]
            if unseen:
                if carrier != carrier_of(t, with_):
                    fam.errors.append(f"{t}: its copy with {', '.join(sorted(with_))} is in {carrier}'s folder")
                    continue
                row = dict(row, **{"not": sorted(unseen - closure)})
            copies[carrier].append((t, with_ - hidden[t], closure, row))
    total = 0
    for m in everyone:
        if only and m not in only:
            continue
        grew = write_pack(fam, args.out, m, copies[m], noops[m], listed, game_base)
        if grew is not None:
            total += grew
    say(f"packs grew {total / 1e6:.1f} MB in all; {len(bad)} things not baked")
    failed = sorted(set(full["failed"]))
    if failed:
        say(f"{len(failed)} things could not be built at all: {', '.join(failed[:20])}")
    for e in fam.errors:
        say("ERROR " + e)
    return 1 if fam.errors else 0


if __name__ == "__main__":
    sys.exit(main())
