#!/usr/bin/env python3
"""Build a RetroXR Linux AppImage (x86_64) from this checkout, in one command.

    python Tools/build_appimage.py
    python Tools/build_appimage.py --steps export,package      # skip the engine, the C++ and the import
    python Tools/build_appimage.py --godot ~/Godot/Godot_v4.8-retroxr_linux.x86_64
    python Tools/build_appimage.py --name RetroXR-arcade-test.AppImage --smoke

The same steps `release.yml` runs for its Linux x86_64 job, so a local AppImage is
the one CI would make:

  engine   RetroXR's Godot 4.8 at Tools/engine/ENGINE_COMMIT: its release template (and the
           editor, when none is installed) is fetched, built and installed once
  build    the Linux GDExtensions, template_release (Tools/build.py)
  import   Godot imports the project and fails on any script or shader error
  export   the "Linux" preset -> build_out/RetroXR.x86_64 (pck embedded) + libSDL3
  package  an AppDir (hardlinks, so no second copy of a 400 MB binary) -> appimagetool

Output: build_out/RetroXR-linux-x86_64-<version>.AppImage (build_out/ is gitignored).

What it takes care of, because each one cost a build once:

  * Git LFS. Without it the GLBs are 130-byte pointer files and the build has no console
    or cartridge models. It checks, and pulls (--no-lfs to refuse instead).
  * Disk space. The export is ~400 MB, the AppImage ~180 MB, the import cache ~0.5 GB.
    It stops before starting if there is less than --min-free-gb (default 3) free.
  * libstdc++.a. A distro without the static libstdc++ (Fedora: libstdc++-static) cannot
    link with godot-cpp's default, so it is detected and `use_static_cpp=no` passed; the
    AppImage then uses the host's libstdc++.
  * libvlc.so. vlc-godot links the SYSTEM libvlc, which needs the development symlink
    (Fedora: vlc-devel). When only the runtime library is installed, a stub directory is
    made and extensions/vlc-godot/SConscript patched for the duration of the build, then RESTORED
    (--no-vlc-stub to refuse; installing vlc-devel is the real fix).

At run time the AppImage needs the host's libvlc (vlc-libs) and GL/Vulkan libraries; it
bundles libSDL3.so.0 from extensions/libretro-godot/external. FUSE is not required: appimagetool runs
with --appimage-extract-and-run, and so can the result (APPIMAGE_EXTRACT_AND_RUN=1).
"""

from __future__ import annotations

import argparse
import mmap
import os
import platform
import re
import shutil
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
PROJECT = REPO / "RetroXR"
BUILD_OUT = REPO / "build_out"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "retroxr-appimage"
APPIMAGETOOL_URL = ("https://github.com/AppImage/AppImageKit/releases/download/"
                    "continuous/appimagetool-x86_64.AppImage")
BINARY_NAME = "RetroXR.x86_64"
STEPS = ("engine", "build", "import", "export", "package")

# What the import pass may print without it being our change: no OpenXR runtime, the
# GDExtension paths of other platforms, no .NET SDK, the XR staging shim.
IMPORT_NOISE = ("xrCreateInstance", ".NET Sdk", "xr_staging_shim")
IMPORT_ERRORS = re.compile(
    r"SCRIPT ERROR|Parse Error|SHADER ERROR|Failed to load|Failed to instantiate")

# A file known to be an LFS-tracked model: a pointer file (not smudged) starts with this.
LFS_PROBE = PROJECT / "imported-assets/consoles/nes/nes_console.glb"
LFS_MAGIC = b"version https://git-lfs"


def say(msg: str) -> None:
    print(f"[appimage] {msg}", flush=True)


def die(msg: str) -> "None":
    print(f"[appimage] ERROR: {msg}", file=sys.stderr, flush=True)
    sys.exit(1)


