#!/usr/bin/env python3
"""Format the C++ of RetroXR and libretro-godot with their .clang-format files.

    python Tools/format_cpp.py            # rewrite what differs
    python Tools/format_cpp.py --check    # only say what differs, exit 1 if anything does (CI)

The point is InsertBraces: an `if` with no braces and two indented lines under it runs the second one
always. Such a file does not pass --check. Run on it, this puts the braces round the FIRST line only and moves
the second out, so read the diff.

Other people's code is left alone: a folder of it holds a .clang-format with DisableFormat, a single
file is named in .clang-format-ignore. Needs clang-format 21 (`pip install clang-format==21.1.8`, what CI
uses; versions differ in what they write), else the one in an Android NDK.
"""
import argparse
import glob
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPOS = [ROOT, os.path.join(ROOT, "extensions", "libretro-godot")]
MAJOR = 21
SOURCES = (".c", ".cpp", ".hpp", ".h", ".mm")


def find_clang_format():
    found = [os.environ.get("CLANG_FORMAT"), shutil.which("clang-format")]
    for sdk in (os.environ.get("ANDROID_HOME"), "C:/android/sdk", os.path.expanduser("~/Android/Sdk")):
        if sdk:
            found += sorted(glob.glob(os.path.join(sdk, "ndk/*/toolchains/llvm/prebuilt/*/bin/clang-format*")), reverse=True)
    for exe in filter(None, found):
        try:
            said = subprocess.run([exe, "--version"], capture_output=True, text=True).stdout
        except OSError:
            continue
        version = re.search(r"version (\d+)", said)
        if version and int(version.group(1)) == MAJOR:
            return exe, said.strip()
        print("[format] passing over %s: %s" % (exe, said.strip() or "no version"))
    sys.exit("[format] no clang-format %d: pip install clang-format==21.1.8" % MAJOR)


def sources(repo):
    listed = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=repo, capture_output=True, text=True, check=True)
    files = [f for f in listed.stdout.splitlines() if f.endswith(SOURCES) and os.path.isfile(os.path.join(repo, f))]
    # RetroXR/ holds two C files of the probes, a homebrew's among them.
    return [f for f in files if repo != ROOT or f.startswith("extensions/")]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="change nothing; exit 1 if a file is not formatted")
    args = ap.parse_args()
    exe, version = find_clang_format()
    print("[format] %s" % version)
    failed = False
    for repo in REPOS:
        files = sources(repo)
        name = os.path.basename(repo) if repo != ROOT else "RetroXR"
        if not files:
            sys.exit("[format] %s has no C++ here: git submodule update --init extensions/libretro-godot" % name)
        for at in range(0, len(files), 40):
            mode = ["--dry-run", "--Werror", "--ferror-limit=5"] if args.check else ["-i"]
            failed |= subprocess.run([exe, "--style=file", *mode, *files[at:at + 40]], cwd=repo).returncode != 0
        print("[format] %s: %d files %s" % (name, len(files), "checked" if args.check else "formatted"))
    if failed:
        sys.exit("[format] not formatted: run python Tools/format_cpp.py and read the diff" if args.check else "[format] clang-format failed")


if __name__ == "__main__":
    main()
