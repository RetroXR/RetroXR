#!/usr/bin/env python3
"""The two halves of the experimental Windows RTX build that are not the normal Windows build.

    python Tools/package_rtx.py prepare --root <checkout>   # before the import
    python Tools/package_rtx.py runtime --out <folder>      # beside the exported exe
    python Tools/package_rtx.py runtime --out <folder> --engine-only   # engine-rtx.yml's editor folder

release.yml's `windows-rtx` job runs both; docs/dev/nvidia-rtx.md says why each part is there.

prepare  edits the checkout it is given: a user folder of its own (RetroXR-RTX), so the RTX build
         never writes the normal build's settings, and the boot splash that names NVIDIA, which the
         DLSS license asks for. It refuses the checkout this script stands in unless it runs on a CI
         runner, because neither edit may reach master.
runtime  downloads NVIDIA's Streamline SDK, held to the SHA-256 below (it carries the DLSS models),
         and copies the signed DLLs the engine loads and their license texts. Without
         sl.interposer.dll beside the exe DLSS silently does not exist.

Moving Streamline means changing TAG and SHA256 together, to a release whose MINOR matches the
engine's headers (thirdparty/streamline/include/sl_version.h).
"""
import argparse
import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]

TAG = "v2.14.16"
URL = f"https://github.com/NVIDIA-RTX/Streamline/releases/download/{TAG}/streamline-sdk-{TAG}.zip"
SHA256 = "32041e51db0cab709a271b72a352281b690c2abbd669a827809401a5dd23956b"

# What the engine asks Streamline for (drivers/streamline/streamline_context.cpp, featuresToLoad)
# and nothing else the SDK carries.
DLLS = ["sl.interposer.dll", "sl.common.dll", "sl.dlss.dll", "sl.dlss_d.dll", "sl.dlss_g.dll",
        "sl.nis.dll", "sl.pcl.dll", "sl.reflex.dll", "NvLowLatencyVk.dll",
        "nvngx_dlss.dll", "nvngx_dlssd.dll", "nvngx_dlssg.dll"]

# SDK path -> name beside the exe.
LICENSES = {
    "bin/x64/nvngx_dlss.license.txt": "LICENSE-NVIDIA-RTX-SDKs.txt",
    "bin/x64/reflex.license.txt": "LICENSE-NVIDIA-Reflex.txt",
    "bin/x64/nis.license.txt": "LICENSE-NVIDIA-Image-Scaling.txt",
    "license.txt": "LICENSE-NVIDIA-Streamline.txt",
    "3rd-party-licenses.md": "LICENSE-NVIDIA-Streamline-third-party.md",
}

README = """RetroXR RTX (experimental)

RetroXR for Windows on an engine with NVIDIA's path tracing and DLSS. It needs an NVIDIA RTX
card and a current driver, and it is for desktop play: in a headset neither is available, so
use the normal Windows build there.

Run RetroXR.exe, then OPTIONS > Graphics for Upscaler (DLSS) and Path Tracing.

It keeps its settings and saved rooms in %APPDATA%\\RetroXR-RTX, apart from the normal build's.
Games, books and videos are shared with it, in the default RetroXR folder.

This build uses NVIDIA DLSS. NVIDIA, NVIDIA RTX and DLSS are trademarks of NVIDIA Corporation
in the U.S. and other countries. The LICENSE-NVIDIA files beside this one are NVIDIA's terms.
"""


def say(text: str) -> None:
    print(f"[package-rtx] {text}", flush=True)


def edit_project(text: str) -> str:
    """project.godot with the RTX build's user folder and boot splash."""
    changes = [
        ('config/name="RetroXR"\n',
         'config/name="RetroXR"\nconfig/use_custom_user_dir=true\n'
         'config/custom_user_dir_name="RetroXR-RTX"\n'),
        ('boot_splash/image="res://Textures/vr_splash.png"\n',
         'boot_splash/image="res://Textures/boot_splash_rtx.png"\n'),
        ('boot_splash/stretch_mode=0\n', 'boot_splash/stretch_mode=1\n'),
    ]
    for old, new in changes:
        if text.count(old) != 1:
            raise SystemExit(f"[package-rtx] project.godot has {text.count(old)} of {old.strip()!r}, expected 1")
        text = text.replace(old, new)
    return text


def prepare(root: Path) -> None:
    root = root.resolve()
    if root == REPO and os.environ.get("GITHUB_ACTIONS") != "true":
        raise SystemExit("[package-rtx] refusing this checkout: these edits are the RTX build's only")
    project = root / "RetroXR/project.godot"
    edited = edit_project(project.read_text(encoding="utf-8"))
    subprocess.run([sys.executable, str(REPO / "Tools/art/gen_corner_splash.py"), "--root", str(root)],
                   check=True)
    project.write_text(edited, encoding="utf-8", newline="\n")
    say(f"{project}: user folder RetroXR-RTX, NVIDIA boot splash")


def runtime(out: Path, engine_only: bool, sdk: Path | None) -> None:
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        if sdk is None:
            sdk = Path(tmp) / "streamline.zip"
            say(f"downloading {URL}")
            with urllib.request.urlopen(URL, timeout=120) as src, open(sdk, "wb") as dst:
                shutil.copyfileobj(src, dst)
        with open(sdk, "rb") as f:
            got = hashlib.file_digest(f, "sha256").hexdigest()
        if got != SHA256:
            raise SystemExit(f"[package-rtx] the Streamline zip is {got}, expected {SHA256}")
        with zipfile.ZipFile(sdk) as z:
            files = {f"bin/x64/{d}": d for d in DLLS} | LICENSES
            for name, dest in files.items():
                with z.open(name) as src, open(out / dest, "wb") as dst:
                    shutil.copyfileobj(src, dst)
    if not engine_only:
        (out / "README-RTX.txt").write_text(README, encoding="utf-8", newline="\r\n")
    say(f"Streamline {TAG}: {len(DLLS)} DLLs and {len(LICENSES)} license files in {out}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("prepare")
    p.add_argument("--root", type=Path, required=True)
    r = sub.add_parser("runtime")
    r.add_argument("--out", type=Path, required=True)
    r.add_argument("--engine-only", action="store_true", help="no player's readme")
    r.add_argument("--sdk", type=Path, help="a Streamline zip already downloaded")
    a = ap.parse_args()
    if a.cmd == "prepare":
        prepare(a.root)
    else:
        runtime(a.out, a.engine_only, a.sdk)


if __name__ == "__main__":
    main()
