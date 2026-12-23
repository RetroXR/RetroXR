# The 2-XL talking robot

The Tiger 2-XL is a talking robot that plays its own cassettes. Each cassette is four tracks
that ask questions; the answer keys on the base pick which track you hear next. In RetroXR it is
an object you spawn (the **2-XL** card, or **Electronics → 2-XL (Tiger)**; **2-XL (Tiger, Italiano)** is the
Italian edition, `two_xl_tiger_it.tscn`: the same robot with its answer plate in Italian, DOMANDA / A / B / C and
SÌ / NO / VERO / FALSO, `TwoXlRobot.language` = `"it"`, saved as `two_xl_tiger_it`). It plays:

- **2-XL cassettes**: ROMs in the `2-xl` folder, played by the twixel libretro core.
- **music cassettes**: the cassette deck's tapes, read as the toy's head reads them: one track at a time, the answer
  keys picking which (see "The robot reading music cassettes").

| File | What it is |
| --- | --- |
| `Scripts/Data/systems/two_xl_cassette.gd` (`TwoXlCassette`) | What a 2-XL cassette is (the core's rules, restated), which robot takes what, the cover as a label |
| `Scripts/Objects/two_xl/two_xl_robot.gd` (`TwoXlRobot`) | The robot: a `RetroAudioPlayer` with a door, answer keys, lamps and a battery bay |
| `Scripts/Objects/two_xl/two_xl_core.gd` (`TwoXlCore`) | The twixel core in the robot: input, lamps, voice placement |
| `Scripts/Objects/two_xl/two_xl_tiger_model.gd` (`TwoXlTigerModel`) | The robot's body, built from primitives |
| `Scenes/Objects/two_xl/two_xl_tiger.tscn` | The spawnable robot (token and save type `two_xl_tiger`) |
| `libretro-core-info-retroxr/twixel_libretro.info` | RetroXR's description of the core, with systemid `2-xl` |
| `Tests/two_xl_tests.tscn` | Self-tests |

## The core is not shipped

twixel (github.com/martinellimarco/twixel) has not been released, and its builds are a preview.
**Never commit, package or download them.** The `.gitignore` refuses `twixel_libretro.*`.
Nothing in RetroXR fetches the core. A developer installs a local build by hand, for example
with a symlink:

```sh
ln -s "/path/to/twixel-libretro-linux-x86_64/core/twixel_libretro.so" ~/retroxr/libretro/cores/twixel_libretro.so
```

Without the core, the robot still spawns, plays music cassettes and opens its door. A 2-XL
cassette goes in, but the robot shows "2-XL core missing" and does not play it. The card's row
names the missing core (`needs_core`).

## The cassettes (what the core accepts)

This is from twixel 1.0.0, `engine/src/cassette.c`. `TwoXlCassette.inspect` follows the same
rules, so the robot refuses at the door anything the core would refuse:

- A cassette is a `.zip`. Its MP3 files are grouped by folder, up to 8 folders deep. Hidden files,
  `__MACOSX`, `Thumbs.db` and `desktop.ini` are skipped. A zip with one folder of MP3 files is that
  cassette. A zip with several is accepted only when exactly one of those folders passes the track
  rule ("one cassette per zip").
- The track rule: names ending in `Track1` … `Track4`, each used once. The match ignores case and
  allows an optional separator (` `, `_`, `-`) and an optional `0` before the digit. If the names do
  not match, the folder must hold exactly four MP3 files, taken in name order. Anything else is
  refused with "Found N MP3 files, expected 4 or Track1-4".
- **The number of files in the zip says nothing.** A zip holding `Track1` … `Track8` loads, but only
  its first four tracks are used.
- `metadata.json` (title, description, language, year, `model`) and the cover must sit next to the
  tracks. A broken `metadata.json` is ignored and the cassette still loads. The cover is `front.jpg`,
  then `front.jpeg`, then `front.png`. Failing those, it is the first other picture by name.
  `buttonoverlay.*` is never used as the cover.
- The robot does not decode the MP3s itself. If the core cannot load a track, it sends
  `content_load_failed`: the robot ejects the cassette, says why, and is left as it was.

The player's cassettes (the ROM slug is `2-xl`, `~/retroxr/roms/2-xl`) are 14 Italian Tiger
cassettes, all with `Track1-4`. A 2-xl ROM is a tape (`MediaForm.TAPE_SYSTEMS`), so it wears the
compact cassette with black hubs. Its label comes from the cover inside its zip
(`TwoXlCassette.cover_file`, made once into `user://cache/2-xl/labels`), unless a scraped label
exists. With neither, the title is written on plain paper. `label_from_photo` uses the core's own
rule (`engine/src/render.c`): a portrait cover, which is a cassette photographed standing, is turned
a quarter clockwise. That puts the tape opening at the top and the title upright. A photo of the
whole cassette is then cropped to the label's area on the shell and laid on it as it reads: the
title is upright on every cassette as the game draws it (head edge down: in a hand, on a menu
tile, in the door). Other pictures are fitted whole. The cached label's name and the menu
pictures' key carry `TwoXlCassette.LABEL_VERSION`: bump it when the label changes, or old
pictures stay. The door is a shallow tray, and the cassette lies in it in front of the chest,
behind the window. Side B has no label: it is the shell's black plastic (`CompactCassette.blank_label`).

## What the core exposes

These are the only inputs RetroXR sends to the core. Anything not listed here, the core does not
take.

| Robot | Core |
| --- | --- |
| Answer keys 1-4 (YES/NO/TRUE/FALSE) | RetroPad Y, X, B, A (by position), held at least 120 ms |
| PLAY / STOP / REW | a touch on the key drawn in the core's own picture (`SetPointerState`). The joypad has only Start (a PLAY/STOP toggle) and L (REW) |
| The door opened (by hand) | `StopContent`: the cassette is unloaded |
| Eyes / mouth lamps | read off the core's picture, 20 times a second (`GetVideoImage`, 3×3 pixels at each lamp) |
| Selected answer | read off the same picture: the answer tile with the light glow on its left edge |
| Tape position | read off the same picture: the player bar's knob (row 549, x 374.6 at the start .. 880.5 at the end) |

- **The core gives no lamp state.** It has no memory descriptors and no lamp API, and draws its
  lamps only into its own picture. The eyes are lit while the tape moves, and the mouth lamp
  follows the voice envelope (`engine/src/envelope.c`). RetroXR reads those pixels. It does not
  imitate the lamps.
- The bar's knob moves in whole pixels (`render.c`: `knob_dx = iround(slider_w * progress)`), about
  2.7 s apart at play speed on a 22-minute tape. Between two steps the cassette's reels turn at play
  speed, from the tape's length (track 1's MP3: Xing / VBRI frame count, else bytes over bitrate,
  `TwoXlCassette.tape_seconds`), and never drift more than one step from the knob. A rewind follows
  the knob.
