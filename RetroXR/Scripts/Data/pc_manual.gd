## PcManual — the PC Building Manual: a short PDF written by the game itself (SimplePdf), so there is no file to ship, license or keep in
## step with the parts. It is made into `user://manuals/` the first time it is asked for (and again when its text changed), and spawned as an
## ordinary PDFBook. The words are RetroXR's own; the figures it quotes are the catalog's (PcPartCatalog).
class_name PcManual
extends RefCounted

const FILE_NAME := "PC Building Manual.pdf"
const FOLDER := "user://manuals/"
const TOKEN := "pc_manual"
const TITLE := "RETRO XR PC Tower - Builder's Manual"


## The pages: each an Array of blocks [kind, text]; kind "h1" / "h2" / "p" / "b" (bullet) / "n" (numbered) / "box" / "figure" / "gap".
static func pages() -> Array:
	return [
		[
			["title", "RETRO XR PC Tower"],
			["sub", "Builder's Manual"],
			["gap", ""],
			["p", "This tower comes open. Nothing in it is painted on: the motherboard, the processor, the memory, the cards, the drives and the hard disks are parts you can pick up, put in and take out, and the machine runs on what is in it."],
			["h2", "Two ways to run it"],
			["box", "WITHOUT a hard disk - direct emulation. Put a floppy or a disc in and the PC starts it directly, the way a games console does. It is the right way to play a DOS or Windows game: take the hard disk out to get it."],
			["box", "WITH a hard disk - a real PC. An operating system is installed on the disk and stays there, as on the real thing. Slower to set up, and it is the realistic experience."],
			["p", "Spawned PCs come with a hard disk, still empty. Until an operating system is installed on it, a floppy or a disc in the drive starts directly as if there were no disk. Take the disk out any time to go back to direct emulation."],
		],
		[
			["h1", "What you need"],
			["p", "A PC will not start until it has the parts below. The screen says which one is missing when you press the power button."],
			["h2", "Always"],
			["b", "A motherboard. It decides which processors, which memory and how many cards fit."],
			["b", "A processor that fits the board: a 486 board takes 386 and 486 processors; the Slot 1 board takes the Pentium II and III cartridges."],
			["b", "Memory of the board's kind: SIMM sticks for the 486 board, DIMM sticks for the later one."],
			["b", "A video card. Its VGA socket is where the monitor's cable goes."],
			["h2", "To start something"],
			["b", "A floppy drive (3.5 or 5.25 inch) or a CD-ROM drive for what you put in it, or a hard disk with an installed system."],
			["h2", "If you like"],
			["b", "A sound card (the green jack is its line out), a 3dfx Voodoo card for the games that use one, a second drive in the spare bay, a second hard disk."],
		],
		[
			["h1", "Putting it together"],
			["n", "Take the side panel off: grab it and pull. While it is on, nothing inside can be touched."],
			["n", "Stand the motherboard against the back wall of the case, its components facing the open side."],
			["n", "Press the processor into its socket on the board, then the memory into its slots."],
			["n", "Put the cards in the slots at the bottom of the board. A card brings its sockets with it: the case's back panel shows a connector only while the card that has it is in."],
			["n", "Slide the drives in at the front: the CD-ROM at the top, the 5.25 inch floppy under it, then a spare bay for a second CD-ROM or floppy drive, and the 3.5 inch floppy lower down."],
			["n", "Hard disks go in the two bays at the bottom. The power supply is the black block at the back; it cannot be taken out."],
			["n", "Put the side panel back."],
			["n", "Plug the monitor's cable into the video card's VGA socket, the keyboard and the mouse into the board's PS/2 sockets, and the mains lead into the inlet at the back."],
			["n", "See that the power supply's own switch, beside that inlet, is on: its I side pressed in. Off, the PC has no power at all."],
			["n", "Put a floppy or a disc in its drive and press the power button."],
			["figure", "case"],
		],
		[
			["h1", "Without a hard disk"],
			["p", "The PC runs what you put in it. The BIOS screen says so:"],
			["mono", "Hard disk not found, booting <name> directly"],
			["p", "Use this for games. A DOS game on a floppy image, a disc image of a Windows game, an archive in the PC's folder: it starts straight away, and nothing is written to a disk."],
			["h1", "With a hard disk"],
			["p", "The disk is one file, kept in the PC Disks folder of your data folder, so it survives taking the disk out of the case and putting it in another PC. The BIOS screen says:"],
			["mono", "Hard disk <name> found. Booting in normal mode"],
			["n", "Put in a hard disk, and the floppy or the disc you install from."],
			["n", "Start the PC. In the menu of the emulator choose to boot and install a new operating system, and follow the installer as on a real PC."],
			["n", "From then on choose to run the installed operating system. What you install stays on the disk."],
			["p", "A second hard disk can go in the other bay; the emulator lists every disk in it when you choose what to run."],
			["box", "To play without installing anything, take the hard disk out: that is direct emulation again."],
		],
		[
			["h1", "The BIOS screen and the sounds"],
			["p", "Switching on shows a text screen first, as an old PC did: the board, the processor, the memory, the drives it finds, and then how it will boot. You hear a beep, then the floppy drive checks its heads even when empty. The CD and floppy drives blink as they read. The amber light on the case shows hard disk activity. The fan hums at a low level for as long as the PC is on."],
			["h2", "Keyboard and mouse"],
			["b", "Every key and every mouse button is heard when it goes down; the space bar sounds different."],
			["b", "On a desktop, point at the PC or its keyboard and tap F3 or Scroll Lock: your real keyboard and mouse now control the PC. Hold F3 or Scroll Lock, or press Ctrl+F12, to let go. A quick tap of either is the computer's own key."],
			["h2", "If it will not start"],
			["b", "The message names the missing part: a processor, memory, a video card or the motherboard."],
			["b", "A floppy or a disc is refused when the drive for it is not in the case."],
			["b", "The side panel being on does not stop it running, but you cannot touch the parts until it is off."],
		],
		[
			["h1", "What a drive can read"],
			["p", "A PC that boots from its hard disk (Windows 98 and the like) only sees what a real PC would see in its drives: a disk image in the floppy drive, a disc image in the CD-ROM drive."],
			["box", "A .dosz or .zip game archive is NOT a disk. Windows cannot read it, in either drive. It is a DOS game packed with its own settings, and the emulator starts it as the game itself, never as a disk for Windows."],
			["h2", "To play a .dosz"],
			["n", "Put the .dosz in the floppy drive and press the power button."],
			["n", "With a hard disk that holds Windows, a RetroXR Startup Menu asks: 1. Start the .dosz game, 2. Start computer normally. Press a number, or Up/Down and Enter on the PC's own keyboard. After 30 seconds with no answer the computer starts normally."],
			["n", "The game starts directly, as on a games console, and its saves are kept with the game. The hard disk is left alone for that run, and the menu asks again next time."],
			["n", "With no hard disk in the case, or one with no system on it, there is nothing to ask: the game starts at once."],
			["h2", "What the floppy drive takes"],
			["b", "Disk images: .img, .ima, .vfd and .flp. A Windows 3.1 set's .flp files work as they are."],
			["b", "A .dosz or .zip put in the floppy drive of a PC with a hard disk says so on screen and is not read."],
			["b", "A disc image (.iso, .cue) goes in the CD-ROM drive, with the disc tray."],
		],
		[
			["h1", "Playing a ScummVM adventure"],
			["p", "Use the same PC tower as for DOS. Fit a CD-ROM drive and connect the monitor, keyboard and mouse. You can leave the hard disk in place."],
			["h2", "Prepare the game"],
			["n", "Download the ScummVM core in the Cores menu. The PC remembers separate core choices for DOS and ScummVM."],
			["n", "Put each game in its own folder under roms/scummvm. Keep all the game data together with a plain text .scummvm file containing the game ID."],
			["mono", "roms/scummvm/Monkey Island/monkey.scummvm"],
			["p", "For this example the file contains just monkey. Check that the filename does not end in .txt. A ZIP can also contain the marker and the game files."],
			["h2", "Start the adventure"],
			["n", "Insert the game disc in the CD-ROM tray, close it and switch on the tower."],
			["n", "If the Startup Menu appears, select Start ScummVM. With no installed OS and only this game inserted, it starts directly."],
			["box", "Choosing the adventure runs it with ScummVM. The installed operating system stays on the hard disk. To return to it, restart and choose the computer in the Startup Menu."],
		],
	]


static func text_of_blocks() -> String:
	var out := PackedStringArray()
	for page: Array in pages():
		for block: Array in page:
			out.append(str(block[1]))
	return "\n".join(out)


## The PDF's bytes.
static func build() -> PackedByteArray:
	var pdf := SimplePdf.new()
	pdf.title = TITLE
	for page: Array in pages():
		pdf.add_page(page)
	return pdf.to_bytes()


## The file the spawn menu opens: written into user://manuals/ when it is not there or is not this build's text. Empty on a failure.
static func ensure_file() -> String:
	var path := FOLDER.path_join(FILE_NAME)
	var bytes := build()
	if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path) == bytes:
		return path
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("[PcManual] could not write %s (error %d)" % [path, FileAccess.get_open_error()])
		return ""
	f.store_buffer(bytes)
	f.close()
	print("[PcManual] wrote %s (%d bytes, %d pages)" % [path, bytes.size(), pages().size()])
	return path
