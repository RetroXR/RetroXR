# ScummVM on the RetroXR PC

Use a PC tower with a CD-ROM drive, a monitor, a keyboard and a mouse. Download the ScummVM core from **Cores**. The tower remembers its DOS and ScummVM core choices separately.

## Example with The Secret of Monkey Island

Place the game data from your copy in a folder under `roms/scummvm`. Add a plain text file called `monkey.scummvm` containing the single line `monkey`.

```text
roms/scummvm/
└── Monkey Island/
    ├── monkey.scummvm
    └── … game data files …
```

The folder gives the game its library title. The marker tells ScummVM which game to run. For another adventure, use its own ScummVM game ID. A ZIP works too if it contains the marker alongside the game data. Keep one adventure per archive.

## Boot and play

1. Spawn the game disc, insert it into the CD-ROM tray, close the tray and power on the PC.
2. With only this game inserted and no installed OS, the adventure starts directly. If the startup menu appears, choose **Start ScummVM**. Choosing the installed OS boots the computer with its hard disk instead.
3. On desktop, aim at the connected keyboard or mouse and tap **F3** or **Scroll Lock**. The whole keyboard and mouse control the PC. With default controls, hold either toggle key until the ring fills to return to the room.

## If it starts DOSBox or Windows

- Check that the marker is plain text and has no hidden `.txt` suffix. For a ZIP, check the contents of the archive itself.
- Restart and select the adventure before the startup menu times out. The installed OS is the default when present.
- If ScummVM opens but cannot start the game, check the game ID and the data files for your edition. The marker alone contains no game data.