- Lamps, tiles, bar and key positions are measured at a fixed layout. Before each start, `TwoXlCore` sets the
  options `twixel_aspect=16:9`, `twixel_resolution=720` and `twixel_robot=new`. A cassette whose
  `metadata.json` asks for the `old` robot is switched back with one press of R.
- **Saves:** the core keeps one "resume where you left off" SRAM per cassette (`twixel_resume`),
  under the cassette save path (`SramPaths`). After an eject and a later load, the tape carries on
  from where it was. The core also has save states, but the robot does not use them, since a real
  tape has none.
- No track skip and no fast forward: the toy has neither. The core's ±10 s seek and its cover popup
  are not used.

## The Tiger

The body is built from primitives (`TwoXlTigerModel`). Its proportions come from the core's
de-branded front drawing (`assets/svg/robot.svg`), read at that drawing's own scale. Each part's
bounds are written in drawing units in the code. The finished model will replace this when the
reference pictures arrive.

- **Door**: the cassette door on the chest, hinged at its bottom edge. The cassette lies in the
  door, side A out.
  - The door is the game's spring lid, `VRSpringLatchedHinge`, set `push_push` as a cartridge tray
    is. No door code of its own. There is no EJECT key: the door opens and shuts by hand only.
  - A hand (trigger, or grip) or the desktop pointer (hold, then drag or wheel) taking hold of the
    latched door lets it go, and the spring swings it out and down to 68°. Opening it does what an
    eject does: what plays stops, a 2-XL cassette is unloaded from the core, a music tape is parked,
    and the deck keys come up. The cassette rides out in the door. A remote's eject and
    `remove_media()` open it the same way (`open_door()`).
  - Over an open, empty door, a held cassette is taken and lies in it. A hand can take it back
    until the door is shut.
  - The hand or the pointer pushes it shut: let go near closed, it latches; let go anywhere else,
    the spring takes it back out. Once it latches, the tape plays.
  - Why push-push and not a plain `VRHinge`: the door keeps its latch state (shut means latched),
    which the save, netplay and the "plays only behind a shut door" rule already read, and a door
    let go half way still springs open instead of hanging at an angle.
