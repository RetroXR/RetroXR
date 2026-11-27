extends Node

## Does an N64 cartridge's EEPROM, bound by its own memory id, reach the GAME on
## both cores, and does a save one core wrote read back on the other? (§2p)
##
## Needs a real core and Super Mario 64, so a probe, not a suite. ONE core and
## ONE leg per process (CLAUDE.md): run the legs in order, alternating cores.
##
##     "$godot" --headless --path RetroXR res://DevTools/cores/n64_shared_save_probe.tscn -- \
##         --root=<throwaway root holding cores/<core>_libretro.dll> --core=parallel_n64 \
##         --rom="<Super Mario 64 (USA).z64>" --eep=C:/tmp/sm64.eep --leg=write
##
## THE ORACLE IS THE GAME. Super Mario 64 reads all 512 bytes of its EEPROM at boot
## (save_file_load_all in the decomp) and checks every block's signature and
## checksum; a block that fails is erased and the EEPROM WRITTEN back. So:
##
##   write    no file: the core's blank EEPROM fails every check, the game formats
##            it, and the frontend must flush a .eep holding SM64's own signatures
##            ('DA' files, 'HI' menu). Proves a game's write reaches the file.
##   read     the .eep from a write leg (either core), file A given 5 stars and
##            valid checksums: if those bytes reached the game it finds every block
##            valid and writes NOTHING, so the file must come back byte for byte.
##            Had the core been handed nothing, it would see a blank and rewrite.
##   corrupt  the CONTROL for read: file A's checksums broken on purpose, so the
##            game must erase it and the file must change. Without this leg
##            "unchanged" could pass because nothing was ever written at all.
##   fallback as write, through a memory id the core does not answer: the bytes
##            then come from SAVE_RAM's EEPROM slice, which is how a buildbot core
##            without RetroXR's ids is served.
##
## Pass --frames to run longer (the default reaches the title screen).

const EEPROM_ID := 0x4000        # N64Card.MEMORY_EEPROM
const UNANSWERED_ID := 0x7F00    # no core answers it
const FILE_SIZE := 0x38          # struct SaveFile
const MENU_AT := 0x1C0           # struct MainMenuSaveData x2 after 4 files x2

var _lib: Libretro
var _core := ""
var _rom := ""
var _eep := ""
var _leg := "write"
var _frames := 0
var _target := 600
var _root := ""
var _expected := PackedByteArray()
var _stopping := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--core="):
			_core = s.trim_prefix("--core=")
		elif s.begins_with("--rom="):
			_rom = s.trim_prefix("--rom=")
		elif s.begins_with("--eep="):
			_eep = s.trim_prefix("--eep=")
		elif s.begins_with("--leg="):
			_leg = s.trim_prefix("--leg=")
		elif s.begins_with("--root="):
			_root = s.trim_prefix("--root=")
		elif s.begins_with("--frames="):
			_target = int(s.trim_prefix("--frames="))
	if _core.is_empty() or _rom.is_empty() or _eep.is_empty() or _root.is_empty():
		print("[n64save] SKIP: pass --root= --core= --rom= --eep= --leg=")
		get_tree().quit(2)
		return
	print("[n64save] core %s  leg %s  eep %s" % [_core, _leg, _eep])

	get_tree().create_timer(180.0).timeout.connect(func() -> void:
		print("[n64save] FAIL timeout")
		get_tree().quit(1))

	match _leg:
		"write", "fallback":
			DirAccess.remove_absolute(_eep)
		"read", "corrupt":
			if not _prepare_read(_leg == "corrupt"):
				get_tree().quit(1)
				return
		_:
			print("[n64save] FAIL unknown leg %s" % _leg)
			get_tree().quit(2)
			return

	_lib = Libretro.new()
	add_child(_lib)
	_lib.content_load_failed.connect(func(reason: String) -> void:
		print("[n64save] FAIL content_load_failed %s" % reason)
		get_tree().quit(1))
	# The block itself is kept nowhere, as RetroSystem runs an N64.
	_lib.SetSramPath("")
	var id := UNANSWERED_ID if _leg == "fallback" else EEPROM_ID
	_lib.SetSaveRegionPath(id, _eep, 0, 0x800)
	_lib.StartContent(_root, _core, _rom)


## Take a write leg's .eep and give file A five stars on Bob-omb Battlefield,
## both copies, checksums right (or deliberately wrong for the control).
func _prepare_read(broken: bool) -> bool:
	if not FileAccess.file_exists(_eep):
		print("[n64save] FAIL no %s: run a write leg first" % _eep)
		return false
	var b := FileAccess.get_file_as_bytes(_eep)
	if not _is_sm64_formatted(b):
		print("[n64save] FAIL %s does not hold SM64's own signatures" % _eep)
		return false
	for copy in 2:
		var at := copy * FILE_SIZE            # file A, copy 0 and its backup
		b[at + 0x0B] = 0x01                   # flags: SAVE_FLAG_FILE_EXISTS (big-endian u32 at 0x08)
		b[at + 0x0C] = 0x1F                   # courseStars[0]: five stars
		var sum := 0
		for i in FILE_SIZE - 2:
			sum += b[at + i]
		if broken:
			sum += 1
		b[at + 0x36] = (sum >> 8) & 0xFF
		b[at + 0x37] = sum & 0xFF
	var f := FileAccess.open(_eep, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()
	_expected = b
	print("[n64save] wrote file A = 5 stars%s" % (" with BROKEN checksums" if broken else ""))
	return true


func _is_sm64_formatted(b: PackedByteArray) -> bool:
	if b.size() < 0x200:
		return false
	var files_ok := b[0x34] == 0x44 and b[0x35] == 0x41      # 'DA'
	var menu_ok := b[MENU_AT + 0x1C] == 0x48 and b[MENU_AT + 0x1D] == 0x49   # 'HI'
	return files_ok and menu_ok


func _process(_d: float) -> void:
	if _lib == null or _stopping:
		return
	_frames += 1
	# The core's own frames: headless, the first ones are slow (pipelines build),
	# and the game must have reached its EEPROM check.
	if _frames % 300 == 0:
		print("[n64save] core frames %d" % _lib.GetFrameCount())
	if _lib.GetFrameCount() >= _target:
		_stopping = true
		print("[n64save] core frames %d; stopping" % _lib.GetFrameCount())
		_lib.StopContent()
		get_tree().create_timer(3.0).timeout.connect(_judge)


func _judge() -> void:
	var exists := FileAccess.file_exists(_eep)
	var b := FileAccess.get_file_as_bytes(_eep) if exists else PackedByteArray()
	var ok := false
	match _leg:
		"write", "fallback":
			ok = exists and b.size() == 0x800 and _is_sm64_formatted(b)
			print("[n64save] %s: %s (%d bytes, SM64's signatures %s)" % [_leg,
				"PASS" if ok else "FAIL", b.size(), "present" if _is_sm64_formatted(b) else "absent"])
		"read":
			ok = exists and b == _expected
			print("[n64save] read: %s (the game %s the save it was given)" % [
				"PASS" if ok else "FAIL", "kept" if ok else "REWROTE"])
		"corrupt":
			ok = exists and b != _expected
			print("[n64save] corrupt: %s (the game %s file A)" % [
				"PASS" if ok else "FAIL", "erased" if ok else "did NOT erase"])
	get_tree().quit(0 if ok else 1)