def run(cmd: list[str], *, cwd: Path = REPO, env: dict | None = None,
        log: Path | None = None, check: bool = True) -> subprocess.CompletedProcess:
    """Run a command, streaming to `log` when given (the import pass is very chatty)."""
    say("$ " + " ".join(str(c) for c in cmd))
    full_env = dict(os.environ, **(env or {}))
    # scons is installed with `pip install --user` / `uv tool install`, which put it in
    # ~/.local/bin: not always on PATH, and Tools/build.py wants it there.
    local_bin = str(Path.home() / ".local/bin")
    if local_bin not in full_env.get("PATH", "").split(os.pathsep):
        full_env["PATH"] = local_bin + os.pathsep + full_env.get("PATH", "")
    if log is not None:
        log.parent.mkdir(parents=True, exist_ok=True)
        with log.open("wb") as fh:
            proc = subprocess.run(cmd, cwd=cwd, env=full_env, stdout=fh,
                                  stderr=subprocess.STDOUT)
    else:
        proc = subprocess.run(cmd, cwd=cwd, env=full_env)
    if check and proc.returncode != 0:
        die(f"command failed (exit {proc.returncode}): {' '.join(str(c) for c in cmd)}"
            + (f"\n          log: {log}" if log else ""))
    return proc


# ── preconditions ───────────────────────────────────────────────────────────────

def check_platform() -> None:
    if platform.system() != "Linux" or platform.machine() not in ("x86_64", "AMD64"):
        die("this builds the x86_64 Linux AppImage and must run on Linux x86_64 "
            "(CI's linux-arm64 job makes a tarball, not an AppImage)")


def check_space(min_gb: float) -> None:
    for where in (REPO, CACHE.parent):
        free = shutil.disk_usage(where).free / 2**30
        if free < min_gb:
            die(f"only {free:.1f} GB free on the disk holding {where}; the build wants "
                f"{min_gb:g} GB (--min-free-gb to change it). Free some space first: a "
                f"disk that fills mid-export leaves a half-written package.")


def godot_version(godot: str) -> str:
    """What `godot --version` prints, e.g. `4.8.stable.custom_build.a76bd8e47` (ours) or
    `4.8.stable.official.<hash>` (CI's); empty when it cannot be run."""
    try:
        out = subprocess.run([godot, "--headless", "--version"], capture_output=True,
                             text=True, timeout=60).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""
    lines = [ln.strip() for ln in out.splitlines() if re.match(r"^\d+\.\d+", ln.strip())]
    return lines[-1] if lines else ""


def split_version(version: str) -> tuple[str, str, str]:
    """(template folder, build name, short hash) of a `--version` string. The folder is
    Godot's VERSION_FULL_CONFIG, the name the editor looks its export templates up by:
    everything before the build name (and the hash, when the build knew it)."""
    fields = version.split(".")
    short = ""
    if len(fields) > 3 and re.fullmatch(r"[0-9a-f]{7,40}", fields[-1]):
        short = fields.pop()
    build = fields.pop() if len(fields) > 2 else ""
    return ".".join(fields), build, short


def editor_problem(godot: str) -> str:
    """Why `godot` cannot import or export this project, or "" when it can. Warns (and
    accepts) when it is a usable 4.8 that is not built at ENGINE_COMMIT."""
    version = godot_version(godot)
    if not version:
        return "`--version` printed no version"
    folder, build, short = split_version(version)
    if not folder.startswith("4.8."):
        return f"it is {version}: the project is on Godot 4.8 (a 4.7 refuses every .gdextension)"
    if folder == "4.8.rc1" and build == "official":
        return (f"it is {version}: RC 1 saves text scenes as format=5, which upstream "
                f"reverted and RetroXR's engine cannot read")
    commit = engine_commit()
    if not (build == "custom_build" and short and commit.startswith(short)):
        say(f"note: {godot} is {version}, not RetroXR's editor at {commit[:9]}; it can "
            f"import and export (CI's release job uses the official 4.8), but the "
            f"export template is what must be ours")
    return ""


def find_godot(explicit: str | None) -> str | None:
    """A usable Godot 4.8: --godot, then $GODOT (either one refused loudly when it is
    not usable), then ~/Godot, ~/Applications, ~/.local/bin and PATH (unusable ones
    skipped). None when there is none."""
    for given, what in ((explicit, "--godot"), (os.environ.get("GODOT"), "$GODOT")):
        if not given:
            continue
        if not Path(given).is_file():
            die(f"{what}: no such file: {given}")
        problem = editor_problem(given)
        if problem:
            die(f"{what} {given}: {problem}")
        return given
    home = Path.home()
    candidates: list[Path] = []
    for folder in (home / "Godot", home / "Applications", home / ".local/bin"):
        if folder.is_dir():
            # the project is on RetroXR's own 4.8 editor; a 4.7 refuses every .gdextension
            candidates += sorted(folder.glob("Godot_v4.8*linux*x86_64"), reverse=True)
    for name in ("godot", "godot4"):
        found = shutil.which(name)
        if found:
            candidates.append(Path(found))
    for c in candidates:
        if not c.is_file():
            continue
        problem = editor_problem(str(c))
        if problem:
            say(f"skipping {c}: {problem}")
            continue
        return str(c)
    return None


