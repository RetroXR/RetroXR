# RetroXR

**[retroxr.app](https://retroxr.app)** — install, how to play, and the devlog.
**[Discord](https://discord.gg/pgUkRhafca)** · **[SideQuest](https://sidequestvr.com/app/61366/retroxr)** · **[Patreon](https://www.patreon.com/cw/RetroXR)** · **[Ko-fi](https://ko-fi.com/ryanmcclelland)**

A VR retro-gaming room in Godot 4.8: the hardware is physical. Spawn a console, a TV and a
cartridge, plug in the AV cable, the controller and the game, and play. No emulator windows.

- **Consoles, handhelds and arcade cabinets** run on libretro cores; arcade cabinets morph to the game in them
- **Link cables, multitaps, light guns, printers and expansions** work as the real ones do
- **DVDs, VHS, CDs, cassettes, records, books and magazines** from your own files
- **Furniture, doors and drawers**, optional power simulation, and spatial (HRTF) audio
- **RomM** library and BIOS sync, **mod.io** mods, and rollback **netplay** (experimental)

Most consoles are still primitive stand-ins. **Modellers are welcome**: models must be
free of trademarked text and images.

## Your files

The data folder is `%USERPROFILE%\retroxr` (Windows), `~/retroxr` (Linux/macOS) or
`/sdcard/Android/data/com.xenu.retroxr/files` (Quest); move it in Options > Storage. On a
Quest, upload through the app's Web File Manager.

| Folder | Holds |
|---|---|
| `roms/<system>/` | games (ES-DE folder names: `snes`, `psx`, …) |
| `dvd/` | a `VIDEO_TS/` folder, `.iso` or `.img` |
| `videos/` | `.mp4` `.mkv` `.avi` `.webm` `.mov`; an `.m3u` is one tape of several |
| `music/` | an album is a folder of tracks; a `#SIDE B` line in its `.m3u` splits a tape or LP |
| `books/` | `.pdf`, `.cbz` (a ZIP of page images), and `.epub` |
| `tv/` | `.m3u` IPTV playlists |

Sega Pico books print their page pictures from `roms/sega_pico/`: `<game>_0.png` (the cover) to `<game>_6.png`
(the spreads) beside the game, or a PicoDrive Storyware folder; see [docs/dev/pico.md](docs/dev/pico.md).

Everything spawns from the **Tab** menu. Cores, defaults, core options and BIOS files are
under **CORES**.

EPUB support is experimental. The reader handles common text formatting, and a chapter made
only of pictures (a graphic novel or comic) gets one page per picture. When an EPUB is mostly
pictures, its pages use the pictures' width-to-height ratio. Complex CSS and pictures placed
inside text are not supported.

**OPTIONS > Connectors** holds every server RetroXR can use, one page each: RomM (library and BIOS
sync), Kavita and Komga (books and comics), Jellyfin (films, series, music) and Subsonic / Navidrome
(music).

To read from a **Kavita** server:

1. Open **OPTIONS > Connectors > Kavita** and switch it on.
2. Enter the server URL and an **Auth Key** from Kavita's Preferences > Clients. You can
   paste the OPDS URL from that page instead, which ends in the key and fills in both fields.
   Or set **Sign in with** to Username + password and press **Sign in**: RetroXR keeps the Auth
   Key Kavita answers with and never stores the password.
3. Open the **Books** tab. Your Kavita libraries are at the bottom, with a search box that
   covers every library. Pick a library, then a series.

Press a comic's or a PDF's title to read it from the server page by page, without downloading
it first. Press its download button to keep a copy on the device. EPUBs are always downloaded,
and a CBR, CB7 or CBT comic is saved as a CBZ built from the page images Kavita serves.
Downloads stay under the storage limit set on the Kavita page (5 GB by default). Past that limit,
RetroXR deletes the least recently used books first and keeps any book that is open in the
room.

A book's reading direction comes from Kavita: the reading profile set for its series or
library, or right to left for a library of the Manga type. The Kavita account needs download
permission. RetroXR never stores your password. It saves the server URL and key in
`kavita_config.json` beside `romm_config.json`, and you can revoke the key from Kavita. Use
an HTTPS URL to encrypt the connection. Reading progress is saved on the device only.

To read from a **Komga** server, the same page has a Komga section:

1. Open **OPTIONS > Connectors > Komga** and switch it on.
2. Enter the server URL and an **API key** (Komga's account settings > API keys), or set
   **Sign in with** to Username + password and press **Sign in**: RetroXR keeps the key Komga
   makes and never stores the password.
3. Open the **Books** tab and pick **Komga** beside "On this device" and Kavita.

Comics and PDFs read page by page from the server; a CBZ can be kept on the device, and EPUBs
are downloaded. Komga only serves books it has analysed: scan a library in Komga if a book is
missing. The server URL and key are in `komga_config.json` beside `kavita_config.json`.

To play from **Jellyfin** (films, series, music) or a **Subsonic-API server** such as Navidrome (music):

1. Open **OPTIONS > Connectors > Jellyfin** (or **Subsonic**) and switch it on.
2. Enter the server URL and sign in with your username and password (Jellyfin also takes an API
   key). RetroXR keeps only the token (Subsonic: a salt and a token), never the password.
3. Open the **Videos**, **DVDs**, **Cassettes**, **CDs** or **Records** tab and pick **Jellyfin** or **Subsonic**
   beside "On this device".

A film becomes a VHS tape or a DVD in its case; an album or playlist a CD, a cassette or an LP (two sides of 22 minutes). A series, a
season or a long album is cut by running time into as many tapes, discs or cassettes as it takes, and
discs of one set share a case. Each row has two buttons: **play** streams from the server (the object
carries a link, nothing is downloaded) and **keep** downloads the original files into your library.

What you read, watch or hear from Kavita, Komga, Jellyfin or Subsonic is sent back to that server (the page, the position, "played"),
so its Continue Reading / Continue Watching lists follow. Each connector's page has a **Send progress to the server** switch
(on by default); only the host of a netplay session reports. Rows and tiles also say what the server holds: `page 42 / 180`,
`read`, `watched`, `stopped at 52 min`. A second switch, **Resume from the server** (off by default), makes a book left part-way open at
its page the first time you open it, and a Jellyfin film start from where you stopped.

The **Posters** tab takes pictures from the same servers: beside "On this device" pick **Jellyfin** (posters and
backdrops of films and shows, covers of albums), **Subsonic** (album covers and artist pictures), **Kavita** or **Komga**
(covers of comics and books) or **RomM** (game covers: pick a platform you have synced, or search by name), browse as in the other tabs and press the picture button on a row to hang it as a poster.

**Room Options**, on the menu's Room page, changes the room you are in: a paint, wallpaper or floor for each surface, and a few
things you can switch off. For your own, put PNG, JPG or WebP pictures in the `textures` folder of your RetroXR data folder (on a
headset, upload them there with the Web File Manager). One tile of a picture is a meter wide unless its name gives a size, as
`red brick 80cm.jpg` does. Files ending in `_normal`, `_roughness` and `_ao` beside a picture are used as its maps.

A book's **Book Settings** panel has a **Reading direction** option. Right to left is meant
for manga: the book opens from the other side, and each spread shows its right page first. A
book from a Kavita library of the Manga type starts out right to left.

## Forked cores

Most cores are the libretro buildbot's. These are RetroXR's forks, mostly to carry link
cables and devices between cores: [Dolphin](https://github.com/RetroXR/dolphin),
[FBNeo](https://github.com/RetroXR/FBNeo), [FCEUmm](https://github.com/RetroXR/libretro-fceumm),
[Flycast](https://github.com/RetroXR/flycast), [Gambatte](https://github.com/RetroXR/gambatte-libretro),
[Genesis Plus GX](https://github.com/RetroXR/Genesis-Plus-GX), [mGBA](https://github.com/RetroXR/mgba),
[Mupen64Plus-Next](https://github.com/RetroXR/mupen64plus-libretro-nx), [PCSX-ReARMed](https://github.com/RetroXR/pcsx_rearmed),
[PS2](https://github.com/RetroXR/ps2), [Play!](https://github.com/RetroXR/Play-),
[Snes9x](https://github.com/RetroXR/snes9x), [VeMUlator](https://github.com/RetroXR/vemulator-libretro),
[Virtual Jaguar](https://github.com/RetroXR/virtualjaguar-libretro), [xemu](https://github.com/RetroXR/xemu),
Beetle [Lynx](https://github.com/RetroXR/beetle-lynx-libretro) / [NeoPop](https://github.com/RetroXR/beetle-ngp-libretro) /
[Saturn](https://github.com/RetroXR/beetle-saturn-libretro) / [VB](https://github.com/RetroXR/beetle-vb-libretro) /
[WonderSwan](https://github.com/RetroXR/beetle-wswan-libretro), and two new cores,
[Game Boy Printer](https://github.com/RetroXR/gbprinter-libretro) and the
[DMG-07 4 Player Adapter](https://github.com/RetroXR/dmg07-libretro). Each builds from its `retroxr` branch.

## Development

Developer notes live in [`CLAUDE.md`](CLAUDE.md) and [`docs/dev/`](docs/dev/).

### Building

```bash
git submodule update --init --recursive
pip install --user scons
python Tools/build.py windows               # or linux, macos, android; --target release, --only <name>
```

That builds the ten GDExtensions (`libretro-godot`, `archive-godot`, `verlet-rope`, `vlc-godot`,
`godot-pdfium`, `metaxr-audio`, `surround-godot`, `paper-godot`, `grab-godot`, `haptics-godot`) and prints a
pass/fail table. A fresh clone will not run without them. Needs MSVC, GCC/Clang, the Xcode
command-line tools, or for Android the NDK (`ANDROID_NDK_ROOT` set, `ANDROID_HOME` empty). Linux
links the system libVLC (`vlc-devel` to build, `vlc-libs` to run); macOS skips `vlc-godot` and
`metaxr-audio`.

### The patched engine

Every release runs RetroXR's patched Godot 4.8 (4.8-stable plus RetroXR's patches;
[github.com/RetroXR/godot](https://github.com/RetroXR/godot), branch `retroxr-4.8`) at the
commit pinned in `Tools/engine/ENGINE_COMMIT`, on every platform: CI builds it.

Locally, only the Quest needs it, because stock Godot hangs there: every Android export swaps
it in and refuses any other commit. No binary is committed, so build it once, and again when
the pin moves. The export looks for it in `~/godot` (or `RETROXR_GODOT_DIR`).

```bash
git clone https://github.com/RetroXR/godot ~/godot
git -C ~/godot checkout "$(cat Tools/engine/ENGINE_COMMIT)"
cd ~/godot   # ANDROID_HOME = the Android SDK folder here
scons platform=android arch=arm64 target=template_debug   generate_apk=no
scons platform=android arch=arm64 target=template_release generate_apk=no
```

A desktop export or the editor runs whichever Godot you start, so it is stock unless you
build from the same checkout:

```bash
scons platform=windows target=editor                       # run the project with bin/godot.windows.editor.x86_64.console.exe
scons platform=windows target=template_release production=yes   # or linuxbsd / macos (build arm64 and x86_64, then lipo)
```

Add `d3d12=no accesskit=no` if those SDKs are missing. Then set the preset's *Custom
Template → Release* to the built `bin/godot.<platform>.template_release.<arch>` (don't commit
that), or copy it over the stock one in Godot's `export_templates/4.8.stable/` folder, as
CI does. A patched export names the pin: `grep -a "$(head -c9 Tools/engine/ENGINE_COMMIT)"`
finds it in the binary, where stock says `4.8.stable.official`.

### Exporting and releasing

```bash
"$godot" --headless --path RetroXR --export-release "Quest" RetroXR.apk   # or "Windows Desktop", "Linux", "macOS"
```

Supply your own Android keystore (*Project → Export → Android*, or the
`GODOT_ANDROID_KEYSTORE_RELEASE_*` environment variables).

A `v*` tag runs `.github/workflows/release.yml`: it builds the engine and extensions for
every platform, exports and signs every build, publishes the release and updates SideQuest.
Bump `version/code` and `version/name` in `RetroXR/export_presets.cfg` first; the tag must
match the name. **Run workflow** from the Actions tab builds the same without publishing.

## Desktop controls

With no headset, RetroXR runs on mouse and keyboard (or a gamepad).

- **Move** `WASD`, look with the mouse, `Ctrl` crouch, `Caps Lock` walk, `[` / `]` height
- **Hands** left-click grabs (or fires a held light gun), `Shift`+left-click drops, scroll pushes
  and pulls, middle-drag rotates, `Tab` the spawn menu, `F11` fills the window with the TV or
  handheld you look at
- **Joypad** (a machine in focus) d-pad `WASD`; numpad `1` B, `2` A, `3` Y, `4` X; `Q`/`E` L/R,
  `Z`/`X` L2/R2, `C`/`V` L3/R3, `Shift` Select, `Enter` Start; sticks `TFGH` and `IJKL`

## Licensing

Copyright (C) 2026 Ryan McClelland.

RetroXR is **GPL-3.0** ([LICENSE](LICENSE)), with an additional permission
([LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md)) to link Meta's proprietary XR Audio SDK and the
Oculus-SDK-licensed parts of the godot-openxr-vendors Meta plugin, which stay under the
[Oculus SDK License Agreement](https://developers.meta.com/horizon/licenses/oculussdk/).
`libretro-godot` is a separate MIT submodule, begun as a fork of SKurdt's SK.Libretro.Godot.

Bundled libraries and assets keep their own licences (MIT, BSD, Apache-2.0, zlib, LGPL-2.1
libVLC, GPL-2.0+ VLC plugins, GPL FreeSurround, CC0, CC BY 4.0, CC BY-SA). Attribution is a
licence condition for the CC BY and CC BY-SA assets: the credits are in the app under
OPTIONS → ABOUT, and each asset directory carries its own `LICENSE-*` file. Controller models
in your hands come from the XR runtime, so no headset vendor's art ships here.
