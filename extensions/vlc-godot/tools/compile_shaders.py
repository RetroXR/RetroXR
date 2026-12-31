#!/usr/bin/env python3
"""Compile shaders/yuv_to_rgba.comp into src/YuvToRgbaSpirv.hpp.

    python extensions/vlc-godot/tools/compile_shaders.py

Needs glslc: on the PATH, or the Android NDK's (shader-tools/). The header is committed, so a
build needs neither.
"""

import os
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "shaders" / "yuv_to_rgba.comp"
HEADER = ROOT / "src" / "YuvToRgbaSpirv.hpp"


def find_glslc():
    found = shutil.which("glslc")
    if found:
        return found
    sdks = [os.environ.get("ANDROID_HOME"), os.environ.get("ANDROID_SDK_ROOT"), "C:/android/sdk"]
    for sdk in filter(None, sdks):
        for tool in sorted(Path(sdk).glob("ndk/*/shader-tools/*/glslc*"), reverse=True):
            return str(tool)
    sys.exit("glslc not found: put it on the PATH, or set ANDROID_HOME to an SDK with an NDK in it")


def main():
    with tempfile.TemporaryDirectory() as folder:
        out = Path(folder) / "out.spv"
        subprocess.run([find_glslc(), "--target-env=vulkan1.1", "-O", str(SOURCE), "-o", str(out)], check=True)
        data = out.read_bytes()
    words = struct.unpack("<%dI" % (len(data) // 4), data)
    lines = ["    " + " ".join("0x%08x," % w for w in words[i : i + 8]) for i in range(0, len(words), 8)]
    HEADER.write_text(
        "#pragma once\n"
        "// shaders/yuv_to_rgba.comp, compiled. WRITTEN by tools/compile_shaders.py: never edit it here.\n"
        "// clang-format off\n"
        "#include <cstdint>\n\n"
        "namespace Xenu\n{\n"
        "inline constexpr uint32_t kYuvToRgbaSpirv[] = {\n" + "\n".join(lines) + "\n};\n"
        "} // namespace Xenu\n",
        newline="\n",
    )
    print("wrote %s (%d bytes of SPIR-V)" % (HEADER, len(data)))


if __name__ == "__main__":
    main()