# ── engine ──────────────────────────────────────────────────────────────────────
# The project runs on RetroXR's own Godot 4.8 (github.com/RetroXR/godot at the commit in
# Tools/engine/ENGINE_COMMIT), and an export needs the matching release template. Nothing
# of the engine is committed, so this step fetches that commit, builds it the way
# release.yml's `engine` job does (linuxbsd template_release) and installs it where the
# EDITOR that exports looks for export templates: the folder is named after that editor's
# version (`4.8.stable` for ours and for the official 4.8 CI exports with), so the
# template goes in by the editor's `--version`, never the engine source's. A template
# already built for the commit is kept, and copied across when another editor wants it.

ENGINE_REPO = "https://github.com/RetroXR/godot"
ENGINE_COMMIT_FILE = REPO / "Tools/engine/ENGINE_COMMIT"
TEMPLATE_ROOT = Path.home() / ".local/share/godot/export_templates"
TEMPLATE_NAME = "linux_release.x86_64"
TEMPLATE_STAMP = ".retroxr_engine_commit"


def engine_commit() -> str:
    return ENGINE_COMMIT_FILE.read_text().strip()


def engine_dir() -> Path:
    return Path(os.environ.get("RETROXR_GODOT_DIR") or Path.home() / "godot")


def engine_version(src: Path) -> str:
    """The template folder an editor built from `src` would use: its VERSION_FULL_CONFIG,
    major.minor[.patch].status + module_config (which carries its own leading dot)."""
    fields = dict(re.findall(r'^(\w+)\s*=\s*"?([^"\n]*)"?\s*$',
                             (src / "version.py").read_text(), re.MULTILINE))
    out = f"{fields['major']}.{fields['minor']}"
    if fields.get("patch", "0") != "0":
        out += f".{fields['patch']}"
    return out + f".{fields['status']}" + fields.get("module_config", "")


def template_ok(commit: str, folder: str) -> bool:
    """Is a release template for `commit` installed in export_templates/<folder>?"""
    d = TEMPLATE_ROOT / folder
    stamp = d / TEMPLATE_STAMP
    return ((d / TEMPLATE_NAME).is_file() and stamp.is_file()
            and stamp.read_text().strip() == commit)


def stamped_template(commit: str) -> Path | None:
    """A template built for `commit` in any 4.8* folder (to copy, not rebuild)."""
    for d in sorted(TEMPLATE_ROOT.glob("4.8*")):
        if template_ok(commit, d.name):
            return d / TEMPLATE_NAME
    return None


def install_template(binary: Path, folder: str, commit: str) -> None:
    dest = TEMPLATE_ROOT / folder
    dest.mkdir(parents=True, exist_ok=True)
    shutil.copy2(binary, dest / TEMPLATE_NAME)
    (dest / TEMPLATE_NAME).chmod(0o755)
    (dest / "version.txt").write_text(folder + "\n")
    (dest / TEMPLATE_STAMP).write_text(commit + "\n")
    say(f"installed {dest / TEMPLATE_NAME} (engine {commit[:9]})")


