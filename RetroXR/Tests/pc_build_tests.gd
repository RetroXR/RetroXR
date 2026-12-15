## pc_build_tests — the modular PC's parts and what they add up to (PcPartCatalog, PcBuild).
##
## The catalog is data and the build is arithmetic, which is exactly why a wrong row is silent: a
## processor row naming a dosbox_pure value the core does not offer is a core that quietly keeps its
## own, a board that takes a processor class no row has is a machine nothing can be built for. So the
## rows are held to the core's own vocabulary (read out of its binary, docs/dev/pc.md) and the build
## is held to the POST's wording and the option each part must end up as.
##
## No node, no core.
##
##   "$godot" --headless --path RetroXR res://Tests/pc_build_tests.tscn
extends "res://Tests/test_suite.gd"

const EXPECTED_CASES := 257

## What dosbox_pure 0.9.9 offers, from its OPTION TABLE (DevTools/cores/pc_options_probe asks the real core; the binary's
## strings had the ET names without their `svga_` prefix, which was wrong and silent).
const CPU_TYPES := ["auto", "386", "386_slow", "386_prefetch", "486_slow", "pentium_slow"]
const CYCLES := ["315", "1320", "2750", "4720", "7800", "13400", "26800", "77000", "200000", "500000", "1000000", "auto", "max"]
const SB_TYPES := ["sb16", "sbpro2", "sbpro1", "sb2", "sb1", "gb", "none"]
const SVGA := ["svga_s3", "vesa_nolfb", "vesa_oldvbe", "svga_et3000", "svga_et4000", "svga_paradise"]
const MACHINES := ["svga", "vga", "ega", "cga", "tandy", "hercules", "pcjr"]
const BUSES := ["isa", "pci"]


func _ready() -> void:
	suite_tag = "pcbuild"
	get_tree().create_timer(30.0).timeout.connect(func() -> void:
		push_error("[pcbuild] TIMEOUT")
		get_tree().quit(1))

	_group_catalog()
	_group_problems()
	_group_options()
	_group_misc()
	_eq(ForcedCoreOptions.dosbox_mouse("dosbox_pure", true), {"dosbox_pure_mouse_input": "virtual"}, "mouse/Quest sends relative movement and buttons")
	_eq(ForcedCoreOptions.dosbox_mouse("dosbox_pure", false), {}, "mouse/desktop keeps its input preference")
	_eq(ForcedCoreOptions.dosbox_mouse("scummvm", true), {}, "mouse/ScummVM has its own options")
	_group_selinux()

	_eq(_case_count(), EXPECTED_CASES, "suite/every case ran")
	_finish()


# ── catalog/ ──────────────────────────────────────────────────────────────────

func _group_catalog() -> void:
	for kind: String in PcPartCatalog.KINDS:
		_ok(not PcPartCatalog.of_kind(kind).is_empty(), "catalog/there is at least one %s" % kind)
	for id: String in PcPartCatalog.ids():
		var r := PcPartCatalog.row(id)
		_ok(PcPartCatalog.KINDS.has(str(r.get("kind", ""))), "catalog/%s has a known kind" % id)
		_ok(not str(r.get("label", "")).is_empty() and r.get("size") is Vector3, "catalog/%s has a label and a size" % id)
		var size: Vector3 = r["size"]
		_ok(size.x > 0.0 and size.y > 0.0 and size.z > 0.0 and size.length() < 0.4, "catalog/%s is a sane size" % id)
		match str(r["kind"]):
			"board":
				_ok(not (r["cpu_classes"] as Array).is_empty() and int(r["ram_slots"]) > 0 \
					and int(r["ram_max_mb"]) > 0 and not (r["slots"] as Array).is_empty(),
					"catalog/%s lists its processor classes, memory and card slots" % id)
				for bus: Variant in r["slots"]:
					_ok(BUSES.has(str(bus)), "catalog/%s slot bus '%s' is a bus" % [id, bus])
			"cpu":
				_ok(CPU_TYPES.has(str(r["cpu_type"])), "catalog/%s cpu_type %s is one the core offers" % [id, r["cpu_type"]])
				_ok(CYCLES.has(str(r["cycles"])), "catalog/%s cycles %s is one the core offers" % [id, r["cycles"]])
			"sound":
				_ok(SB_TYPES.has(str(r["sblaster"])), "catalog/%s sblaster %s is one the core offers" % [id, r["sblaster"]])
			"video":
				_ok(MACHINES.has(str(r["machine"])), "catalog/%s machine %s is one the core offers" % [id, r["machine"]])
				if str(r["machine"]) == "svga":
					_ok(SVGA.has(str(r["svga"])), "catalog/%s svga %s is one the core offers" % [id, r["svga"]])
	# A processor class every board can host, and a board for every class a processor has.
	var board_classes := {}
	for b: String in PcPartCatalog.of_kind("board"):
		for c: Variant in PcPartCatalog.field(b, "cpu_classes", []):
			board_classes[str(c)] = true
	for c: String in PcPartCatalog.of_kind("cpu"):
		_ok(board_classes.has(str(PcPartCatalog.field(c, "cpu_class", ""))), "catalog/a board takes %s's class" % c)
	# Memory a board can take: every stick kind has a board.
	var ram_kinds := {}
	for b: String in PcPartCatalog.of_kind("board"):
		ram_kinds[str(PcPartCatalog.field(b, "ram_kind", ""))] = true
	for r: String in PcPartCatalog.of_kind("ram"):
		_ok(ram_kinds.has(str(PcPartCatalog.field(r, "ram_kind", ""))), "catalog/a board takes %s's kind" % r)
	_ok(not PcPartCatalog.has("nope") and PcPartCatalog.row("nope").is_empty() and PcPartCatalog.kind_of("nope") == "",
		"catalog/an unknown id answers nothing, not an error")