- **Keys**: STOP, REW. and PLAY on the top front of the chest, their words printed bold under
  them as in the drawing. Between STOP and REW the blue EJECT lever is fixed plastic, not a key. The four answer keys are on the base, on the drawing's plate: a navy pill
  with QUESTION / A / B / C in yellow, a tab under each key with YES / NO / TRUE / FALSE and a red
  dot numbered 1-4.
  - The answer keys are interlocked, as on the toy: the one pressed stays down and the others come
    up. With a 2-XL cassette the key down is the core's selected answer (answer 1 at every load).
- **Deck keys** (STOP / REW / PLAY, short caps on the chest's top edge), apart from the answer
  keys. REW and PLAY latch: the one pressed stays down until it is pressed again, the other is
  pressed, STOP is pressed or the tape stops under it; let up, it stops the tape. STOP is momentary:
  it springs back up at once, lets REW / PLAY up and stops the tape. A running
  key (PLAY, REW) comes up by itself when its music tape stops, or when the 2-XL cassette is
  unloaded (the door opened, power gone). The core sends no "tape end" state, so PLAY stays down
  while the core waits for an answer. Opening the door lets every deck key up.
- **Head**: an oval cream shell (a superellipsoid, `TwoXlTigerModel.HEAD_EXP`) set forward over the
  deck keys' back edge, on a collar. On its front: a glossy black visor whose top edge is a wide
  chevron, a blue brow block with six horizontal ribs running up onto the crown, and a cream mouth
  plate with a round dark speaker hole (the mouth lamp is inside it). The ear cups have a boss and
  two ribs. These follow photos of the real toy.
  It is bigger than the drawing's, as in the photos: `HEAD_SCALE` (1.25 wide, 1.1 tall, 1.2 deep,
  measured against the toy: head about 0.47 of the robot's height wide)
  scales the shell and everything on it (visor, brow, mouth plate, lamps, ears, handle, the head's
  and ears' collision boxes) about the chin (`HEAD_CHIN`), which stays clear of the deck keys. It
  grows backwards: its face stays where the smaller head's was, so the pointer still meets the deck
  keys before the head. `HX` / `HY` / `HS` map drawing units onto the scaled head.
- **Handle**: a cream arch over the head; its legs follow the shell down the head's sides and end in
  a pivot boss on each side, on the shell above and behind the ear cups (`HANDLE_PIVOT_Y`), as on
  the toy. It does not float over the ears.
- **Door lettering**: our own, not the toy's brand: a small blue italic `RetroXR` with an underline
  hook over a big italic `2-XR`, outlined light, then dark, and filled silver. One picture
  (`Textures/two_xl/door_logo.png`, drawn with ImageMagick from Inter Display Black Italic, OFL) on a
  quad over the window.
- **Cassette bay**: two short cream spindles with six teeth each on the bay's back wall, at the hubs
  of a cassette lying in the shut door. They are shapes only, with no collision.
- **Backpack**: a blue pouch on the torso's back, open at the top: one compact cassette drops in standing, its top over the front panel (`BackpackSlot`,
  a plain snap zone in `ScenePersistence.MOD_ZONE_GROUP`, saved with the room). A cassette stored
  there is inert: it is not the deck's slot and nothing plays it.
- **Cassette**: while the core plays, the cassette's reels turn and its tape runs from one reel to
  the other, as in the deck (`CompactCassette.follow`).
- **Lamps**: two red eyes and a red mouth (emission). Unlit they are not seen at all: the visor is
  plain glossy black and the mouth only the speaker hole; they show and glow while lit. Each lamp is
  an emissive core (the mouth's fills the whole speaker hole) and a `Glow` child: a quad laid on the
  head along its normal with an additive, unshaded shader (`LAMP_GLOW_SHADER`) whose light falls off
  outwards to nothing (`EYE_GLOW` / `MOUTH_GLOW` times the core's radius), at the lamp's level.
  The eyes are small as on the toy (glow about 0.075 of the robot's height across, `EYE_X` about
  0.17 apart).
  - With a 2-XL cassette, they are the core's lamps.
  - With a music cassette, the eyes are lit while the tape runs and the mouth follows the sound
    level.
- **Sound**: from the speaker behind the face, as a spatial emitter. The core's voices are placed
  the way the Game Boy Printer places its own.
- **PHONES**: a 3.5 mm jack in a small square bezel on the base's right side wall (`side_jack`),
  facing out, as on the toy. Headphones in it take the robot's sound, both music tapes and the
  core's voice.
- **VOLUME**: a blue ribbed thumbwheel standing upright in a slot in the torso's right side, behind
  the arm at mid-torso, only an arc of its rim out of the wall (`LevelKnob`, its axle front to back).
  A hand or the pointer turns it.
- **Power**: four D cells in a bay cut into the base's floor (`BatteryBay`, `"D"` x 4), under a
  cover flush with the floor. The base's body runs down to the floor, with the skirt only round it,
  so the bay is on the underside. A robot spawned from the menu comes with its cells in and the
  cover on (the fill waits a frame: the menu adds it to `spawned` after it entered the room).
  - Or an AC adapter: a DC IN (`PowerInlet`, a 5.5 x 2.1 mm barrel, `TwoXlTigerModel.DC_PLUG`) in a
    square bezel on the base's left side wall. The real 2-XL took a 6 V adapter; any brick with a
    5.5 x 2.1 plug fits (the HVC-002, for one). Either supply powers it (`PowerInput`).

### Hands

Each arm ends, as on the toy, in a round knuckle and an open pincer: two flat jaws bowed outwards side to side
with their tips turned back in, and a short flat blade between them. It points down and a little in, the tips
standing just over the pod's top edge (`CLAW_*` constants in `two_xl_tiger_model.gd`).

### Not modelled yet (no reference)

These are guesses, to check against the pictures when they arrive:

- the back's relief, only roughly modelled (block, ribs, clips);
- the speaker's real position;
- the battery bay's exact place under the base;
- the EJECT lever's shape, placed in the drawing's gap between STOP and REW because the drawing has none.

## A 2-XL cassette in an ordinary cassette deck

`TwoXlDeckTape` (`Scripts/Data/systems/two_xl_deck_tape.gd`) lets an ordinary cassette deck play a 2-XL cassette the
way a real deck reads one. All four tracks are recorded in the same direction:

- **Side A**: track 1 in the left channel and track 2 in the right, playing together (two answers at once).
- **Side B**: tracks 3 (left) and 4 (right), played backwards. Which of the two lands on which channel after the flip
  is a guess, not checked against a real tape.

A mono deck sums the two channels. That is the deck's own doing, and it hears both answers mixed.

The decks are unchanged. A 2-XL cartridge answers `get_album_path()` (in `RetroCartridge`, for the `2-xl` system only)
as any music medium does. The album it names is `user://two_xl_deck/<hash>/`, holding `Side A.wav`, `Side B.wav` and a
`sides.m3u` with `#SIDE B`. The tracks are decoded by Godot's MP3 decoder (`AudioStreamPlayback.mix_audio`) in a
worker thread, at 11025 Hz, 8-bit stereo: a 28-minute Tiger tape takes about 13 s and 74 MB. Only the three newest
cassettes are kept.

When the album is written:

- **Ahead.** A 2-XL cassette picked up by hand in a room with a cassette deck (`cassette_player` group) starts writing
  its album (`TwoXlDeckTape.prepare`, from `RetroCartridge._on_picked_up`). It is usually ready before the tape
  reaches a deck.
- **Late.** A deck that took the cassette before its album was written found no tracks, and its autoplay failed ("no
  album inserted"). Nothing ever looked again, so a cold cassette stayed silent until PLAY was pressed after the
  ~12 s write. Now the deck is handed the album once it is written (`TwoXlDeckTape._deliver`): the deck's own insert
  (`_media_loaded`) runs again and plays side A (or B). The deck's code is unchanged.

Side B: a deck plays the side facing out, and finds it through `MediaSide` (`side_a_axis`, `release_basis_in`). A
cartridge had neither, so every deck seated a 2-XL cassette side A, however it was let go, and side B could not be
played. `RetroCartridge` now has both. Only a 2-XL cassette has a side A face (+Z, the label out, as a music
cassette); for any other cartridge `side_a_axis()` is zero, so it seats side A as before.

Limits:

- A cold cassette dropped straight into a deck, without being picked up in that room first, plays about 12 s after it
  goes in.
- A cassette in a 2-XL robot never names an album: the robot plays it through its core.
- The deck keeps no tape position on a cartridge (it has no `tape_time`), and netplay peers do not fetch the
  generated album.

## The robot reading music cassettes

`TwoXlHeadTape` (`Scripts/Data/systems/two_xl_head_tape.gd`). The 2-XL's head reads one of the tape's four tracks at a
time, and the tape always runs the way of the side facing out. So a music cassette in the robot is heard one channel at
a time, and the latched answer key picks which:

| Key | Side A out | Side B out |
| --- | --- | --- |
| 1 | side A, left channel | side B, left |
| 2 | side A, right channel | side B, right |
| 3 | side B, left, backwards | side A, left, backwards |
| 4 | side B, right, backwards | side A, right, backwards |

With no key down, track 1 plays. Nothing else is interactive: the keys only change what is heard, and the tape keeps
its place (the robot reopens the other file at the same second).

How: the album's tracks are decoded with Godot's own decoders (`TwoXlDeckTape.decode_stereo`: MP3, Ogg Vorbis, WAV) in
a worker thread. Four mono WAVs are written, each a whole side long, all on the facing side's time; the other side's
are reversed along it, so its music lies at the far end, as on the tape. The side's length is the deck's
(`TapeSides.tape_minutes`: the shortest standard cassette that holds the longer side). The robot hands the base player
one file at a time (`TwoXlRobot._rebuild_tracks`); the shared player is not changed. The tape's place is read from and
written back to the cassette as the decks write it (side, track and time, `tape_progress`), so a deck takes the tape up
where the robot left it, and the other way round.

Limits:

- **First time:** the tracks are written when the tape first goes into a robot (about 2.5 s for a 5-minute album,
  tens of seconds for a long one). The robot waits ("the head is still reading the tape's tracks"), then plays.
  They are written again when the album's files change, or when the tape goes in the other side out.
- **Disk:** 8-bit mono at 8000 Hz, about 0.5 MB a minute a track. Four tracks of a C60's 30-minute side are about 58
  MB, a C90's about 86 MB. Only the two newest (`HEAD_KEEP`) are kept under `user://two_xl_head`. A 2-XL cassette's
  deck album takes about 74 MB, with three kept (`DECK_KEEP`) under `user://two_xl_deck`.
- **Formats:** a track in a format Godot cannot decode (FLAC, M4A, AAC, Opus, WMA) or a song on a server is silence
  of its length on the robot's tape. An ordinary deck still plays it through VLC.
- **Sound:** 8000 Hz, 8-bit, mono: the toy's own quality, not hi-fi.
- Not listened to: the tests check the files' content and that VLC plays them, with a non-zero level.

The decks' bays take the music cassettes' group (`audio_cassette`: `cassette_player.tscn`'s MediaSlot, a mod's hi-fi
TapeSlot), and a 2-XL cassette was only a `compact_cassette`, so every deck refused it at the door ("takes
audio_cassette only"). The 2-XL side fixes it, not the decks: a 2-XL cassette joins `TwoXlCassette.DECK_GROUP`
(`audio_cassette`) when it puts on its shell (`RetroCartridge._apply_tape_shell`). In the robot, REW winds a music tape
back from stop (`TwoXlRobot.has_scan()` true; the base winds only on decks with an FF key, and the robot has none, so a
tape left on its blank tape stayed there and PLAY played silence). `two_xl_tests --only=insert` lets both kinds go in
through the zones' own acceptance and drop path, including a real 2-XL cassette into a deck from a cold cache, both
sides. `--only=head` checks the robot's four tracks and a cold insert into the robot.

## A mod's body

A mod can replace the stand-in body with a real model. It dresses the robot (`api.dress(&"TwoXlRobot", "tiger", cb)`)
and, from that hook (the robot entering the tree, before `_ready`), calls `robot.wear_body(script)`. The script has
`TwoXlTigerModel`'s static contract: `build(model)` returning the same parts (door hinge and face, the seven key caps,
wheel, base body for the battery bay, speaker, lamp nodes and materials), `collision_boxes()`, `phones_seat()`,
`dc_seat()`, `wheel_at()`, `backpack_seat()`, `label_plate(model, lang)` and the constants the robot reads (`DECK_KEYS`,
`DOOR_OPEN_DEG`, `SEAT_IN_DOOR`, `SEAT_BASIS`, `WHEEL_R`, `WHEEL_OUT`, `WHEEL_THICK`, `CREAM`, `DC_PLUG`). Key and door
boxes come from the caps' AABBs, so any mesh works; the base body must stay a `BoxMesh` (BatteryBay cuts it), and an
optional `BATTERY_BAY` constant lays the four D cells out to fit the body (BatteryBay's spec, e.g. two split bays).
Called after `_ready` it does nothing; without a mod the stand-in stays.

## The Mego is not built

The Mego 2-XL (1978) played 8-track cartridges, and **the core has no 8-track format**. twixel
knows only the four-track cassette. Its "old" robot is only a picture, and it plays the same
four-track tapes. There is no way to tell a Mego cartridge apart, and no 8-track ROM to test with,
so the Mego, its cartridges and its bottom slot are left out. `TwoXlCassette.ACCEPTS` has no
`mego` row.

## Media and rules

| Medium | Tiger |
| --- | --- |
| 2-XL cassette the core accepts | yes |
| RetroXR music cassette (`AudioCassette`) | yes (one track at a time, the answer key picks it) |
| 2-xl zip the core would refuse | no: refused at the door with the core's reason |
| anything else (a C64 tape, a cartridge) | no |

A refused medium stays in the hand. The door's zone filter (`TwoXlRobot._accepts`) says why, at
most once every 4 s for each object.

## Limits

- **Netplay**: putting a cassette in and taking it out are sent the way a deck's are. The keys and
  answers are not sent, so each peer's core runs on its own. Not tried in a session.
- **Saves**: a room saves the robot (`two_xl_tiger`) and its cassette. A cassette that was in the
  open door comes back seated behind a shut door.
