## FirmwareRequirements — what each core needs in its system directory.
##
## Reads the firmware block every libretro .info file may carry:
##
##     firmware_count = 4
##     firmware0_desc = "scph5500.bin (PS1 JP BIOS)"
##     firmware0_path = "scph5500.bin"
##     firmware0_opt  = "true"
##     notes = "(!) scph5500.bin (md5): 8dd7d5296a650fac7319bce665a6a53c|..."
##
## `firmware*_path` is relative to the core's system dir, and often nested
## ("dolphin-emu/Sys/GC/USA/IPL.bin"). Joined onto CoreDownloadManager's
## per-core system dir it gives the absolute destination.
class_name FirmwareRequirements


## Optional files a core can run without. 143 of the 149 entries declared by a
## typical install are optional, so this is the common case, not the exception.
const OPTIONAL := "optional"
const REQUIRED := "required"


## Every firmware entry one core declares.
## Returns [{path, desc, optional: bool, md5s: PackedStringArray, is_dir: bool}], in the
## order the .info lists them. Empty when the core declares none.
static func for_core(core_name: String) -> Array[Dictionary]:
	return from_info(CoreInfoDatabase.shared().get_by_core_name(core_name))


## Same, from an already-loaded .info entry.
static func from_info(info: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if info.is_empty():
		return out

	var count := int(str(info.get("firmware_count", "0")))
	if count <= 0:
		return out

	var hashes := parse_notes_md5(str(info.get("notes", "")))

	for i in range(count):
		var path := str(info.get("firmware%d_path" % i, "")).strip_edges()
		if path.is_empty():
			continue
		if str(info.get("firmware%d_native" % i, "false")) == "true":
			path = native_library_path(path)
		out.append({
			"path": path,
			"desc": str(info.get("firmware%d_desc" % i, path)).strip_edges(),
			# Anything not explicitly "true" is required. A handful of .info
			# files omit _opt entirely, and those are all mandatory BIOSes.
			"optional": str(info.get("firmware%d_opt" % i, "false")) == "true",
			# Every version of the file the .info calls good; empty when it publishes none.
			"md5s": hashes.get(path, hashes.get(path.get_file(), PackedStringArray())),
			# pcsx2 declares "pcsx2/bios", a folder it only checks for existence.
			"is_dir": path.get_extension().is_empty(),
		})
	return out


## A `firmwareN_native` entry (RetroXR's .info addition, 00_example_libretro.info) is a
## native library the core dlopens from its system dir, written with the Windows name:
## PUAE's capsimg.dll is capsimg.so on every other platform (libretro-uae caps.c names
## it .so on macOS too). `os_name` defaults to this platform's; tests pass others.
## No md5 can be pinned for one: each platform's build differs.
static func native_library_path(path: String, os_name: String = OS.get_name()) -> String:
	if os_name == "Windows" or path.get_extension().to_lower() != "dll":
		return path
	return path.get_basename() + ".so"


## Pull the checksum table out of a `notes` value.
##
## 85 of the 306 .info files publish md5s, always as
##   (!) <name> (md5): <32 hex>
## with "|" separating lines.
##
## <name> is NOT consistently the firmware path: 182 entries key on the full
## path ("bk/B11M_BOS.ROM") but 53 key on the basename alone (ppsspp publishes
## "ppge_atlas.zim" for the path "PPSSPP/ppge_atlas.zim"). Callers must try the
## path first, then its basename.
##
## A file with several good versions lists them all in its one line, each hash
## followed by whatever says which it is (geargrafx's syscard2.pce, the Saturn's
## mpeg_card.bin):
##   (!) <name> (md5): <32 hex> (v2.0), <32 hex> (v2.1)
##
## Returns { name: PackedStringArray of lowercase md5s }.
static func parse_notes_md5(notes: String) -> Dictionary:
	var out: Dictionary = {}
	if notes.is_empty() or not notes.contains("(md5)"):
		return out

	var digest_re := RegEx.create_from_string("\\b[0-9a-fA-F]{32}\\b")
	for chunk: String in notes.split("|"):
		var marker := chunk.find("(md5)")
		if marker < 0:
			continue

		# Name sits between the "(!)" bullet and the "(md5)" marker. Paths
		# contain spaces ("Machines/Shared Roms/MSX.rom"), so take the whole
		# span rather than tokenising on whitespace.
		var name := chunk.substr(0, marker)
		var bullet := name.rfind("(!)")
		if bullet >= 0:
			name = name.substr(bullet + 3)
		name = name.strip_edges()
		if name.is_empty():
			continue

		var digests: PackedStringArray = out.get(name, PackedStringArray())
		for hit: RegExMatch in digest_re.search_all(chunk, marker + 5):
			digests.append(hit.get_string().to_lower())
		if not digests.is_empty():
			out[name] = digests
	return out


## Absolute path a firmware entry must end up at for `core_name` to find it.
static func destination(core_name: String, path: String) -> String:
	return CoreDownloadManager.default_system_dir(core_name).path_join(path)


# ── Installed cores ───────────────────────────────────────────────────────────

## Scan the cores dir: { systemid: [ {core_name, display_name}, ... ] }.
## A core can sit there under two naming conventions (bare and _android), so
## names are de-duplicated. Cores with no .info entry are grouped under
## "unknown" — the same convention the Manager tab uses.
##
## `cores_dir`, `suffixes` and `ext` default to this platform's own; a probe passes
## others to look at a folder, or to read the naming of a platform it is not on (a
## Quest's `mamearcade_libretro_android.so`).
static func installed_cores_by_system(cores_dir := "", suffixes := PackedStringArray(), ext := "") -> Dictionary:
	var by_system: Dictionary = {}
	var dir := DirAccess.open(CoreDownloadManager.default_cores_dir() if cores_dir.is_empty() else cores_dir)
	if dir == null:
		return by_system

	var db := CoreInfoDatabase.shared()
	var seen: Dictionary = {}
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var cn := "" if dir.current_is_dir() else CoreDownloadManager.core_name_from_lib_filename(fname, suffixes, ext)
		if not cn.is_empty() and not seen.has(cn):
			seen[cn] = true
			var info: Dictionary = db.get_by_core_name(cn)
			var sid: String = str(info.get("systemid", "")) if not info.is_empty() else ""
			if sid.is_empty():
				sid = "unknown"
			var entry := {
				"core_name": cn,
				"display_name": str(info.get("corename", cn)) if not info.is_empty() else cn,
			}
			# And under each platform a mod put on it (register_core_system), which
			# has a BIOS tile of its own showing only the files the mod declared.
			# Not under the .info's own secondaries: their firmware IS the parent
			# machine's, and one tile per core is the grid's rule.
			for for_sid: String in [sid] + CoreInfoDatabase.mod_systemids_of_core(cn):
				if not by_system.has(for_sid):
					by_system[for_sid] = []
				(by_system[for_sid] as Array).append(entry.duplicate())
		fname = dir.get_next()
	dir.list_dir_end()

	for sid: String in by_system:
		(by_system[sid] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a["display_name"]).naturalnocasecmp_to(str(b["display_name"])) < 0
		)
	return by_system