# ── problems/ ─────────────────────────────────────────────────────────────────

func _good() -> Dictionary:
	return PcBuild.make("board_p5", "cpu_p5_133", ["ram_dimm_32", "ram_dimm_32"], ["video_s3_trio64", "sound_sb16"])


func _group_problems() -> void:
	_eq(PcBuild.problems(_good()), [] as Array[String], "problems/a complete Pentium build has none")
	_eq(PcBuild.problems(PcBuild.EMPTY), ["no motherboard"] as Array[String], "problems/nothing at all is no motherboard")
	var no_cpu := PcBuild.make("board_p5", "", ["ram_dimm_32"], ["video_s3_trio64"])
	_eq(PcBuild.problems(no_cpu), ["no processor"] as Array[String], "problems/no processor")
	var no_ram := PcBuild.make("board_p5", "cpu_p5_133", [], ["video_s3_trio64"])
	_eq(PcBuild.problems(no_ram), ["no memory"] as Array[String], "problems/no memory")
	var no_video := PcBuild.make("board_p5", "cpu_p5_133", ["ram_dimm_32"], ["sound_sb16"])
	_eq(PcBuild.problems(no_video), ["no video card"] as Array[String], "problems/no video card (a sound card is not one)")
	var all_missing := PcBuild.make("board_p5")
	_eq(PcBuild.problems(all_missing).size(), 3, "problems/a bare board lacks processor, memory and video at once")
	_eq(PcBuild.post_message(PcBuild.problems(all_missing)), "POST: no processor, no memory, no video card",
		"problems/POST names them all")
	_eq(PcBuild.post_message([] as Array[String]), "", "problems/a good build has no POST message")
	# A processor of another class, memory of another kind.
	var wrong_cpu := PcBuild.make("board_p5", "cpu_486dx33", ["ram_dimm_32"], ["video_s3_trio64"])
	_ok(PcBuild.problems(wrong_cpu).size() == 1 and "does not fit" in PcBuild.problems(wrong_cpu)[0],
		"problems/a 486 in a Pentium board does not fit")
	var wrong_ram := PcBuild.make("board_p5", "cpu_p5_133", ["ram_simm_8"], ["video_s3_trio64"])
	_ok(PcBuild.problems(wrong_ram).size() == 1 and "does not fit" in PcBuild.problems(wrong_ram)[0],
		"problems/a SIMM in a DIMM board does not fit")
	# Every board has a build that works, from its own parts.
	var by_board := {
		"board_486": PcBuild.make("board_486", "cpu_486dx33", ["ram_simm_8"], ["video_et4000"]),
		"board_p5": _good(),
		"board_p6": PcBuild.make("board_p6", "cpu_piii_500", ["ram_dimm_128"], ["video_s3_trio64"]),
	}
	for b: String in by_board:
		_eq(PcBuild.problems(by_board[b]), [] as Array[String], "problems/%s has a build that starts" % b)


# ── options/ ──────────────────────────────────────────────────────────────────

