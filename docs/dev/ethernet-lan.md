# Ethernet LAN — network adapters, a patch lead and an eight-port hub

A GameCube with its Broadband Adapter (DOL-015) and a fat PlayStation 2 with its
Network Adapter (SCPH-10281) are each an RJ45 socket in the room. An Ethernet cable
from that socket to a hub — or straight to another console's — puts the consoles on
one LAN, the way a LAN party was cabled. Mario Kart: Double Dash!! shows **LAN MODE**
on its title menu, and Gran Turismo 4's **Multi-LAN Race** links up to six consoles.

## The wire: `ethernet`

Both cores speak the same protocol on the frontend's link bus (LinkCoordinator, the
serial-link API the other leads use):

- **one message is one Ethernet II frame**: destination MAC first, no preamble, no
  FCS. A full 1514-byte frame fits `MAX_PAYLOAD` (4096).
- **a message goes to everyone on the bus**, as a hub repeats a frame to every port.
  A core drops what is not addressed to it, exactly as a NIC's filter does.
- the bus is `LinkConnectGroup` over every console the room's walk finds; there is no
  switch, router or DHCP server on the wire. Each core answers its own console's DHCP
  locally, with an address only it holds (`10.x.y.z/8`, the tail of its MAC; gateway
  `10.0.0.1`, where nothing answers), so a game's "obtain automatically" just works.

Because both cores speak `ethernet`, a GameCube and a PlayStation 2 can share one
hub. They hear each other's broadcasts and ignore them.

## The core halves

**PS2** (our fork, branch `ethernet-lan`, `pcsx2/DEV9/link_eth.{h,cpp}` and
`link_adapter.h`). The SPEED expansion's SMAP gets a `LinkAdapter` NetAdapter; the
console attaches **link port 1** (i.LINK is 0). Core option `pcsx2_dev9_eth`:
`disabled` (no adapter), `enabled` (Sockets — the host's own network, which the room
never offers), `link` (the cable). Read at content load. MAC `00:04:1F` + bytes salted
with the frontend's handle, so consoles sharing a BIOS still differ. The adapter's
time is the IOP's: a 1 ms promise, half-promise grain, an ETH IOP event, and the
ETHiopReset/ETHvsync alignment FW.cpp uses for i.LINK, so cabled consoles line their
frames up instead of taking turns. Env: `LRPS2_ETH_LOG`, `LRPS2_ETH_PCAP=<dir>`
(one pcap per console), `LRPS2_ETH_DIAG`, `LRPS2_ETH_AHEAD_US`, `LRPS2_ETH_ALIGN`.

**Dolphin** (our fork, branch `ethernet-lan`, `Core/HW/EXI/BBA/LinkBBA.cpp`,
`DolphinLibretro/EthernetLink.cpp`). A new EXI device, `EXIDeviceType::EthernetLink`
(**15**), is the BBA with `BBADeviceType::Link` behind it; the console attaches **link
port 4** (0–3 are the controller sockets). Core option `dolphin_gc_sp1`: `"15"` is the
Ethernet Link Cable, `"255"` nothing. Read at boot. The MAC is Nintendo's OUI and three
random bytes, made per run and never written to the config. A CoreTiming event
(`BBALinkTick`) polls the bus with a 1 ms promise.

## The Xbox (xemu)

Every original Xbox has its RJ45 socket on the console, and system link (Halo's
SYSTEM LINK PLAY, up to 16 consoles) was two of them on a crossover cable or a
hub: no DHCP server, the console addresses itself. Our xemu fork
(`~/libretro-cores-retroxr/xemu`, branch `retroxr`, `ui/libretro/net.c`) puts a
client on the NIC's QEMU hub (where standalone xemu's NAT/UDP/pcap netdev goes)
and speaks `ethernet` on **link port 0**. Frames the NIC sends are broadcast on
the bus; frames from the bus go to the NIC, which filters on its own MAC.

**The machine is never held at a tick.** QEMU free-runs on the wall clock and
cannot be stepped, so a 1 ms main-loop timer calls `advance(now, now + 60 s, 0)`:
it publishes its virtual clock (ns) with a horizon far ahead, so a timed peer on
the same hub (a PS2) is never bounded by it, and requests 0, which the
coordinator grants at once (`ceiling >= request`). A request at its own position
would BLOCK the QEMU main loop whenever a peer's horizon trailed it. Frames are
handed over as they arrive; their ticks are ignored. The NIC's link
(`qmp_set_link("nvnet.0")`) is UP while the bus has another console attached,
which the dashboard and games read as the cable.

