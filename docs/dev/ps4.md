# PlayStation 4

Three consoles, the pad, its two accessories and three stands, all in primitives; the core is shadPS4
(`shadps4_libretro`), which the buildbot has for 64-bit Windows and Linux alone. xenu.ps4, xenu.ps4slim, xenu.ps4pro,
xenu.ps4pad, xenu.ps4backbutton, xenu.ps4charger and xenu.ps4stand put RetroXR-models' `sony/ps4` on them. Parts by
name: see hyperscan.md.

- **Consoles** (`RetroSystemModelPs4`, `...Slim`, `...Pro`; `ps4_primitive`, `ps4slim_primitive`, `ps4pro_primitive`).
  HDMI OUT is the console's one A/V port with picture and sound (`rf_feed`): no captive lead. `draws_sockets` is false
  in a mod's case, whose file has its own. The first console's POWER and EJECT are touch strips: `Power_Touch` and
  `Eject_Touch`, invisible, are made in `_wire_case`, so a mod's case gets them too.
- **What the core is told** (`get_forced_core_options`): `shadps4_neo_mode` by which console it is, and
  `shadps4_controllers`, up to the last USB port with a pad on it when the game starts. More would be players who are
  not there. A pad plugged in later than that is not seen by the game.
- **DualShock 4** (`DualShock4`): USB-A to Micro-B lead, then pairs. The core has CROSS B, CIRCLE A, SQUARE Y,
  TRIANGLE X, OPTIONS START and the touch pad's click SELECT; nothing for SHARE, PS, motion or where the touch pad is
  touched. The light bar is the game's own (player's color; orange while charging), not the running game's.
- **Back button attachment** (`Ps4BackButton`) goes in the pad's `BackButtonSeat`; its paddles join the PAD's
  `ControlPoke` targets, so a press is the pad's button. Three profiles, saved (`profile`), read off a photographed
  unit; the display names the RIGHT paddle first, as it is read from behind.
- **Charging station** (`Ps4ChargingStation`): `Pad1Seat`, `Pad2Seat`, `PowerInlet` (EIAJ-02 underneath, brick
  `ps4_charger_adaptor`). The plug and the attachment want the same port, so each refuses a pad that has the other.
  No charge is modeled.
- Both seats are in `ScenePersistence.MOD_ZONE_GROUP`, which is all that saves what is in them.
- **Stands** (`StandCatalog` `ps4_stand_*`), on the console's RIGHT end; a row fits the stand-in's id and the mod's.
- **Not built, because the core has no device for them:** the PlayStation Camera, PlayStation VR, the USB wireless
  adaptor and the headsets. Their models are in RetroXR-models with no mod.
- Not run here with the core or a game. Not worn in a headset.

`Tests/ps4_tests.tscn` (`-- --part=<console id>|pad|wired|dock|stands|save` runs one part).
