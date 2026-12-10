## MediaSplitter — how many tapes, discs or cassettes a film, a season or an album
## takes, and which items go on which.
##
## By DURATION, never by size in megabytes: a tape holds minutes. Items stay in the
## order given (episodes in order, tracks in order) and are never cut — an episode
## or a song that does not fit what is left goes to the next carrier, and one longer
## than a whole carrier gets one to itself. A film is one item, so one carrier.
##
## Pure arithmetic (seconds in, groups out), so it is read in a test against real
## series (media_splitter_tests) rather than in a room. The capacities are what a
## real release of each kind held, calibrated on shows people know:
##   VHS       T-120 / T-160 / T-180 at standard play, 5 minutes kept free at the end
##   DVD       180 minutes (a dual-layer disc at series quality)
##   CD        80 minutes (the Red Book disc)
##   cassette  C120: two sides of 60, a track never across the turn
##   record    a 12" LP at 33 rpm: two sides of 22 (44 an LP), a track never across the turn
class_name MediaSplitter
extends RefCounted


const VHS := "vhs"
const DVD := "dvd"
const CD := "cd"
const CASSETTE := "cassette"
const RECORD := "record"

## The cassettes a set of tapes is put on, minutes (VCRTape.CASSETTES has more; these are
## the ones a series was sold on).
const VHS_TAPES: Array[int] = [120, 160, 180]
const VHS_FREE_MINUTES := 5
const DVD_MINUTES := 180
const CD_MINUTES := 80
const CASSETTE_SIDE_MINUTES := 60
## A 12" LP at 33 rpm keeps about 22 minutes a side at full quality.
const RECORD_SIDE_MINUTES := 22


## Cut `seconds` (one length per item, in play order) into carriers of `kind`.
## Each group is {from, count, seconds, capacity, side_b_from}: its items are
## from .. from+count-1; `capacity` is the tape or disc length in minutes it is made
## for (the SAME for every group of a split, so a boxed set matches); `side_b_from`
## is, for a cassette, how many of the group's items are on side A (-1 for the rest).
static func split(seconds: PackedFloat64Array, kind: String) -> Array[Dictionary]:
	if seconds.is_empty():
		return []
	match kind:
		VHS:
			return _split_tapes(seconds)
		DVD:
			return _fill(seconds, DVD_MINUTES * 60.0, DVD_MINUTES)
		CD:
			return _fill(seconds, CD_MINUTES * 60.0, CD_MINUTES)
		CASSETTE:
			return _split_sided(seconds, CASSETTE_SIDE_MINUTES)
		RECORD:
			return _split_sided(seconds, RECORD_SIDE_MINUTES)
	push_warning("[MediaSplitter] unknown kind '%s'" % kind)
	return []


## "Friends S1 - Tape 2 of 5": the title with its place in a set, or the title as it is
## for a single carrier.
static func part_title(title: String, kind: String, part: int, parts: int) -> String:
	if parts <= 1:
		return title
	var noun := "Disc"
	match kind:
		VHS:
			noun = "Tape"
		CD:
			noun = "Disc"
		CASSETTE:
			noun = "Cassette"
		RECORD:
			noun = "Record"
	return "%s - %s %d of %d" % [title, noun, part, parts]


# ── packing ──────────────────────────────────────────────────────────────────

## Sequential first-fit: items go on while they fit, then the next carrier. An item
## longer than the capacity is a carrier alone.
static func _fill(seconds: PackedFloat64Array, cap_seconds: float, capacity: int) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var from := 0
	var total := 0.0
	for i in seconds.size():
		if i > from and total + seconds[i] > cap_seconds:
			groups.append(_group(from, i - from, total, capacity))
			from = i
			total = 0.0
		total += seconds[i]
	groups.append(_group(from, seconds.size() - from, total, capacity))
	return groups


static func _group(from: int, count: int, total: float, capacity: int, side_b_from := -1) -> Dictionary:
	return {"from": from, "count": count, "seconds": total, "capacity": capacity, "side_b_from": side_b_from}


## The tape length that takes the fewest tapes, then the least tape in all. The
## whole set is on one length, which is what a boxed set is.
static func _split_tapes(seconds: PackedFloat64Array) -> Array[Dictionary]:
	var best: Array[Dictionary] = []
	var best_tapes := 1 << 30
	var best_minutes := 1 << 30
	for tape: int in VHS_TAPES:
		var groups := _fill(seconds, (tape - VHS_FREE_MINUTES) * 60.0, tape)
		var minutes := groups.size() * tape
		if groups.size() < best_tapes or (groups.size() == best_tapes and minutes < best_minutes):
			best = groups
			best_tapes = groups.size()
			best_minutes = minutes
	return best


## Each two-sided carrier (a cassette, an LP): two sides of at most `side_minutes`, the cut
## where the two are as even as they can be (a track is never across it). Items are added
## while a cut still keeps both sides within the limit.
static func _split_sided(seconds: PackedFloat64Array, side_minutes: int) -> Array[Dictionary]:
	var side := side_minutes * 60.0
	var groups: Array[Dictionary] = []
	var from := 0
	var count := 0
	while from + count < seconds.size():
		var trial := seconds.slice(from, from + count + 1)
		if count > 0 and _best_cut(trial)["longest"] > side:
			groups.append(_sided(seconds, from, count, side_minutes))
			from += count
			count = 0
			continue
		count += 1
	groups.append(_sided(seconds, from, count, side_minutes))
	return groups


static func _sided(seconds: PackedFloat64Array, from: int, count: int, side_minutes: int) -> Dictionary:
	var items := seconds.slice(from, from + count)
	var total := 0.0
	for s in items:
		total += s
	return _group(from, count, total, side_minutes * 2, int(_best_cut(items)["at"]))


## Where to cut `items` into side A and side B so the longer side is as short as it
## can be: {at: how many items on A, longest: seconds of the longer side}.
static func _best_cut(items: PackedFloat64Array) -> Dictionary:
	var total := 0.0
	for s in items:
		total += s
	var best_at := items.size()
	var best_longest := total
	var head := 0.0
	for at in range(1, items.size() + 1):
		head += items[at - 1]
		var longest := maxf(head, total - head)
		if longest < best_longest:
			best_longest = longest
			best_at = at
	return {"at": best_at, "longest": best_longest}