def fetch_engine(commit: str) -> Path:
    src = engine_dir()
    git = ["git", "-C", str(src)]

    def out(*args: str) -> str:
        return subprocess.run(git + list(args), capture_output=True, text=True).stdout.strip()

    fresh = not (src / ".git").exists()
    if fresh:
        say(f"fetching the engine at {commit[:9]} into {src} (shallow, no history)")
        src.mkdir(parents=True, exist_ok=True)
        run(["git", "init", "-q", str(src)])
    if out("rev-parse", "HEAD") != commit:
        if out("status", "--porcelain", "--untracked-files=no"):
            die(f"{src} has local changes and is not at engine commit {commit[:9]}; "
                f"commit or stash them, or point $RETROXR_GODOT_DIR at another checkout")
        have = subprocess.run(git + ["cat-file", "-e", f"{commit}^{{commit}}"],
                              capture_output=True).returncode == 0
        if not have:
            # By URL, not a remote name (an engine clone's remotes are its owner's), and
            # shallow only in a clone that already is: --depth would cut a full one's history.
            shallow = fresh or out("rev-parse", "--is-shallow-repository") == "true"
            run(git + ["fetch", "-q"] + (["--depth", "1"] if shallow else [])
                + [ENGINE_REPO, commit])
        branch = out("symbolic-ref", "--short", "-q", "HEAD")
        if branch:
            say(f"{src}: leaving branch {branch} for engine commit {commit[:9]} "
                f"(detached; `git -C {src} checkout {branch}` to go back)")
        run(git + ["checkout", "-q", commit])
    if out("rev-parse", "HEAD") != commit:
        die(f"{src} is not at engine commit {commit}")
    return src


def scons_cmd() -> str:
    found = shutil.which("scons") or str(Path.home() / ".local/bin/scons")
    if not Path(found).exists():
        die("scons not found (uv tool install scons, or pip install --user scons)")
    return found


def engine_scons(src: Path, target: str, jobs: int) -> Path:
    """Build `target` (template_release / editor) of the engine; returns the binary."""
    cmd = [scons_cmd(), "platform=linuxbsd", f"target={target}", "arch=x86_64",
           "production=yes", "etcpak_export_templates=yes", f"-j{jobs}"]
    if not shutil.which("wayland-scanner"):
        say("WARNING: no wayland-scanner (libwayland-bin / wayland-devel): building with "
            "wayland=no, so this build is X11-only, unlike CI's")
        cmd.append("wayland=no")
    run(cmd, cwd=src)
    built = sorted((src / "bin").glob(f"godot.linuxbsd.{target}.x86_64*"))
    built = [b for b in built if b.suffix not in (".o", ".a")]
    if not built:
        die(f"scons finished but {src / 'bin'} holds no godot.linuxbsd.{target}.x86_64")
    return built[0]


def step_engine(jobs: int, editor: str | None, want_editor: bool) -> str | None:
    """Make sure the release template for ENGINE_COMMIT is where `editor` looks for it,
    building the engine only when no template for the commit exists anywhere. With no
    editor and `want_editor`, builds RetroXR's editor too. Returns the editor."""
    commit = engine_commit()
    build_editor = editor is None and want_editor
    folder = split_version(godot_version(editor))[0] if editor else None
    if not build_editor:
        if folder and template_ok(commit, folder):
            say(f"engine {commit[:9]}: export template already in {TEMPLATE_ROOT / folder}")
            return editor
        have = stamped_template(commit)
        if have and folder:
            say(f"engine {commit[:9]}: copying the template built for it into {folder}, "
                f"where {editor} looks")
            install_template(have, folder, commit)
            return editor
        if have and not folder:
            say(f"engine {commit[:9]}: export template already installed ({have.parent})")
            return editor
    src = fetch_engine(commit)
    if build_editor:
        say(f"building RetroXR's editor ({commit[:9]}); this takes a while")
        binary = engine_scons(src, "editor", jobs)
        target = Path.home() / "Godot" / "Godot_v4.8-retroxr_linux.x86_64"
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(binary, target)
        target.chmod(0o755)
        say(f"installed the editor at {target}")
        editor = str(target)
        folder = split_version(godot_version(editor))[0]
    folder = folder or engine_version(src)
    if not template_ok(commit, folder):
        have = stamped_template(commit)
        if have:
            install_template(have, folder, commit)
        else:
            say(f"building the engine's linux release template ({commit[:9]}); this takes "
                f"a while (LTO, production=yes) and ~4 GB of disk")
            install_template(engine_scons(src, "template_release", jobs), folder, commit)
    return editor


def check_templates(godot: str) -> None:
    commit = engine_commit()
    folder = split_version(godot_version(godot))[0]
    if not template_ok(commit, folder):
        die(f"no export template for engine {commit[:9]} in {TEMPLATE_ROOT / folder}, "
            f"where {godot} looks: run the `engine` step (it is part of the default steps)")


