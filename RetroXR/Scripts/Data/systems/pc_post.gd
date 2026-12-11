## PcPost — what the PC's power-on screen says before the core starts (docs/dev/pc.md, "The BIOS screen").
##
## Pure: a build (PcBuild's dictionary), the disks' descriptions and the boot media's name in, the lines of a POST out, in the
## manner of an Award/AMI BIOS of the late nineties but in plain words. The last lines are the decision the machine makes:
##
##   a disk with an OS       "Hard disk <details> found. Booting in normal mode"
##   a disk without one      "Hard disk <details> found, no operating system on it. Booting <media> directly"
##   no disk                 "Hard disk not found, booting <media> directly"
##   nothing to boot         an error that asks for a media
##
## The first is the real PC (an operating system installed on the disk, which stays), the others the "consolized" one that
## boots whatever is put in it (PcBoot decides which). The text is RetroXR's own: no vendor's name or logo.
class_name PcPost
extends RefCounted

const COLUMNS := 80
## A decision the player takes at the startup menu (PcBoot.needs_choice): the POST ends on the menu instead of a boot line.
const KIND_CHOICE := "choice"
const NO_MEDIA := "nothing (DOSBox Pure menu)"


## A catalog label without its kind ("CPU: Intel Pentium III 500" -> "Intel Pentium III 500").
static func plain(part_id: String) -> String:
	var label := PcPartCatalog.label_of(part_id)
	var cut := label.find(": ")
	return label.substr(cut + 2) if cut >= 0 else label


## The boot media's name as the screen says it: the file's name without folders or extension.
static func media_name(path: String) -> String:
	if path.is_empty():
		return NO_MEDIA
	return path.get_file().get_basename()


## The BIOS's copyright line, up to the year the player's clock says.
static func copyright_line(year := 0) -> String:
	return "Copyright 1984 - %d, RetroXR" % (year if year > 0 else int(Time.get_date_dict_from_system()["year"]))


## `disks`: one description per hard disk seated (a PcPost.disk_label). `media`: media_name().
static func lines(build: Dictionary, disks: Array, media: String, date_text := "", kind := "") -> Array[String]:
	var out: Array[String] = []
	out.append("RetroXR Modular BIOS v1.0, A Past Loss Preventer Ally")
	out.append(copyright_line())
	out.append("")
	var board := str(build.get("board", ""))
	out.append("%s BIOS Revision 1003" % (plain(board) if not board.is_empty() else "Unknown motherboard"))
	out.append("")
	var cpu := str(build.get("cpu", ""))
	out.append("%s Processor" % (plain(cpu) if not cpu.is_empty() else "No"))
	out.append("Memory Test : %dK OK" % (PcBuild.memory_mb(build) * 1024))
	out.append("")
	for id: Variant in build.get("cards", []):
		if PcPartCatalog.kind_of(str(id)) in ["video", "voodoo"]:
			out.append("Display adapter ... %s" % plain(str(id)))
	for id: Variant in build.get("cards", []):
		if PcPartCatalog.kind_of(str(id)) == "sound":
			out.append("Sound adapter ... %s" % plain(str(id)))
	out.append("Initialize Plug and Play Cards...")
	out.append("PNP Init Completed")
	out.append("")
	var cd := ""
	var floppies: Array[String] = []
	for id: Variant in build.get("drives", []):
		match PcPartCatalog.kind_of(str(id)):
			"cd":
				cd = plain(str(id))
			"floppy35", "floppy525":
				floppies.append(plain(str(id)))
	out.append("Detecting Primary Master   ... %s" % (str(disks[0]) if disks.size() > 0 else "None"))
	out.append("Detecting Primary Slave    ... %s" % (str(disks[1]) if disks.size() > 1 else "None"))
	out.append("Detecting Secondary Master ... %s" % (cd if not cd.is_empty() else "None"))
	out.append("Detecting Floppy drive A   ... %s" % (floppies[0] if floppies.size() > 0 else "None"))
	if floppies.size() > 1:
		out.append("Detecting Floppy drive B   ... %s" % floppies[1])
	out.append("")
	out.append_array(boot_lines(disks, media, kind))
	if not date_text.is_empty():
		out.append("")
		out.append(date_text)
	return out


## The decision, in the words the screen uses.
## `kind`: a PcBoot.KIND_*; "" keeps the earlier rule (a disk seated means normal mode).
static func boot_lines(disks: Array, media: String, kind := "") -> Array[String]:
	if kind == KIND_CHOICE:
		return ["Boot menu: this computer can start in more than one way."]
	if kind == PcBoot.KIND_NONE:
		return ["Boot error: no operating system on the hard disk and no media inserted.",
			"Insert a floppy disk or a CD-ROM, then switch the computer on again."]
	if kind == PcBoot.KIND_MEDIA and not disks.is_empty():
		return ["Hard disk %s found, no operating system on it. Booting %s directly" % [str(disks[0]), media]]
	if not disks.is_empty():
		return ["Hard disk %s found. Booting in normal mode" % str(disks[0])]
	return ["Hard disk not found, booting %s directly" % media]


## One disk as the POST names it: RetroXR's virtual drive, by the file's id and (once the file exists) its size.
static func disk_label(disk_id: String, file_bytes: int) -> String:
	var name := "RETROXR VHD-%s" % (disk_id.to_upper() if not disk_id.is_empty() else "NEW")
	if file_bytes > 0:
		return "%s (%d MB)" % [name, maxi(1, int(round(float(file_bytes) / 1048576.0)))]
	return name
