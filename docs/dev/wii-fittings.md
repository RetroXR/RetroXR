# The Wii Remote's wrist strap and jacket

`WiiWristStrap` and `WiiRemoteJacket`: things that go ON a remote and work nothing, primitives
on the Wii and Wii U cards. `WiiRemoteFittings` (the remote's `Fittings` node) has their two
seats and what a jacket changes about the remote. `Wiimote` only asks it. A remote has neither
until somebody puts one on, and a bare remote saves exactly what it did.

## The strap is one rope with a free end

A `VerletRope` with no `end_node`, as a lamp's pull cord (`BeadPullCord`), never drawn: 12
segments of 20 mm. The lock, the slide and the band are laid along its particles. **Never hang a
weight on it**: a rope cannot carry one (rope.md). It rests on tables and sleeps when still.

- **Worn:** the remote is in a VR hand whose drawn wrist is within 0.1 m of the tail. The band is
  a ring round that wrist and the rope only the slack (6 segments of 14 mm). Held on its side,
  the hand at the tail wears it. On the desktop there is no wrist, so it hangs.
- **In a Wheel or a Zapper** it hangs from the shell's `StrapExit` (a Marker3D, +Z the way out).
  A shell without one lets it leave through the wall.
- **With a MotionPlus, or a jacket,** it leaves downward, under what is behind the tail.
- It looks at the remote's hands only for 8 ticks after something changed (`look_again()`), so an
  idle one costs little. Anything new that changes who holds a remote must call
  `Wiimote.fittings_changed()`.
- Its block and lock are in `ShadowMerge.OWN_SHADOW`, and a mod's parts under them with them: small as
  they are, they swing 20 cm, and merged their shadows stayed in the air.
- It comes off by the lock or the slide, and only while nobody holds the remote: a socket
  outranks what a hand touches, so the second hand would otherwise take it.

Cost, desktop debug build, headless, 4 straps awake: about 0.33 ms a tick in all (rope 0.2,
script 0.14); 4 asleep 0.025 ms. NOT measured on a Quest.

## The jacket

- Two lengths. A bare remote takes the short one only, a remote with a MotionPlus the long one
  only, and that one holds the MotionPlus in. A short jacket keeps a MotionPlus out, not a
  Nunchuk's plug. The stand-in's long one is 16 mm longer than the real one, because the game's
  MotionPlus stands that much further out.
- Under it the battery cover is shut. SYNC (cover off beforehand) is reached only through
  `sync_hole`. The face, B and the socket are open.
- It comes off by its nose only. Anywhere else the hand is taking the remote.
- **A jacketed remote does not go in the Wheel or the Zapper**, and no jacket goes on inside one:
  it is 54 mm wide against seats of 37 and 41 mm.

## For a mod

| | Strap | Jacket |
|---|---|---|
| `api.dress` | `&"WiiWristStrap"` | `&"WiiRemoteJacket"` |
| `api.offer_variants` | `"wii_wrist_strap"` | `"wii_remote_jacket"` |
| Frame | RetroXR-models `wrist-strap`: +Z from the loop along the strap | `remote-jacket`: the modeled remote's root |
| Hide | `Skeleton/Cord`, `Skeleton/BandTop`, `Skeleton/BandFoot`, `BlockJoint/Block`, `LockSlide/Slide` | `Body` |
| Add | see below | the model at the root, unturned |

A mod's variants REPLACE the stand-in's two (`own_variants` on the rows). The hook reads
`model_variant`.

- **Strap, soft parts:** `bend(mesh_instance, at)` skins a mesh to the rope, `at` being its place in
  the strap laid out straight: identity for the model's `Cord`, `BAND_AT` for its `Band`. The
  mesh needs rings along its length, or it cannot bend.
- **Strap, hard parts:** the model's `Block` under `BlockJoint`, its `Clip` and `LidHinge` under
  `LockSlide`. Those frames are the model's nodes of the same names.
- **Jacket:** a variant id ending `_motionplus` is the long one. A hook may set `for_motion_plus`
  itself, and `sync_hole = false` for a jacket with no hole there.
- Do not rename `Fittings`, `StrapSeat` or `JacketSeat`: saves name them.

Saved by the strap's or jacket's own entry (`attached`), the way a mod's part in a mod's seat is.

`wii_fittings_tests` has all of it. OWED: a headset, the cost on a Quest, two players.