def check_export_engine(binary: Path) -> None:
    """The export runs our engine: the commit's short hash is in the binary, as
    release.yml checks of every export."""
    short = engine_commit()[:9]
    with binary.open("rb") as fh, mmap.mmap(fh.fileno(), 0, access=mmap.ACCESS_READ) as mm:
        if mm.find(short.encode()) < 0:
            die(f"{binary.name} does not run RetroXR's engine ({short} is not in it): the "
                f"export template is not ours")
    say(f"engine {short} in the export")


def ensure_lfs(allow_pull: bool) -> None:
    if not LFS_PROBE.exists():
        return
    if not LFS_PROBE.read_bytes()[:len(LFS_MAGIC)] == LFS_MAGIC:
        return
    if not allow_pull:
        die("the GLBs are Git LFS pointers (run `git lfs pull`): a build without them has "
            "no console or cartridge models")
    say("the GLBs are LFS pointers; pulling them (about 250 MB)")
    run(["git", "lfs", "pull"])
    if LFS_PROBE.read_bytes()[:len(LFS_MAGIC)] == LFS_MAGIC:
        die("git lfs pull ran but the GLBs are still pointers (is git-lfs installed?)")


# ── build ───────────────────────────────────────────────────────────────────────

def has_static_libstdcxx() -> bool:
    cxx = shutil.which("g++") or shutil.which("c++")
    if not cxx:
        return True
    out = subprocess.run([cxx, "-print-file-name=libstdc++.a"], capture_output=True,
                         text=True).stdout.strip()
    return os.path.isabs(out) and os.path.exists(out)


def libvlc_dev_present() -> bool:
    cc = shutil.which("gcc") or shutil.which("cc")
    if not cc:
        return True
    out = subprocess.run([cc, "-print-file-name=libvlc.so"], capture_output=True,
                         text=True).stdout.strip()
    return os.path.isabs(out) and os.path.exists(out)


def make_vlc_stub() -> Path | None:
    """A directory holding libvlc.so -> the runtime library, for linking only."""
    stub = CACHE / "vlcstub"
    found: dict[str, Path] = {}
    for libdir in ("/usr/lib64", "/usr/lib/x86_64-linux-gnu", "/usr/lib"):
        for name in ("libvlc", "libvlccore"):
            for cand in sorted(Path(libdir).glob(f"{name}.so.*")):
                found.setdefault(name, cand)
    if "libvlc" not in found:
        return None
    stub.mkdir(parents=True, exist_ok=True)
    for name, target in found.items():
        link = stub / f"{name}.so"
        if link.is_symlink() or link.exists():
            link.unlink()
        link.symlink_to(target)
    return stub


class VlcLinkPatch:
    """Point vlc-godot's Linux link at `stub` for the duration of a build, then restore.

    A context manager so an interrupted build cannot leave the SConscript changed."""

    SCONSCRIPT = REPO / "extensions" / "vlc-godot" / "SConscript"
    NEEDLE = "    env.Append(LIBS=['vlc'])\n"

    def __init__(self, stub: Path) -> None:
        self.stub = stub
        self.original = ""

    def __enter__(self) -> "VlcLinkPatch":
        self.original = self.SCONSCRIPT.read_text()
        first = self.original.index(self.NEEDLE)
        patched = (self.original[:first] + self.NEEDLE
                   + f"    env.Append(LIBPATH=['{self.stub}'])\n"
                   + self.original[first + len(self.NEEDLE):])
        self.SCONSCRIPT.write_text(patched)
        say(f"vlc-godot linked against the runtime libvlc through {self.stub} "
            f"(SConscript patched for this build, restored after)")
        return self

    def __exit__(self, *exc: object) -> None:
        self.SCONSCRIPT.write_text(self.original)


def step_build(jobs: int, allow_vlc_stub: bool) -> None:
    extra: list[str] = []
    if not has_static_libstdcxx():
        say("no static libstdc++ here: linking dynamically (use_static_cpp=no)")
        extra.append("use_static_cpp=no")
    cmd = [sys.executable, str(REPO / "Tools/build.py"), "linux", "--target", "release",
           "--jobs", str(jobs)]
    if extra:
        cmd += ["--"] + extra
    if not libvlc_dev_present():
        stub = make_vlc_stub() if allow_vlc_stub else None
        if stub is None:
            say("WARNING: no libvlc development link (install vlc-devel); vlc-godot will "
                "fail to link and the video player will be missing")
            run(cmd, check=False)
            return
        with VlcLinkPatch(stub):
            run(cmd)
        return
    run(cmd)