**Several Xboxes in one process.** QEMU builds one machine per process copy and
holds its disk open, so the core used to forward every later copy to the first
and refuse a second console. It now keeps a registry of machines BY CONSOLE
NUMBER (core option `xemu_console`, 1-8, read at load; README "How it works"): a
copy loading content drives that console's machine wherever it runs (parked
since an earlier game) and creates one only when the console has none. Each copy
of the DLL links its own glib/SDL/QEMU statically, so two machines share nothing
but the process. Console 1 keeps `<save>/xemu/xemu/`; console N
`<save>/xemu/xemu/console<N>/`, a disk copied from the system folder (never in
place) and an EEPROM **generated, never copied**: a copy carries console 1's MAC,
and two consoles with one MAC cannot talk. Each copy registers its own Win32
window class (`SDL_RegisterApp`, video.c) for the GL path's hidden SDL window,
or the second console's SDL would fail to register `SDL_app`.

In the room, `RetroSystem.BUILTIN_ETHERNET_PORTS` (`{"xbox": 0}`) gives every
Xbox its socket whatever shell it wears (`builtin_ethernet_link_port()`: the
model's hook first, as a slim PS2's). `XboxStorage` picks the console number: a
starting Xbox takes the LOWEST no running Xbox holds, pinned through
`forced_options_for` (`xemu_console`), so one Xbox is always console 1 with the
disk it always had; only a ninth is refused. Its Memory Units and save backup
follow the number (`XboxStorage.unit_path(..., console)`,
`XboxHddSaves.hdd_path(console)`).

## The Dreamcast (flycast)

Our flycast fork (`~/libretro-cores-retroxr/flycast`, branch `retroxr`,
`shell/libretro/ethernet_link.cpp`) gives the Broadband Adapter (HIT-0400) a third
network service beside picoTCP and DCNet: the link bus, **link port 4** (0-3 are the
controller sockets, as on a GameCube), protocol `ethernet`. Core options, both read
at load: `reicast_emulate_bba = enabled` (the adapter instead of the modem) and
`reicast_bba_link = enabled` (its port is the cable, not flycast's Internet). The
room must pin BOTH when the adapter is seated and both off without it. In the room the
adapter goes in the bay at the console's right rear, where a fresh console has its modem:
one or the other (`ethernet_tests` `dreamcast/stock/`).

- **Pacing** is the GameCube adapter's: an SH-4 scheduler event meets the bus with a
  1 ms promise, twice per promise (1/60 s while alone); a frame lands at the SH-4
  cycle it is stamped for, handed to the RTL8139 on the emulation thread
  (`bba_link_deliver`). Clock rate 200 MHz. Joined when the game first brings the
  chip up; `retro_unload_game` detaches before stopping the machine.
- **Every console its own MAC** (SEGA's OUI `00:d0:f1`, a random tail per run; flycast
  stock is `0c:0a:0f:0e:00:00` for every console) and its own DHCP, 10.x.y.z/8 from the
  MAC the request carries (a savestate can bring an older MAC back).
- **The router is inside the console too.** DHCP names 10.0.0.1 as gateway and DNS; the
  console answers ARP for it, "no such name" to every DNS question and a TCP reset to
  every connection, and drops anything else sent to it. Without that, Quake III waits
  on "Configuring..." for ever, ARPing its gateway. (Dolphin and the PS2 fork do not
  answer for their router; a GameCube or PS2 game that looks one up would hang the same way.)
- Env: `FLYCAST_ETH_DIAG` (meets and wait per 2 s), `FLYCAST_ETH_LOG` (one decoded line
  a frame: ARP, IP/ports, DNS names; 400 at most), `FLYCAST_ETH_AHEAD_US`,
  `FLYCAST_ETH_DNS_ROUTER` (every name resolves to the router: an experiment).

**Several Dreamcasts in one process needed a fix of their own** (fork commit
`ca3a29395`, Windows): each copy of the DLL installs a first-in-chain vectored
exception handler, which sees every thread's faults, so the copy loaded last caught
the first one's fastmem faults and fail-fasted the process (`[GPF] unhandled access`)
seconds after boot. An access violation a copy does not own now goes on to the next
handler. Before it, two Dreamcasts could never run in the room on Windows.

## The room half

| class | what it is |
|---|---|
| `EthernetPort` | a `PsxLinkPort` taking `ethernet_plug`; `get_machine()` walks through a `RetroExpansion` to the console it is seated on; `get_hub()`; a link LED |
| `EthernetCable` | a `PsxLinkCable` (`ethernet_cable.tscn`, 2.4 m blue Cat5e, 6 mm cord, both ends wearing the RJ45 plug model, `imported-assets/connectors/rj45_plug`: a `Shell` rolled half about Z so its latch meets the socket's, and its `CordExit`; it was the `xenu.rj45` mod's until 2026-11-14), in group `ethernet_cable` |
| `EthernetHub` | a pickable box with eight `EthernetPort`s (`Port1`..`Port8`) |
| `EthernetBus` | the static resolver every lead defers to — ILinkBus's shape |
| the adapters | expansion units `gamecube_broadband_adapter` (socket `serial_port_1`) and `ps2_network_adapter` (`expansion_bay`), each row carrying `ethernet_port` |

**The socket is on the CARD.** A unit whose row has `ethernet_port` grows an
`EthernetPort` named `EthernetPort` on its +Y face — the end left showing once
`seat_back_card_slot` has put it through the console's back panel (the stand-in box
seats both cards there, clear of the A/V row and the i.LINK socket). On the table the
socket is nobody's; seated, it is the console's. Seating or pulling the card fires
`host_changed`, and the card asks the lead in its socket to `_resolve()` — nothing
else would, because the lead itself did not move.

