# Connectors

Plug models the game's own leads wear, from RetroXR-models (the user's own repository, so the project's
licence and no third-party credit). Copied in unchanged: never edit a GLB here; rebuild there and copy. Each is in
RetroXR's plug frame (connector +Z, origin on the mating face, an empty `CordExit` where the cord leaves along -Z).
After a re-import, put the GLBs back to `generate_lods=false` and any extracted texture back to VRAM Compressed
(normal maps as normal maps; `texture_import_tests`).

| folder | source | worn by |
|---|---|---|
| `usb_a_plug/usb_a_plug.glb` | `generic/usb-a-plug/exports/usb_a_plug_mobile.glb` (14db39fe3) | `jvs_cable.tscn` End A, end A of every `usb_*_cable`; the GunCon 2 mod by path |
| `usb_b_plug/usb_b_plug.glb` | `generic/usb-b-plug/exports/usb_b_plug_mobile.glb` (ba75cddd1) | `jvs_cable.tscn` and `usb_b_cable.tscn` End B (`PlugB0/Shell`, rolled half round about Z and 3.12 mm back: the scene says why) |
| `rj45_plug/rj45_plug.glb` | `generic/rj45-plug/exports/blue/rj45_plug_blue_mobile_clean.glb` (31693eed2) | both ends of `ethernet_cable.tscn` |
| `jst_vl_plug/jst_vl_plug.glb` | `generic/jst-vl-plug/exports/naomi/jst_vl_plug_naomi_mobile_clean.glb` | both ends of `naomi_power_cable.tscn` |
| `vga_plug/vga_plug.glb` | `generic/vga-plug/exports/blue/vga_plug_blue_mobile_clean.glb` | both ends of `vga_cable.tscn` |
| `hdmi_plug/hdmi_plug.glb` | `generic/hdmi-plug/exports/hdmi_plug_mobile_clean.glb` (856207fb9; the WUP-008's shape without its oval) | both ends of `hdmi_cable.tscn` |
| `svideo_plug/svideo_plug.glb` | `generic/svideo-plug/exports/black/svideo_plug_black_mobile_clean.glb` (ba1dfd960; a molded 4-pin mini-DIN on `common/minidin.py`, no marks) | `PlugB0` of `n64_svideo_cable.tscn` and `ps2_svideo_cable.tscn` |
| `svideo_port/svideo_socket.glb` | `generic/svideo-socket/exports/black/svideo_socket_black_mobile_clean.glb` (b6693259b: a round collar, a nickel lip, a lit gray insert) | `svideo_port.tscn` (`SvideoSocket`, its mouth AT the zone: the plug's nose stops there, the collar 1.2 mm behind on the panel) |
| `scart_plug/scart_plug.glb` | `generic/scart-plug/exports/black/scart_plug_black_mobile_clean.glb` (ff14cd476; `common/scart.py`'s face) | `PlugB0` of the five `*_scart_cable.tscn` |
| `scart_port/scart_socket.glb` | `generic/scart-socket/exports/black/scart_socket_black_mobile_clean.glb` (ff14cd476) | `scart_port.tscn` (`ScartSocket`, its mouth AT the zone, the bezel's back 3.2 mm behind on the panel) |
| `dvi_plug/dvi_plug.glb` | `generic/dvi-plug/exports/black/dvi_plug_black_mobile_clean.glb` (5b9610323; DVI-D dual link, `common/dvi.py`) | both ends of `dvi_cable.tscn` |
| `dvi_port/dvi_socket.glb` | `generic/dvi-socket/exports/black/dvi_socket_black_mobile_clean.glb` (5b9610323) | `dvi_port.tscn` (its mouth AT the zone, 6.5 mm proud of the panel) |
| `displayport_plug/displayport_plug.glb` | `generic/displayport-plug/exports/black/displayport_plug_black_mobile_clean.glb` (5b9610323; `common/displayport.py`) | both ends of `displayport_cable.tscn` |
| `displayport_port/displayport_socket.glb` | `generic/displayport-socket/exports/black/displayport_socket_black_mobile_clean.glb` (5b9610323) | `displayport_port.tscn` (its mouth AT the zone, 2.5 mm proud) |
| `dterminal_plug/dterminal_plug.glb` | `generic/dterminal-plug/exports/black/dterminal_plug_black_mobile_clean.glb (1a942b042)` | `PlugB0` of the two `*_dterminal_cable.tscn` |
| `dterminal_port/dterminal_socket.glb` | `generic/dterminal-socket/exports/black/dterminal_socket_black_mobile_clean.glb (1a942b042)` | `dterminal_port.tscn` (mouth AT the zone, 2.5 mm proud) |
| `belling_lee_plug/belling_lee_plug.glb` | `generic/belling-lee-plug/exports/white/belling_lee_plug_white_mobile_clean.glb (f72f210dd)` | for a Belling-Lee lead (none ships yet) |
| `iec_aerial_port/belling_lee_socket.glb` | `generic/belling-lee-socket/exports/nickel/belling_lee_socket_nickel_mobile_clean.glb (f72f210dd)` | `iec_aerial_port.tscn` (barrel lip AT the zone, 13.2 mm proud) |
| `f_to_iec_adapter/f_to_iec_adapter.glb` | `generic/f-to-iec-adapter/exports/nickel/f_to_iec_adapter_nickel_mobile_clean.glb (13037bda7)` | `f_to_iec_adapter.tscn` |
| `twin_lead_port/twinlead_terminals.glb` | `generic/twinlead-terminals/exports/gray/twinlead_terminals_gray_mobile_clean.glb (4d7bbac01)` | `twin_lead_port.tscn` (1 mm behind the zone, which is between the screw seats) |
| `balun_75_300/balun_75_300.glb` | `generic/balun-75-300/exports/black/balun_75_300_black_mobile_clean.glb (30054bedf)` | `balun_75_300.tscn` |
| `dvi_i_port/dvi_i_socket.glb` | `generic/dvi-i-socket/exports/black/dvi_i_socket_black_mobile_clean.glb (da7cdfc12)` | `dvi_i_port.tscn`, the set's DVI IN (6.5 mm proud) |
| `dvi_plug/dvi_plug_<model>.glb` | `generic/dvi-plug/exports/<model>/dvi_plug_<model>_mobile_clean.glb (da7cdfc12; dvid_sl, dvii_dl, dvii_sl, dvia)` | `dvi_sl_cable`, `dvi_i_cable`, `dvi_a_vga_cable` |
| `hdmi_mini_plug/hdmi_mini_plug.glb` | `generic/hdmi-mini-plug/exports/black/hdmi_mini_plug_black_mobile_clean.glb (855108c0d)` | `hdmi_mini_cable` end A |
| `hdmi_mini_port/hdmi_mini_socket.glb` | `generic/hdmi-mini-socket/exports/black/hdmi_mini_socket_black_mobile_clean.glb (855108c0d)` | `hdmi_mini_port.tscn` (2.2 mm proud) |
| `hdmi_micro_plug/hdmi_micro_plug.glb` | `generic/hdmi-micro-plug/exports/black/hdmi_micro_plug_black_mobile_clean.glb (855108c0d)` | `hdmi_micro_cable` end A |
| `hdmi_micro_port/hdmi_micro_socket.glb` | `generic/hdmi-micro-socket/exports/black/hdmi_micro_socket_black_mobile_clean.glb (855108c0d)` | `hdmi_micro_port.tscn` (2.0 mm proud) |
| `mini_displayport_plug/mini_displayport_plug.glb` | `generic/mini-displayport-plug/exports/black/mini_displayport_plug_black_mobile_clean.glb (855108c0d)` | `mini_displayport_cable` end A |
| `mini_displayport_port/mini_displayport_socket.glb` | `generic/mini-displayport-socket/exports/black/mini_displayport_socket_black_mobile_clean.glb (855108c0d)` | `mini_displayport_port.tscn`, the tower's Mini DP OUT (2.2 mm proud) |
| `usb_c_plug/usb_c_plug.glb` | `generic/usb-c-plug/exports/black/usb_c_plug_black_mobile_clean.glb (26c268675)` | `usb_c_cable` end B, both ends of `usb_c_c_cable` |
| `usb_c_port/usb_c_socket.glb` | `generic/usb-c-socket/exports/black/usb_c_socket_black_mobile_clean.glb (26c268675)` | `usb_c_port.tscn`, for a mod's device (nothing shipped has one) |
| `usb_micro_b_plug/usb_micro_b_plug.glb` | `generic/usb-micro-b-plug/exports/black/usb_micro_b_plug_black_mobile_clean.glb (26c268675)` | `usb_micro_b_cable` end B |
| `usb_micro_b_port/usb_micro_b_socket.glb` | `generic/usb-micro-b-socket/exports/black/usb_micro_b_socket_black_mobile_clean.glb (26c268675)` | `usb_micro_b_port.tscn`, for a mod's device (nothing shipped has one) |
| `usb_mini_b_plug/usb_mini_b_plug.glb` | `generic/usb-mini-b-plug/exports/black/usb_mini_b_plug_black_mobile_clean.glb (26c268675)` | `usb_mini_b_cable` end B |
| `usb_mini_b_port/usb_mini_b_socket.glb` | `generic/usb-mini-b-socket/exports/black/usb_mini_b_socket_black_mobile_clean.glb (26c268675)` | `usb_mini_b_port.tscn`, for a mod's device (nothing shipped has one) |
| `hdmi_port/hdmi_socket.glb` | `generic/hdmi-socket/exports/hdmi_socket.glb` (096cc328c; a short Blender script, not cartkit) | `hdmi_port.tscn` (`HdmiSocket`, 0.8 mm behind the zone: the plug stops on its surround) |
| `hpdb50_plug/hpdb50_plug.glb` | `generic/hpdb50-plug/exports/naomi/hpdb50_plug_naomi_mobile_clean.glb` | both ends of `gd_cable.tscn` |
| `jamma_plug/jamma_plug.glb` | `generic/jamma-plug/exports/keyed/jamma_plug_keyed_mobile_clean.glb` (the keyed model, d5aebc2ac) | both ends of `jamma_cable.tscn` (`Shell` turned half round about Z; its harness leaves along the plug's -Y, which the rope's exit axes say) |
| `toslink_plug/toslink_plug.glb` | `generic/toslink-plug/exports/black/toslink_plug_black_mobile_clean.glb` (edd1d6092; JIS F05, its clear `DustCap` a node of its own) | both ends of `toslink_cable.tscn` (`DustCap` hidden in the scene) |
| `ps2_plug/ps2_plug_purple.glb` | `generic/ps2-plug/exports/purple/ps2_plug_purple_mobile_clean.glb` | the PC keyboard's lead (`RetroKeyboard.PLUG_MESH`, through `ControllerPlug.set_plug_mesh`) |
| `ps2_plug/ps2_plug_green.glb` | `generic/ps2-plug/exports/green/ps2_plug_green_mobile_clean.glb` | the PC mouse's lead (`RetroMouse.PLUG_MESH`) |
| `trs_plug/trs_plug.glb` | `generic/trs-plug/exports/lime/trs_plug_lime_mobile_clean.glb` | both ends of `trs_cable.tscn` |
| `trs_plug/trs_plug_black.glb` | `generic/trs-plug/exports/black/trs_plug_black_mobile_clean.glb` | the headphones' plug (`HeadphonesPlug.PLUG_GLB`, its mesh and CordExit taken in `_ready`) and both ends of `sega_cd_mixing_cable.tscn` |
| `trs_rca_adapter/trs_rca_adapter.glb` | `generic/trs-rca-adapter/exports/mini/trs_rca_adapter_mini_mobile_clean.glb` (the 3.5 mm model) | the whole block of `trs_rca_adapter.tscn` (`PlugA0/Shell`; its `RcaJackL`/`RcaJackR` mouths are where the jacks' zones stand) |
| `scart_adapter/scart_adapter.glb` | `nintendo/snes/scart-adapter/exports/snsp015/scart_adapter_snsp015_mobile_clean.glb` (8bd0b3a6d; Nintendo's SNSP-015, no marks but its jacks' names) | the whole block of `scart_adapter.tscn` (`PlugA0/Shell`, **turned a quarter about X**: the model's own frame has the shell along -Y and the lettering +Z; its `RcaJack*` mouths are where the jacks' zones stand) |
| `barrel_plug/barrel_plug_<key>.glb`, `barrel_plug_<key>_l.glb` | `generic/barrel-plug/exports/<key>[_l]/barrel_plug_<key>[_l]_mobile_clean.glb`, keys `5521`, `5525`, `3513`, `eiaj01`, `eiaj02`, `eiaj03` | an AC adapter's DC plug when its row names no `plug_model` (`DcPlugShape.model_path`: the L one where `plug_mm` is much taller than wide); `PowerBrick` tints `BPLUG_Body` to the row's `cord`. Keyed plugs keep `DcPlugShape`'s primitive |
| `rca_plug/rca_plug.glb` | `generic/rca-plug/exports/yellow/rca_plug_yellow_mobile_clean.glb` | not worn as a scene: `DevTools/gen/extract_rca_plug.gd` bakes its `Plug` mesh into `Scenes/Objects/cables/rca_plug_yellow.res` on the shared connector shader (the molding in the tinted satin class, so every lead still colors its own plugs; the metal plated; the bore's floor and the cord's mouth dark), which every composite, audio and speaker lead wears |
| `mains_plug/mains_plug_<model>.glb` | `generic/mains-plug/exports/<model>/mains_plug_<model>_mobile_clean.glb`, models `nema`, `nema_pol`, `nema5`, `nema5_ivory`, `euro`, `schuko`, `uk`, `uk3`, `au`, `au3`, `ch`, `it`, `dk`, `za`, `br`, `m`, `in`, `il` | not worn as scenes: `DevTools/gen/extract_mains_plugs.gd` bakes each one's `Plug` mesh into `Scenes/Objects/cables/<plug>.res` (moved so its pins land where MainsSpecs puts them, its CordExit kept as the mesh's `cord_exit` metadata), which every mains cord, the power strip and the extension cord wear; then `gen_mains_cords.gd` refits the cords' boxes |
| `iec_c13_plug/iec_c13_plug_{c13,c17}.glb` | `generic/iec-c13-plug/exports/{c13,c17}/iec_c13_plug_{c13,c17}_mobile_clean.glb` | not worn as scenes: `DevTools/gen/extract_mains_plugs.gd -- --c13` bakes the `Plug` mesh into `Scenes/Objects/cables/iec_{c13,c17}_plug.res`, the appliance end of the grounded cords and the C17 lead |
| `cbm_serial_plug/cbm_serial_plug.glb` | `commodore/c64/serial-plug/exports/c64_serial_plug_mobile_clean.glb` (5ff30fd15; the mobile chain at the Quest budget) | both ends of the serial-bus drives' cable (`UnitLead.PLUG_GLBS` `cbm_serial`, a `Shell`; ConnectorShapes' plug stays its collider and fallback) |
| `cbm_cassette_plug/cbm_cassette_plug.glb` | `commodore/c64/datasette-plug/exports/c1530_plug_mobile_clean.glb` (5ff30fd15) | the Datasette's lead (`PLUG_GLBS` `cbm_cassette`) |
| `amiga_disk_plug/amiga_disk_plug.glb` | `commodore/amiga/floppy-drive/exports/plug/amiga_floppy_plug_mobile_clean.glb` (f453e6536; the front bar blank on the clean chain) | the 1010's lead (`PLUG_GLBS` `amiga_disk_plug`) |
| `a1000_keyboard_plug/a1000_keyboard_plug.glb` | `commodore/amiga1000/keyboard-plug/exports/a1000_keyboard_plug_mobile_clean.glb` | both ends of the A1000 keyboard's cable (`PLUG_GLBS` `amiga1000_keyboard_plug`) |
| `amiga_mouse_plug/amiga_mouse_plug_<a500, a1000>.glb` | `commodore/amiga/mouse-plug/exports/<edition>/amiga_mouse_plug_<edition>_mobile_clean.glb` (5ff30fd15; the a500's clean top has no logo well) | the tank mice's cords (`AmigaMouse.PLUG_MODELS`; a mod's `plug_mesh_path` wins) |
| `c1351_mouse_plug/c1351_mouse_plug.glb` | `commodore/c128/mouse-1351-plug/exports/c1351_mouse_plug_mobile_clean.glb` (5ff30fd15) | the 1351's cord (`C1351Mouse.PLUG_MODEL`; a mod's `plug_mesh_path` wins) |
| `cbm_av_plug/c64_av_plug.glb`, `vic20_av_plug.glb` | `commodore/c64/av-plug/exports/c64_av_plug_mobile_clean.glb`, `commodore/vic20/av-plug/exports/vic20_av_plug_mobile_clean.glb` (5ff30fd15) | `PlugA0/Shell` of `c64_av_cable`, `c64_lca_cable`, `c128_av_cable`, `c128_lca_cable` (the 8-pin; the 128's A/V DIN is the same) and `vic20_av_cable` |
| `cbm_power_plug/c128_power_plug.glb`, `amiga500_power_plug.glb` | `commodore/c128/psu/exports/plug/c128_power_supply_plug_mobile_clean.glb`, `commodore/amiga500/psu/exports/plug/a500_power_supply_plug_mobile_clean.glb` (5ff30fd15) | the C128 and A500 supplies' DC plugs (their PowerBrickCatalog rows' `plug_model`; a mod's wins) |
| `svideo_rca_adapter/svideo_rca_adapter.glb` | `generic/svideo-rca-adapter/exports/black/svideo_rca_adapter_black_mobile_clean.glb` (5ff30fd15) | `PlugA0/Shell` of `svideo_rca_adapter.tscn` (it draws its own socket: `SvideoIn/SvideoSocket` is hidden) |
| `rca_svideo_adapter/rca_svideo_adapter.glb` | `generic/rca-svideo-adapter/exports/black/rca_svideo_adapter_black_mobile_clean.glb` (5ff30fd15) | `PlugB0/Shell` of `rca_svideo_adapter.tscn` (YIn and CIn at its RcaJackY / RcaJackC mouths, `show_jack` off) |
| `amiga_rgb_plug/amiga_rgb_plug.glb`, `amiga_rgb_de9_plug.glb`, `amiga_rgb_din_plug.glb` | `commodore/amiga/rgb-plug/exports/cbm/amiga_rgb_plug_cbm_mobile_clean.glb`, `commodore/amiga/rgb-de9-plug/exports/amiga_rgb_de9_plug_mobile_clean.glb`, `commodore/amiga/rgb-din-plug/exports/amiga_rgb_din_plug_mobile_clean.glb` (34fe3e1b9; Commodore's die-cast DB-23 and DE-9 backshells and the 1084 cable's beige 6-pin DIN, from the one photograph of an original CABLE 1084) | `PlugA0/Shell` (the DB-23) of `amiga_1080_cable` and `amiga_1084_cable`, `PlugB0/Shell` of each (the DE-9, the DIN key down). The DB-23 and DE-9 origins are the MALE shell's rim, where `RGBAnchor` / `RGBIAnchor` stand |

The mains wall plugs replaced `gen_power_connectors.gd`'s baked ones and the RCA plug `gen_rca_plug.gd`'s (2026-12-01). The PS/2 and 3.5 mm plugs replaced `DevTools/gen/gen_ps2.gd`'s and `gen_trs.gd`'s baked plugs (2026-11-15); the sockets
are still those generators' `.res`, and the old plug `.res` files stay for them. Both were mods (`xenu.usba`, `xenu.rj45`) until 2026-11-14. An old `xenu.rj45` still installed changes nothing: it
skips a plug that already has a `Shell`, and lays the same cord colour and thickness the scene now has.

The Amiga monitor cables' plugs (2026-12-17) replaced `PrimitivePlugBody`'s boxes (the script is gone). The Commodore stand-ins' plugs (2026-12-16) replaced ConnectorShapes' built DB-23, serial DIN, edge plug and 4P4C, the
tank mice's and the 1351's built DE-9s, DcPlugShape's square DINs and the A/V leads' cylinder DINs; the builders stay
as the fallback and the leads' colliders.