# ── import / export ─────────────────────────────────────────────────────────────

def step_import(godot: str) -> None:
    CACHE.mkdir(parents=True, exist_ok=True)
    base = [godot, "--headless", "--path", str(PROJECT)]
    # See release.yml: `--import` is the only mode that waits for the scan, and only the
    # last --editor pass is an oracle for script errors.
    run(base + ["--import"], log=CACHE / "import.log", check=False)
    run(base + ["--editor", "--quit"], log=CACHE / "editor1.log", check=False)
    run(base + ["--editor", "--quit"], log=CACHE / "editor2.log", check=False)
    text = (CACHE / "editor2.log").read_text(errors="replace")
    errors = [ln for ln in text.splitlines()
              if IMPORT_ERRORS.search(ln) and not any(n in ln for n in IMPORT_NOISE)]
    if errors:
        print("\n".join(errors[:25]))
        die(f"the import reported {len(errors)} script/shader error(s) "
            f"(full log: {CACHE / 'editor2.log'})")
    say("import clean")


def step_export(godot: str) -> None:
    BUILD_OUT.mkdir(exist_ok=True)
    target = BUILD_OUT / BINARY_NAME
    if target.exists():
        target.unlink()
    run([godot, "--headless", "--path", str(PROJECT), "--export-release", "Linux",
         str(target)], log=CACHE / "export.log")
    if not target.is_file() or target.stat().st_size < 50 * 2**20:
        die(f"the export did not produce a usable {target.name} (log: {CACHE / 'export.log'})")
    check_export_engine(target)
    # The extension links SDL3 by soname with no rpath, and many distros package none:
    # $ORIGIN finds it beside the executable.
    sdl3 = REPO / "extensions/libretro-godot/external/SDL3/lib/linux-x64/libSDL3.so.0"
    if not sdl3.is_file():
        die(f"missing {sdl3}")
    shutil.copy2(sdl3, BUILD_OUT / sdl3.name)
    say(f"exported {target} ({target.stat().st_size / 2**20:.0f} MB)")


# ── package ─────────────────────────────────────────────────────────────────────

def fetch_appimagetool() -> Path:
    tool = CACHE / "appimagetool"
    if tool.is_file():
        return tool
    CACHE.mkdir(parents=True, exist_ok=True)
    say(f"downloading appimagetool to {tool}")
    urllib.request.urlretrieve(APPIMAGETOOL_URL, tool)
    tool.chmod(0o755)
    return tool


def project_icon() -> Path:
    icon = PROJECT / "Textures/app_icon.png"
    if icon.is_file():
        return icon
    for cand in sorted((PROJECT / "Textures").glob("app_icon*.png")):
        return cand
    die("no app icon found under RetroXR/Textures")


def link_or_copy(src: Path, dst: Path) -> None:
    try:
        os.link(src, dst)
    except OSError:
        shutil.copy2(src, dst)


def step_package(out_name: str) -> Path:
    exported = BUILD_OUT / BINARY_NAME
    if not exported.is_file():
        die(f"{exported} is missing: run the export step first")
    tool = fetch_appimagetool()
    appdir = CACHE / "AppDir"
    if appdir.exists():
        shutil.rmtree(appdir)
    bindir = appdir / "usr/bin"
    bindir.mkdir(parents=True)
    for f in BUILD_OUT.iterdir():
        if f.is_file() and f.suffix not in (".apk", ".AppImage"):
            link_or_copy(f, bindir / f.name)
    (appdir / "retroXR.desktop").write_text(
        "[Desktop Entry]\nName=RetroXR\nExec=AppRun\nType=Application\n"
        "Categories=Game;Emulator;\nIcon=retroXR\n")
    apprun = appdir / "AppRun"
    apprun.write_text(
        '#!/bin/bash\nHERE="$(dirname "$(readlink -f "$0")")"\ncd "$HERE/usr/bin"\n'
        f'exec "./{BINARY_NAME}" "$@"\n')
    apprun.chmod(0o755)
    shutil.copy2(project_icon(), appdir / "retroXR.png")
    out = BUILD_OUT / out_name
    if out.exists():
        out.unlink()
    run([str(tool), "--appimage-extract-and-run", str(appdir), str(out)],
        env={"ARCH": "x86_64"}, log=CACHE / "appimagetool.log")
    shutil.rmtree(appdir, ignore_errors=True)
    if not out.is_file():
        die(f"appimagetool produced no file (log: {CACHE / 'appimagetool.log'})")
    out.chmod(0o755)
    say(f"built {out} ({out.stat().st_size / 2**20:.0f} MB)")
    return out