func _group_options() -> void:
	var o := PcBuild.options(_good())
	_eq(o["dosbox_pure_cpu_type"], "pentium_slow", "options/a Pentium is dosbox_pure's pentium_slow")
	_eq(o["dosbox_pure_cycles"], "auto", "options/a Pentium is not promised a fixed rate: the host sets the pace")
	_eq(o["dosbox_pure_cycles_max"], "77000", "options/and never faster than the 77000 cycles it was")
	var p3 := PcBuild.options(PcBuild.make("board_p6", "cpu_piii_500", ["ram_dimm_64"], ["video_s3_trio64"]))
	_eq(p3["dosbox_pure_cycles"], "auto", "options/a Pentium III is not promised a fixed 500000 cycles a millisecond: the host sets the pace")
	_eq(p3["dosbox_pure_cycles_max"], "500000", "options/and never faster than the processor was")
	_eq(o["dosbox_pure_memory_size"], "64", "options/two 32 MB sticks are 64")
	_eq(o["dosbox_pure_machine"], "svga", "options/a Trio64 is the svga machine")
	_eq(o["dosbox_pure_svga"], "svga_s3", "options/its chip")
	_eq(o["dosbox_pure_svgamem"], "2", "options/and its 2 MB")
	_eq(o["dosbox_pure_voodoo"], "off", "options/no Voodoo card pins the Voodoo off")
	_eq(o["dosbox_pure_menu_time"], "0", "options/the core exits when the game or Windows ends (the room switches the PC off)")
	_eq(o["dosbox_pure_sblaster_type"], "sb16", "options/a Sound Blaster 16 card")
	_eq(o["dosbox_pure_gus"], "false", "options/and no Gravis")
	# A pulled card takes its hardware with it.
	var bare := PcBuild.make("board_p5", "cpu_p5_133", ["ram_dimm_32"], ["video_s3_trio64"])
	_eq(PcBuild.options(bare)["dosbox_pure_sblaster_type"], "none", "options/no sound card is the core's 'none'")
	# A Voodoo adds itself, the biggest wins.
	var voodoo := PcBuild.make("board_p5", "cpu_p5_133", ["ram_dimm_32"], ["video_s3_trio64", "voodoo_4mb", "voodoo_12mb"])
	_eq(PcBuild.options(voodoo)["dosbox_pure_voodoo"], "12mb", "options/a Voodoo card pins its memory (the biggest of two)")
	var v8 := PcBuild.make("board_p5", "cpu_p5_133", ["ram_dimm_32"], ["video_s3_trio64", "voodoo_8mb"])
	_eq(PcBuild.options(v8)["dosbox_pure_voodoo"], "8mb", "options/an 8 MB Voodoo is 8mb")
	# A Gravis and a CGA card.
	var gus := PcBuild.make("board_486", "cpu_486dx2_66", ["ram_simm_16"], ["video_cga", "sound_gus"])
	var og := PcBuild.options(gus)
	_eq(og["dosbox_pure_gus"], "true", "options/a Gravis card turns the GUS on")
	_eq(og["dosbox_pure_sblaster_type"], "none", "options/and a Sound Blaster off")
	_eq(og["dosbox_pure_machine"], "cga", "options/a CGA card is the cga machine")
	_ok(not og.has("dosbox_pure_svga") and not og.has("dosbox_pure_svgamem"), "options/and pins no svga chip")
	_eq(og["dosbox_pure_cycles"], "auto", "options/a 486DX2-66 is 'auto' too")
	_eq(og["dosbox_pure_cycles_max"], "26800", "options/limited to its 26800 cycles")
	# Memory steps, rounded down, capped by the board.
	_eq(PcBuild.memory_option(0), "none", "memory/no sticks disable extended memory")
	_eq(PcBuild.memory_option(2), "none", "memory/2 MB is below the core's first step")
	_eq(PcBuild.memory_option(4), "4", "memory/4 MB")
	_eq(PcBuild.memory_option(12), "8", "memory/12 MB rounds down to 8")
	_eq(PcBuild.memory_option(16), "16", "memory/16 MB")
	_eq(PcBuild.memory_option(40), "32", "memory/40 MB rounds down to 32")
	_eq(PcBuild.memory_option(160), "128", "memory/160 MB rounds down to 128")
	_eq(PcBuild.memory_option(512), "512", "memory/512 MB, the most Windows 98 uses")
	var big := PcBuild.make("board_486", "cpu_486dx33", ["ram_simm_32", "ram_simm_32", "ram_simm_32", "ram_simm_32"], ["video_et4000"])
	_eq(PcBuild.memory_mb(big), 64, "memory/four 32 MB SIMMs are held to the 486 board's 64 MB")
	_eq(PcBuild.options(big)["dosbox_pure_memory_size"], "64", "memory/and the option says 64")
	_eq(PcBuild.options(PcBuild.EMPTY), {}, "options/no board pins nothing (the classic tower)")


