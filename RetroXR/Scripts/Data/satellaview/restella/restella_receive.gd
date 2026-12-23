## ReStellaReceive -- what the "receiving broadcast" screen says while a BS-X waits for the schedule at power-on.
##
## A Super Famicom with a tuned Satellaview and a BS-X refreshes the schedule before it boots (ReStellaService
## receive_for_boot), for at most BOOT_WAIT_SECONDS, then boots on whatever the cache holds. This file is the rule,
## pure: which boots wait, which phase a fetched file belongs to, what each of the three phase lines and the 16-block
## bar show, and when the wait is over. ReStellaReceiveScreen only draws the answer.
##
## The phases are the refresh's own steps, in the words of a 1995 broadcast:
##   SIGNAL     the index and the station (is the satellite there at all)
##   TOWN NEWS  the weekly schedules (what the buildings air)
##   PROGRAMS   the catalog and the fallback, then the status computed from them, then the ROMs of the programmes on
##              air now that only the player's RomM holds (downloaded, made into translations), "RECEIVING 1/2"
## The state is a Dictionary fed by `note_fetch` (each file the worker asks for), `note_synced` (the fetch is over)
## and `note_finished` (the status landed too); then, for the ROMs on air, `note_rom_wanted` / `note_rom_progress` /
## `note_rom_ended` and `note_roms_settled` (the status after the last one landed), and `cancel` (power pressed again).
class_name ReStellaReceive
extends RefCounted

## The longest a power-on waits for the station; then the machine boots on the last broadcast received.
const BOOT_WAIT_SECONDS := 3.0
## The longest a power-on waits while the ROMs of the programmes on air come down from the player's RomM (a download
## does not fit BOOT_WAIT_SECONDS); then it boots on what is there, and what arrives later reaches the running town.
const ROM_WAIT_SECONDS := 60.0
## The shortest time the screen stays up, so a refresh with nothing due does not flash a single frame.
const MIN_SHOW_SECONDS := 1.0
const BLOCKS := 16

const SIGNAL := "signal"
const TOWN := "town"
const PROGRAMS := "programs"
## Top to bottom, as the screen lists them.
const PHASES: PackedStringArray = [SIGNAL, TOWN, PROGRAMS]
const LABELS := {SIGNAL: "SIGNAL", TOWN: "TOWN NEWS", PROGRAMS: "PROGRAMS"}

const DONE := "done"
const RUNNING := "running"
const WAITING := "waiting"


## Does this power-on wait for the broadcast? Only a BS-X boot (the `bsx` pairing) on a console a tuned Satellaview
## sits under, and never in a netplay session (every peer must start together).
static func wants_boot_refresh(ident: String, tuned_here: bool, netplay: bool) -> bool:
	return ident == "bsx" and tuned_here and not netplay


static func new_state() -> Dictionary:
	return {"seen": {}, "synced": false, "offline": false, "finished": false, "roms": {}, "ended": {},
		"settled": false, "cancelled": false}


## A ROM on air is coming from the player's RomM (`key` names one download or one MSU-1 pack): the wait goes on.
static func note_rom_wanted(state: Dictionary, key: String) -> void:
	var roms: Dictionary = state["roms"]
	if not roms.has(key):
		roms[key] = 0.0
		state["settled"] = false


static func note_rom_progress(state: Dictionary, key: String, fraction: float) -> void:
	var roms: Dictionary = state["roms"]
	if roms.has(key) and not (state["ended"] as Dictionary).has(key):
		roms[key] = clampf(fraction, 0.0, 1.0)


## That download is over, arrived or not.
static func note_rom_ended(state: Dictionary, key: String) -> void:
	if (state["roms"] as Dictionary).has(key):
		(state["roms"] as Dictionary)[key] = 1.0
		(state["ended"] as Dictionary)[key] = true


## Every ROM wanted has ended (a status may still have to make the translations).
static func roms_landed(state: Dictionary) -> bool:
	return (state["ended"] as Dictionary).size() >= (state["roms"] as Dictionary).size()


## The status asked for after the last ROM ended has landed: what came down is in it. Only once every one ended.
static func note_roms_settled(state: Dictionary) -> void:
	if roms_landed(state):
		state["settled"] = true


## ROMs on air are still coming (or still being made into translations): the longer wait applies.
static func fetching_roms(state: Dictionary) -> bool:
	return not (state["roms"] as Dictionary).is_empty() and not bool(state["settled"])


## Power pressed again while receiving: the wait ends now.
static func cancel(state: Dictionary) -> void:
	state["cancelled"] = true


## The phase the file at `rel` (a path in the station's API, as ReStellaCache names it) belongs to.
static func phase_of(rel: String) -> String:
	if rel == ReStellaCache.INDEX or rel == ReStellaCache.STATION:
		return SIGNAL
	if rel.begins_with("schedules/"):
		return TOWN
	return PROGRAMS