def smoke(appimage: Path, seconds: int) -> None:
    """Start it headless for a few seconds: a binary that cannot load its extensions or
    its pck dies at once, which is the one thing this can see."""
    say(f"smoke test: {seconds} s headless")
    try:
        proc = subprocess.run([str(appimage), "--headless", "--quit-after", "30"],
                              env=dict(os.environ, APPIMAGE_EXTRACT_AND_RUN="1"),
                              capture_output=True, text=True, timeout=seconds)
        tail = (proc.stdout + proc.stderr).strip().splitlines()[-6:]
        say(f"exited {proc.returncode}")
        print("\n".join(tail))
    except subprocess.TimeoutExpired:
        say("still running after the timeout, so it started")


# ── main ────────────────────────────────────────────────────────────────────────

def version_name() -> str:
    version = "dev"
    text = (PROJECT / "project.godot").read_text()
    m = re.search(r'^config/version="([^"]+)"', text, re.MULTILINE)
    if m:
        version = m.group(1)
    sha = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=REPO,
                         capture_output=True, text=True).stdout.strip()
    return f"{version}-{sha}" if sha else version


def main() -> None:
    ap = argparse.ArgumentParser(description="Build a RetroXR Linux AppImage (x86_64).",
                                 formatter_class=argparse.RawDescriptionHelpFormatter,
                                 epilog=__doc__.split("\n\n", 1)[1])
    ap.add_argument("--steps", default=",".join(STEPS),
                    help=f"comma list of {', '.join(STEPS)} (default: all)")
    ap.add_argument("--godot", help="Godot 4.8 binary (default: $GODOT, then ~/Godot, "
                                    "~/Applications, PATH)")
    ap.add_argument("--name", help="output file name (default: "
                                   "RetroXR-linux-x86_64-<version>-<sha>.AppImage)")
    ap.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 4) // 2),
                    help="parallel compile jobs for the C++ (default: half the cores)")
    ap.add_argument("--min-free-gb", type=float, default=3.0)
    ap.add_argument("--no-lfs", action="store_true", help="refuse to `git lfs pull`")
    ap.add_argument("--no-vlc-stub", action="store_true",
                    help="do not patch vlc-godot's link when only libvlc's runtime is installed")
    ap.add_argument("--smoke", action="store_true", help="start the result headless for a moment")
    args = ap.parse_args()

    steps = [s.strip() for s in args.steps.split(",") if s.strip()]
    bad = [s for s in steps if s not in STEPS]
    if bad:
        die(f"unknown step(s): {', '.join(bad)} (known: {', '.join(STEPS)})")

    check_platform()
    check_space(args.min_free_gb)
    started = time.time()
    out_name = args.name or f"RetroXR-linux-x86_64-{version_name()}.AppImage"

    godot = ""
    needs_godot = any(s in steps for s in ("import", "export"))
    found = find_godot(args.godot) if needs_godot or "engine" in steps else None
    if "engine" in steps:
        if needs_godot and not found:
            say("no usable Godot 4.8 editor found: building RetroXR's with the engine")
        # a missing editor is built here, from the same commit as the template
        found = step_engine(args.jobs, found, needs_godot)
    if needs_godot:
        if not found:
            die("could not find Godot 4.8 (~/Godot/Godot_v4.8-retroxr_linux.x86_64). "
                "Pass --godot <path>, set $GODOT, or run the `engine` step to build it.")
        godot = found
        say(f"Godot: {godot} ({godot_version(godot)})")
        ensure_lfs(not args.no_lfs)
    if "export" in steps:
        check_templates(godot)

    if "build" in steps:
        step_build(args.jobs, not args.no_vlc_stub)
    if "import" in steps:
        step_import(godot)
    if "export" in steps:
        step_export(godot)
    result = None
    if "package" in steps:
        result = step_package(out_name)
    if args.smoke and result is not None:
        smoke(result, 90)
    say(f"done in {time.time() - started:.0f} s" + (f": {result}" if result else ""))


if __name__ == "__main__":
    main()