# ── misc/ ─────────────────────────────────────────────────────────────────────

func _group_misc() -> void:
	_eq(PcBuild.drive_kind_for("win9x"), "cd", "drives/Windows 9x loads from a CD-ROM")
	_eq(PcBuild.drive_kind_for("win"), "cd", "drives/Windows loads from a CD-ROM")
	_eq(PcBuild.drive_kind_for("win3x"), "floppy35", "drives/Windows 3.x loads from a 3.5 in floppy")
	_eq(PcBuild.drive_kind_for("dos"), "floppy35", "drives/DOS loads from a 3.5 in floppy")
	_eq(PcBuild.drive_kind_for("scummvm"), "cd", "drives/ScummVM is a CD")
	var c := PcBuild.connectors(_good())
	_ok(c.has("ps2_keyboard") and c.has("ps2_mouse") and c.has("game_port"), "connectors/the board brings the PS/2 pair and the game port")
	_ok(c.has("serial_1") and c.has("serial_2") and c.has("parallel"), "connectors/and two serial ports and the parallel port")
	_ok(c.has("vga") and c.has("line_out"), "connectors/the cards bring VGA and line out")
	_ok(PcPartCatalog.of_kind("sound").all(func(i: String) -> bool: return not PcPartCatalog.field(i, "outputs", []).has("game_port")),
		"connectors/no sound card carries the game port: it is the board's")
	_ok(PcBuild.connectors(PcBuild.make("board_p5", "cpu_p5_133", ["ram_dimm_32"])).has("vga") == false,
		"connectors/no video card, no VGA socket")
	_eq(PcBuild.connectors(PcBuild.EMPTY), [] as Array[String], "connectors/no board, no sockets at all")
	_ok("Pentium" in PcBuild.summary(_good()) and "64 MB" in PcBuild.summary(_good()), "summary/names the CPU and the memory")


# ── selinux/ ──────────────────────────────────────────────────────────────────

## The Windows 98 installer crashed the whole app on Fedora: SELinux (enforcing, selinuxuser_execheap off) refuses the dynamic CPU
## core's heap code. The policy is read from the kernel's two files; the core is pinned to its interpreter only then.
func _group_selinux() -> void:
	_ok(ForcedCoreOptions.blocks_execheap("1\n", "0 0\n"), "selinux/enforcing with the boolean off blocks it")
	_ok(not ForcedCoreOptions.blocks_execheap("1", "1 1"), "selinux/enforcing with the boolean on does not")
	_ok(not ForcedCoreOptions.blocks_execheap("0", "0 0"), "selinux/permissive does not block")
	_ok(not ForcedCoreOptions.blocks_execheap("", ""), "selinux/no SELinux (no files) does not block")
	_ok(not ForcedCoreOptions.blocks_execheap("1", ""), "selinux/a missing boolean is not a block")
	_eq(ForcedCoreOptions.dosbox_cpu_core("mgba"), {}, "selinux/another core is never pinned")
	var pinned := ForcedCoreOptions.dosbox_cpu_core("dosbox_pure")
	_ok(pinned.is_empty() or pinned == {"dosbox_pure_cpu_core": "normal"}, "selinux/dosbox_pure is pinned to the interpreter or left alone")
	_eq(pinned.is_empty(), not ForcedCoreOptions.selinux_blocks_execheap(), "selinux/the pin follows the policy of this machine")
	_ok(not PcBuild.options(PcPresets.build_of("win9x")).has("dosbox_pure_cpu_core"), "selinux/a PC build never pins the CPU core itself")
	# The real read: a kernel file reports a length of 0, and the first version read nothing from one, so the pin never applied.
	if OS.get_name() == "Linux" and FileAccess.file_exists("/proc/sys/kernel/ostype"):
		_eq(ForcedCoreOptions._read_small("/proc/sys/kernel/ostype"), "Linux", "selinux/a kernel file (reported length 0) is read, not skipped")
	else:
		# Counted all the same, so the suite has one case count on every platform.
		_ok(true, "selinux/no kernel file to read on this platform")
