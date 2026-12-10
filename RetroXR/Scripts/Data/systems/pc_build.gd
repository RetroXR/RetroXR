## PcBuild — what a modular PC's parts add up to (docs/dev/pc.md, Phase 3).
##
## Pure: it takes what is seated (a "build": the board, the processor, the memory sticks, the cards,
## the drives) and answers two things. WHAT IS MISSING OR WRONG, said as a POST would say it, so power-on
## can refuse with the list; and WHICH dosbox_pure OPTIONS the machine runs with, so the processor, the
## memory, the video and sound cards are what the core is told rather than what the player's last menu
## left. Nothing here knows a node: the case reads its zones into a build, this reads the build.
##
## A tower with NO board (the classic `pc_tower`, and every room saved before) is not a build at all:
## it pins nothing and runs on the core's own defaults, which is what they always did.
class_name PcBuild
extends RefCounted

## Build keys. `board`/`cpu`: a part id or "". `ram`/`cards`/`drives`: arrays of part ids.
const EMPTY := {"board": "", "cpu": "", "ram": [], "cards": [], "drives": []}

## The values dosbox_pure_memory_size offers (measured in the core's own binary: "none" disables
## extended memory; 16 is its default). Totals between two steps round DOWN: a machine never has more
## than its sticks add up to.
const MEMORY_STEPS: Array[int] = [4, 8, 16, 32, 48, 64, 96, 128, 224, 256, 512]


static func make(board := "", cpu := "", ram: Array = [], cards: Array = [], drives: Array = []) -> Dictionary:
	return {"board": board, "cpu": cpu, "ram": ram.duplicate(), "cards": cards.duplicate(), "drives": drives.duplicate()}


## The drive a machine's media needs: a disc system a CD-ROM, a 5.25 in system its floppy, the rest a 3.5 in.
static func drive_kind_for(systemid: String) -> String:
	if MediaDimensions.is_disc_system(systemid):
		return "cd"
	if MediaDimensions.uses_floppy_525(systemid):
		return "floppy525"
	return "floppy35"


## Total memory the sticks add up to, in MB, and the most the board can address.
static func memory_mb(build: Dictionary) -> int:
	var total := 0
	for id: Variant in build.get("ram", []):
		total += int(PcPartCatalog.field(str(id), "mb", 0))
	var board := str(build.get("board", ""))
	var cap := int(PcPartCatalog.field(board, "ram_max_mb", 0))
	return mini(total, cap) if cap > 0 else total


## dosbox_pure_memory_size's value for `mb` of RAM: the biggest step that fits, "none" below the first.
static func memory_option(mb: int) -> String:
	var best := ""
	for step: int in MEMORY_STEPS:
		if step <= mb:
			best = str(step)
	return best if not best.is_empty() else "none"