**Seating the card is what switches the core's adapter on**
(`ForcedCoreOptions.ethernet_adapter`): `dolphin_gc_sp1` 15/255 and
`pcsx2_dev9_eth` link/disabled, both directions, so a stale option file never leaves a
console with a network it has no card for. The Wii is always pinned to 255 (it shares
`dolphin.opt`). Both cores read the option once, at load, so a card moved while the
console runs shows a toast: switch it off and on for it to count.

**A slim PS2 has the socket built in.** A model returns its link port from
`RetroSystemModel.builtin_ethernet_port()` (default -1) and places the socket in
`place_builtin_ethernet_port`; `RetroSystem` then builds it on the console, and
`_hardware_ids()` counts the Network Adapter as present for the forced options without
naming a card among what is seated (`expansion_ids()` is for boot recipes and saves). Such a shell takes no network card: it has no bay
(`RetroSystem._accepts_expansion_in`). `xenu.ps2slim` 0.5.0 opts in, on its shell's
`NetworkPort` marker.

**No lead decides its own LAN.** `EthernetBus.settle` walks every lead, unions each
lead's two ends (a console through its adapter, or a hub), and calls
`LinkConnectGroup` once per connected set of two or more consoles, each with ITS port
(4 for a GameCube, 1 for a PS2), ordered by `LinkCable.stable_key`. Stale LANs are
parted first and only their orphans disconnected — ILinkBus's reasoning, kept in a
separate bookkeeping so a settle of one wire never parts the other's buses. A lead's
`linked_machines()` is the whole LAN, its plugs are in `any_link_plug`, so
`RetroSystem.net_link_bus()` finds a hub's far consoles; `net_refresh_link_cables`
rejoins a LAN once per frame however many spokes ask. A console switching back on
re-states its LAN after `RESTATE_COOLDOWN` frames, for `ILinkBus.watch`'s reason.