static func note_fetch(state: Dictionary, rel: String) -> void:
	(state["seen"] as Dictionary)[phase_of(rel)] = true


## The fetch is over; `report` is ReStellaSync.run's (offline when the station did not answer, not ok when nothing
## usable came).
static func note_synced(state: Dictionary, report: Dictionary) -> void:
	state["synced"] = true
	state["offline"] = bool(report.get("offline", false)) or not bool(report.get("ok", true))


static func note_finished(state: Dictionary) -> void:
	state["synced"] = true
	state["finished"] = true


## DONE, RUNNING or WAITING for each phase, in PHASES order.
static func phase_states(state: Dictionary) -> PackedStringArray:
	var seen: Dictionary = state["seen"]
	var synced := bool(state["synced"])
	var finished := bool(state["finished"])
	var sig := DONE if synced or seen.has(TOWN) or seen.has(PROGRAMS) else RUNNING
	var town := DONE if synced else (RUNNING if seen.has(TOWN) else WAITING)
	var progs := DONE if finished and not fetching_roms(state) \
		else (RUNNING if synced or seen.has(PROGRAMS) else WAITING)
	return PackedStringArray([sig, town, progs])


## "1/2": the ROM on air being received now and how many there are ("" when none comes from RomM).
static func rom_count_text(state: Dictionary) -> String:
	var total := (state["roms"] as Dictionary).size()
	if total == 0:
		return ""
	return "%d/%d" % [mini((state["ended"] as Dictionary).size() + 1, total), total]


## How far the ROMs on air have come, 0..1 (the mean of their downloads; 0 when none).
static func rom_fraction(state: Dictionary) -> float:
	var roms: Dictionary = state["roms"]
	if roms.is_empty():
		return 0.0
	var sum := 0.0
	for f: float in roms.values():
		sum += f
	return sum / float(roms.size())


## The word after a phase's label. Offline, the station's silence is said plainly and the rest is what was stored.
static func phase_word(phase: String, st: String, offline: bool) -> String:
	if offline and st == DONE:
		return "NO SIGNAL" if phase == SIGNAL else "STORED"
	match st:
		DONE:
			return "LOCKED" if phase == SIGNAL else "RECEIVED"
		RUNNING:
			return "SEARCHING..." if phase == SIGNAL else "RECEIVING..."
	return "WAITING"


## Lit blocks of the bar: five per phase done, two for one under way (the programs' line fills its last blocks as the
## ROMs on air come down), the whole bar once finished.
static func blocks(state: Dictionary) -> int:
	if bool(state["finished"]) and not fetching_roms(state):
		return BLOCKS
	var n := 0
	var sts := phase_states(state)
	for st: String in sts:
		n += 5 if st == DONE else (2 if st == RUNNING else 0)
	if fetching_roms(state):
		n += int(floor(3.0 * rom_fraction(state)))
	return mini(n, BLOCKS - 1)


## Over: power pressed again; while ROMs on air are still coming, ROM_WAIT_SECONDS; otherwise the time is up, or
## everything arrived and the screen has been seen.
static func should_boot(state: Dictionary, elapsed: float) -> bool:
	if bool(state["cancelled"]):
		return true
	if fetching_roms(state):
		return elapsed >= ROM_WAIT_SECONDS
	return elapsed >= BOOT_WAIT_SECONDS or (bool(state["finished"]) and elapsed >= MIN_SHOW_SECONDS)


## "WORLD SCHEDULE  WEEK 52" from the variant followed (ReStellaBios.WORLD / JAPAN, \"\" when not known yet) and the
## ISO week id (ReStellaSchedule.iso_week_id, "2026-W52").
static func schedule_line(variant: String, week_id: String) -> String:
	var head := "WORLD SCHEDULE" if variant == ReStellaBios.WORLD else ("JAPAN SCHEDULE" if variant == ReStellaBios.JAPAN \
		else "SCHEDULE")
	var w := week_id.get_slice("-W", 1)
	return head if w.is_empty() else "%s  WEEK %d" % [head, w.to_int()]


## Everything the screen draws: {schedule, blocks, lines: [{text, done}]}. `done` lines are green, the rest gold
## (offline ones too: what is shown is the stored broadcast, not a fresh one).
static func view(state: Dictionary, schedule: String) -> Dictionary:
	var lines: Array = []
	var sts := phase_states(state)
	for i in PHASES.size():
		var label := str(LABELS[PHASES[i]])
		var word := phase_word(PHASES[i], sts[i], bool(state["offline"]))
		if PHASES[i] == PROGRAMS and fetching_roms(state):
			word = "RECEIVING %s" % rom_count_text(state)
		lines.append({"text": "%s%s%s" % [label, " ".repeat(11 - label.length()), word],
			"done": sts[i] == DONE and not bool(state["offline"])})
	return {"schedule": schedule, "blocks": blocks(state), "lines": lines}