## What is wrong, as a POST would put it. Empty when the machine can start.
static func problems(build: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var board := str(build.get("board", ""))
	var cpu := str(build.get("cpu", ""))
	if board.is_empty():
		out.append("no motherboard")
		return out
	if cpu.is_empty():
		out.append("no processor")
	elif not (PcPartCatalog.field(board, "cpu_classes", []) as Array).has(PcPartCatalog.field(cpu, "cpu_class", "")):
		out.append("%s does not fit this motherboard" % PcPartCatalog.label_of(cpu))
	var ram: Array = build.get("ram", [])
	if ram.is_empty():
		out.append("no memory")
	else:
		var kind := str(PcPartCatalog.field(board, "ram_kind", ""))
		for id: Variant in ram:
			if str(PcPartCatalog.field(str(id), "ram_kind", "")) != kind:
				out.append("%s does not fit this motherboard" % PcPartCatalog.label_of(str(id)))
				break
	var has_video := false
	for id: Variant in build.get("cards", []):
		if PcPartCatalog.kind_of(str(id)) == "video":
			has_video = true
	if not has_video:
		out.append("no video card")
	return out


## POST's words for a list of problems: "POST: no processor, no memory". "" when there are none.
static func post_message(problem_list: Array[String]) -> String:
	return "" if problem_list.is_empty() else "POST: " + ", ".join(PackedStringArray(problem_list))


## The core options the build pins. Empty for a build with no board (the classic tower). Every option
## an installed part is silent about is pinned to its OFF value, so a card pulled between runs takes
## its hardware with it (the saved option file would otherwise keep it).
static func options(build: Dictionary) -> Dictionary:
	var out := {}
	if str(build.get("board", "")).is_empty():
		return out
	var cpu := str(build.get("cpu", ""))
	if not cpu.is_empty():
		out["dosbox_pure_cpu_type"] = str(PcPartCatalog.field(cpu, "cpu_type", "auto"))
		var cycles := str(PcPartCatalog.field(cpu, "cycles", "auto"))
		if cycles.is_valid_int():
			# A fixed rate is a promise the host has to keep (numeric cycles switch dosbox_pure's pacing off): where it cannot -- a slow host,
			# the interpreter under the SELinux pin -- the guest runs behind its own clock, Windows lags and the sound breaks up. "auto" with
			# the processor's figure as its LIMIT runs as fast as the host allows, never faster than the processor was.
			out["dosbox_pure_cycles"] = "auto"
			out["dosbox_pure_cycles_max"] = cycles
		else:
			out["dosbox_pure_cycles"] = cycles
			out["dosbox_pure_cycles_max"] = "none"
	# The core's own start-menu setting "exit emulator immediately after auto started game ends": a Windows shutdown, or a
	# game that was started by itself, ends the run (the room switches the PC off) instead of leaving the core's menu on screen.
	out["dosbox_pure_menu_time"] = "0"
	out["dosbox_pure_memory_size"] = memory_option(memory_mb(build))
	var video := ""
	var voodoo_mb := 0
	var sound := ""
	for id: Variant in build.get("cards", []):
		match PcPartCatalog.kind_of(str(id)):
			"video":
				if video.is_empty():
					video = str(id)
			"voodoo":
				voodoo_mb = maxi(voodoo_mb, int(PcPartCatalog.field(str(id), "voodoo_mb", 0)))
			"sound":
				if sound.is_empty():
					sound = str(id)
	if not video.is_empty():
		var machine := str(PcPartCatalog.field(video, "machine", "svga"))
		out["dosbox_pure_machine"] = machine
		if machine == "svga":
			out["dosbox_pure_svga"] = str(PcPartCatalog.field(video, "svga", "svga_s3"))
			out["dosbox_pure_svgamem"] = str(PcPartCatalog.field(video, "svgamem", "2"))
	out["dosbox_pure_voodoo"] = "%dmb" % voodoo_mb if voodoo_mb > 0 else "off"
	if sound.is_empty():
		out["dosbox_pure_sblaster_type"] = "none"
		out["dosbox_pure_gus"] = "false"
	else:
		out["dosbox_pure_sblaster_type"] = str(PcPartCatalog.field(sound, "sblaster", "sb16"))
		out["dosbox_pure_gus"] = "true" if bool(PcPartCatalog.field(sound, "gus", false)) else "false"
	return out


## What every motherboard carries on its own back edge: the PS/2 pair, the game port, two 9-pin serial ports (COM1, COM2) and the long
## 25-pin parallel port (LPT1): drawn and offered, nothing plugs into them yet.
const BOARD_CONNECTORS: Array[String] = ["ps2_keyboard", "ps2_mouse", "game_port", "serial_1", "serial_2", "parallel"]


## The connectors the build offers on the back panel, by name: the board's own I/O (PS/2 keyboard and mouse, the game
## port), each card's outputs. "Connectors live on the board and the cards, not the case."
static func connectors(build: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if str(build.get("board", "")).is_empty():
		return out
	out.append_array(BOARD_CONNECTORS)
	for id: Variant in build.get("cards", []):
		for o: Variant in PcPartCatalog.field(str(id), "outputs", []):
			if not out.has(str(o)):
				out.append(str(o))
	return out


## One line for a log or the options panel: what the machine is.
static func summary(build: Dictionary) -> String:
	if str(build.get("board", "")).is_empty():
		return "no motherboard"
	var parts: Array[String] = [PcPartCatalog.label_of(str(build["board"]))]
	var cpu := str(build.get("cpu", ""))
	parts.append(PcPartCatalog.label_of(cpu) if not cpu.is_empty() else "no CPU")
	parts.append("%d MB" % memory_mb(build))
	for id: Variant in build.get("cards", []):
		parts.append(PcPartCatalog.label_of(str(id)))
	return ", ".join(PackedStringArray(parts))