**The real consoles' openings have covers, and the card goes in place of one.**
A model whose shell has the cover calls `RetroSystemModel.build_port_cover_slot`
from its `configure_unit_socket` (xenu.gamecube on `SerialPort1`, xenu.ps2 on
`ExpansionConnector`; the SCPH-10000 has no bay and shuts the socket). The cover is
a `PortCover` (`Scripts/Objects/port_cover.gd`) -- NOT an `ExpansionCover`: a mod
that dresses that class dresses every subclass too (`ModHooks._matches`), so the
N64 mod would have put its lid on a GameCube. It fits only its own socket (group
`port_cover:<socket>`, the slot's `snap_require`). The gate is the base model's and
runs both ways: cover on, the socket is `enabled = false`; card in, the slot is.
`RetroSystem._seed_port_cover` puts one on a NEW socket only (never after the
player took it off), in the console's `model_variant`; a save writes
`port_covers: {socket: ref|null}` for every console with slots, so a console with
no such key is from before covers and gets them on load (`seed_port_covers`). The
cover's own record is `port_cover` with `cover_socket` and `cover_size`. The stand-in
box has no covers. The adapters' real shells are `xenu.gcbba` and
`xenu.ps2netadapter`; a shell's `jack` (`ExpansionCatalog.ethernet_jack_of`) puts the
`EthernetPort` in the model's jack and turns its own recess and plate off.

Spawn menu: the cable and the hub under the GameCube and the PlayStation 2. Saves: the
lead is a `LEAD_SCENES` row, the hub a pose-only `PLAIN_SCENES` row; a plug records its
socket as the card (`EthernetPort.get_device()` stops at a `RetroExpansion`), the hub
(`on_av_topology_changed` no-op) or the console. `netplay_session.LINK_PORTS` is
`[0, 1, 4]`.

## Verified with the real cores (2026-10-21)

Driven with `DevTools/link/lan_probe.tscn` (windowed, per-console roots, a command file;
its header has the usage):

- **Mario Kart: Double Dash!!**, two GameCubes: LAN MODE appears, "2 Nintendo
  GameCube systems are connected", a Versus race on Mushroom Bridge finished 1st/2nd at
  60 fps (~18000 frames). The probe sets `SetControllerPortDevice(0, 1)` for a pad, and
  MKDD's menus want the analog stick and long holds.
- **Gran Turismo 4**, two PlayStation 2s: a full Multi-LAN Race, P1/P2, identical race
  clocks, 60 fps, ~5000 frames each way. GT4's procedure: create a network
  configuration (DHCP: yes); the HOST is set at the race menu → Option → Options → LAN
  Settings (Host: Yes, No. of Players: N), which does not survive a reboot; clients
  Connect first, the host last. `DevTools/link/gt4_lan_two.txt` is the scripted walk.

- **Gran Turismo 4**, **six** PlayStation 2s, GT4's most: host at No. of Players 6, five
  clients waiting, all six on one Course Select, Car Select and grid, P1 to P6 live,
  race clocks within 17 ms, ~178,000 frames each way by mid-lap. About 31 fps locked
  together in the race (six software GS in one process on a 10-core Ryzen AI 9; menus
  hold 60). It took two things outside the cable: the PS2 fork's `NearHold`
  (`pcsx2/Memory.cpp`, commit `2c06374fa`) -- six copies of the core in one process
  could not place their code cache in reach of their image, and the fourth to sixth
  died with `0xC0000409` before the cable was even plugged in -- and the probe's
  `--stagger=3`, since six consoles brought up in one frame also took the process
  down. **A network configuration belongs to the console that made it**: a memory
  card copied from another console has its configuration refused ("created on
  another console") and must make its own (Name via START's on-screen keyboard).

- **Halo: Combat Evolved**, two Xboxes (2026-12-07, `lan_probe --core=xemu
  --count=2 --stagger=5`, Rev 2 XISO cut from the redump image at 0x18300000):
  MULTIPLAYER > SYSTEM LINK PLAY on both, console 1 creates a game (Y), console 2
  lists it ("Accepting Players") while the host is still choosing the map, joins
  with A, both ENLISTED PLAYERS screens show both Xboxes, one countdown, and both
  load Battle Creek Slayer: both scoreboards list both players. Both at 60 fps
  throughout, 2,469 / 2,230 frames each way and 0 dropped; the link goes up as the
  hub is cabled and down at detach. The probe pins `xemu_console` = i + 1 per root.
  `XEMU_LIBRETRO_LOG` reopens the WHOLE process's stdout, so the probe's own
  `[lan]` lines land in that file.

- **Halo 2**, two Xboxes (2026-12-08, the fork rebased on upstream xemu, GL and Vulkan, same
  `lan_probe` roots): each console makes a profile on first boot (Create New Profile, DONE,
  Don't Sign In; later boots offer it), then SYSTEM LINK; the host's Create New Game appears in
  the other's AVAILABLE GAMES as "Pregame (open)", it joins (2 players in party; Halo 2 renames
  a second Halo0001), and Slayer on Ivory Tower plays with both clocks and scoreboards agreeing.

- **Halo: Combat Evolved**, **three and four** Xboxes on one hub (2026-12-08, `lan_probe
  --core=xemu --count=3|4`, roots `c0`-`c3`, the probe pinning consoles 1-4): every console lists
  the host's game, joins, and every ENLISTED PLAYERS screen shows all of them; Slayer on Battle
  Creek plays on all. Four consoles: all at 60 fps, 100% of each one's flips reached the
  frontend, 10-15 frames over 50 ms each in a scripted 1.5-minute match and none over 100 ms; the
  host sent 24,306 frames (it relays to three), each client took ~14,100. The process held
  4.2 GB (~1 GB a console). With three, a console compiling a shader cost the other two a few
  100-140 ms frames of their own (one GL driver in one process), as with two.

- **Two Dreamcasts** (2026-12-08, `lan_probe --core=flycast --hw=7`, flycast fork
  `ea331c826`; on Vulkan too after `a52ab3e9f`): Quake III Arena (USA) on both, INTERNET GAME, each gets its own lease
  (e.g. 10.63.218.189 and 10.93.98.199), the in-console router answers its ARP and its
  DNS (`master.id-q3a.games.sega.net`, `master.quake3arena.com`, `authorize...`,
  `motd...`), and both reach the ARENAS browser ("No response from master server").
  MORE > SPECIFY with console 1's address typed on console 0, then INFO: console 0
  ARPs 10.93.98.199, console 1's own stack answers with its MAC, and the unicast UDP
  query (27960) arrives. Both run at the game's 30 fps; each console waits ~10% of wall
  time at the cable (`FLYCAST_ETH_DIAG`). **No Dreamcast-to-Dreamcast GAME has been
  played**, and with these two discs none can be: Quake III on Dreamcast is a client of
  PC servers (no host option), and Unreal Tournament will not open its network mode
  without a GameSpy master (`master.gamespy.com`, TCP 28900: "Unable to communicate
  with the Master Server", also with every name pointed at the router). A PC Quake III
  server, or a GameSpy master emulator, on the hub would be the way to either.

Not yet run: a Dreamcast game that one Dreamcast hosts, Dreamcasts in the room itself
(the adapter's room object is being modelled separately), the Quest and Linux builds of
the fork, more than two GameCubes, and a GameCube and a PS2 on one hub with cores
(the room's walk for that is tested; the cores ignore each other's frames by design),
six PS2s inside the room itself rather than the probe, Xboxes cabled in the room
(the walk is tested, `ethernet_tests xbox/`), more than four Xboxes, the
Quest (one machine per DLL copy on Android too, untested) and an Xbox and another
console on one hub with cores.

## Known issues

- FIXED (fork `a52ab3e9f`): **Quake III Arena lost the Vulkan device at the cut from its
  intro to its menu** (v11 and v12, adapter on or off; Windows logged a LiveKernelEvent
  141, the process died with nothing logged; D3D11 played). Not the cable: a blanked
  Dreamcast screen is a 1x1 texture of the border colour, flycast's libretro Vulkan context
  published it as a 1x1 image while `video_cb` announced 640x480, and libretro-godot copies
  the announced size out of the image (the validation layer, from MSYS2's
  `mingw-w64-x86_64-vulkan-validation-layers` with `VK_ADD_LAYER_PATH`: "extent.width (640)
  exceeds ... width extent (1)"). The context now draws every frame into an image of the
  announced size ("a 1x1 frame presented as 640x238" in the log) and its images carry
  TRANSFER_SRC. Repro: `lan_probe`'s `save`/`load` -- a state saved in the intro under
  D3D11, loaded under Vulkan, then Start; it crashed every time, and plays after.
  Any flycast game that blanks the screen hit the same overrun.

- **GT4 with the hardware Vulkan GS faults the GPU at the LAN car select** (nvlddmkm
  Event 13 "WIDTH CT Violation", then a reset and VK device lost). Not the cable — the
  same scene in software GS (`Software (HW)` in the probe's roots) runs. The peer then
  waits on the dead console forever, which is what a lockstep link is meant to do.
- Netplay does not replicate a card being seated (pre-existing: no expansion seating
  crosses the network), and pcsx2 is not in `NetplayCores`, so a PS2 LAN is local only.

## Tests

`ethernet_tests` (226 checks): plug gating both ways against i.LINK, the cable scene
and its sweep group, the spawn and save rows, the catalog rows and forced options, the
hub's eight sockets with facing and a seated plug outside the box, each adapter's socket
on the table and seated (owner, save round trip, facing out of the console, the core's
option on and off), a slim shell's built-in socket, a three-PS2 LAN through a hub
(pull a spoke, then another), two GameCubes and a PS2 across two chained hubs with
their own ports, and a card pulled out of a console taking it off the LAN and back. `xbox/`: two
Xboxes on one lead through their built-in sockets (port 0 each), pulled apart, then an Xbox and a
PS2 on one hub (mutation-checked: without `BUILTIN_ETHERNET_PORTS` an Xbox has no socket). `cover/`: the
two-way gate, seeding (fresh, again, over a seated card), keying against other
sockets and N64 lids, the save record round trip and its validation; `jack/`: a
mod shell's jack (mutation-checked: an always-open socket fails two cases).
