## media_splitter_tests — how many tapes, discs and cassettes a film, a season or an
## album takes, against shows and records whose releases are known.
##
##   film/     a film is one carrier, however long
##   vhs/      seasons on T-120 / T-160 / T-180, episodes in order and never cut
##   dvd/      180 minutes a disc
##   cd/       80 minutes a disc, an album in two parts is two discs
##   cassette/ two sides of 60, the cut as even as it can be, a track never across it
##   record/   an LP: two sides of 22, the cut as even as it can be, a track never across it
##   labels/   "Show S1 - Tape 2 of 5"
extends "res://Tests/test_suite.gd"


func _ready() -> void:
	suite_tag = "split"
	_film()
	_vhs()
	_dvd()
	_cd()
	_cassette()
	_record()
	_labels()
	_finish()


## `count` runs of `minutes` each, as seconds.
func _run(count: int, minutes: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for i in count:
		out.append(minutes * 60.0)
	return out


func _counts(groups: Array[Dictionary]) -> Array:
	return groups.map(func(g: Dictionary) -> int: return int(g.count))


func _film() -> void:
	for kind: String in [MediaSplitter.VHS, MediaSplitter.DVD]:
		var groups := MediaSplitter.split(_run(1, 194.0), kind)
		_eq(groups.size(), 1, "film/ a film of 194 minutes is ONE %s, however long" % kind)
	_eq(MediaSplitter.split(PackedFloat64Array(), MediaSplitter.VHS).size(), 0, "film/ nothing in, nothing out")
	_eq(MediaSplitter.split(_run(1, 90.0), "laserdisc").size(), 0, "film/ a kind it does not know makes none")


func _vhs() -> void:
	# Sequential, no reordering: Friends S1, 24 x 22 minutes. T-160 (155 free): 7 episodes a tape.
	var friends := MediaSplitter.split(_run(24, 22.0), MediaSplitter.VHS)
	_eq(friends.size(), 4, "vhs/ Friends S1 (24 x 22 min) is 4 tapes")
	_eq(friends[0].capacity, 160, "vhs/ on T-160: the fewest tapes, then the least tape")
	_eq(_counts(friends), [7, 7, 7, 3], "vhs/ seven episodes a tape, the rest on the last")
	_eq(friends.map(func(g: Dictionary) -> int: return int(g.from)), [0, 7, 14, 21], "vhs/ in order, each from where the last ended")
	var capacities := {}
	for g: Dictionary in friends:
		capacities[g.capacity] = true
	_eq(capacities.size(), 1, "vhs/ the whole set is on one tape length")
	# 47-minute episodes: two on a T-120 (94), three on a T-160 (141): fewer tapes on T-160.
	var bb1 := MediaSplitter.split(_run(7, 47.0), MediaSplitter.VHS)
	_eq([bb1.size(), bb1[0].capacity], [3, 160], "vhs/ Breaking Bad S1 (7 x 47) is 3 tapes of T-160")
	_eq(_counts(bb1), [3, 3, 1], "vhs/ three episodes, three, one")
	_eq(MediaSplitter.split(_run(26, 45.0), MediaSplitter.VHS).size(), 9, "vhs/ Star Trek TNG S1 (26 x 45) is 9 tapes")
	_eq(MediaSplitter.split(_run(10, 57.0), MediaSplitter.VHS).size(), 4, "vhs/ Game of Thrones S1 (10 x 57) is 4 tapes on T-180")
	# An episode is never cut: a 100-minute one after 80 does not squeeze onto a T-120.
	var odd := PackedFloat64Array([80.0 * 60.0, 100.0 * 60.0])
	var two := MediaSplitter.split(odd, MediaSplitter.VHS)
	_ok(two.size() == 1 or int(two[0].count) == 1, "vhs/ an episode that does not fit is not cut: it goes to the next tape")
	# One longer than the longest tape is a tape alone.
	var long := MediaSplitter.split(PackedFloat64Array([30.0 * 60.0, 240.0 * 60.0, 30.0 * 60.0]), MediaSplitter.VHS)
	_eq(_counts(long), [1, 1, 1], "vhs/ a 4-hour item is a tape on its own, the rest around it")
	var total := 0
	for g: Dictionary in friends:
		total += int(g.count)
	_eq(total, 24, "vhs/ every episode is on a tape, once")


func _dvd() -> void:
	_eq(MediaSplitter.split(_run(24, 22.0), MediaSplitter.DVD).size(), 3, "dvd/ Friends S1 is 3 discs (8 episodes a disc)")
	_eq(MediaSplitter.split(_run(7, 47.0), MediaSplitter.DVD).size(), 3, "dvd/ Breaking Bad S1 is 3 discs (3 + 3 + 1)")
	_eq(MediaSplitter.split(_run(10, 57.0), MediaSplitter.DVD).size(), 4, "dvd/ Game of Thrones S1 is 4 discs")
	_eq(MediaSplitter.split(_run(26, 45.0), MediaSplitter.DVD).size(), 7, "dvd/ Star Trek TNG S1 is 7 discs")
	var one := MediaSplitter.split(_run(1, 81.0), MediaSplitter.DVD)
	_eq([one.size(), one[0].capacity], [1, 180], "dvd/ a short film is a disc of 180")
	_eq(MediaSplitter.split(_run(4, 45.0), MediaSplitter.DVD).size(), 1, "dvd/ exactly 180 minutes still fits one disc")
	_eq(MediaSplitter.split(_run(4, 45.1), MediaSplitter.DVD).size(), 2, "dvd/ a little over does not")


func _cd() -> void:
	var ten := _run(10, 7.5)
	var one := MediaSplitter.split(ten, MediaSplitter.CD)
	_eq([one.size(), one[0].capacity], [1, 80], "cd/ 75 minutes is one disc of 80")
	var two := MediaSplitter.split(_run(12, 7.5), MediaSplitter.CD)
	_eq([two.size(), _counts(two)], [2, [10, 2]], "cd/ an album of 90 minutes is two discs, never a track cut")
	_eq(MediaSplitter.split(_run(1, 95.0), MediaSplitter.CD).size(), 1, "cd/ one track longer than a disc is a disc alone")
	var album := MediaSplitter.split(PackedFloat64Array([40.0 * 60.0, 41.0 * 60.0]), MediaSplitter.CD)
	_eq(_counts(album), [1, 1], "cd/ 81 minutes in two tracks: the second is not squeezed on")


func _cassette() -> void:
	# 12 tracks of 4 minutes = 48: one cassette, the cut in the middle.
	var small := MediaSplitter.split(_run(12, 4.0), MediaSplitter.CASSETTE)
	_eq([small.size(), small[0].side_b_from], [1, 6], "cassette/ 48 minutes is one cassette, 6 tracks a side")
	# 10 tracks of 11 minutes = 110: one C120, 5 a side (55 each).
	var c120 := MediaSplitter.split(_run(10, 11.0), MediaSplitter.CASSETTE)
	_eq([c120.size(), c120[0].side_b_from, c120[0].capacity], [1, 5, 120], "cassette/ 110 minutes is one C120, 55 a side")
	# 130 minutes does not fit one: two cassettes.
	var two := MediaSplitter.split(_run(13, 10.0), MediaSplitter.CASSETTE)
	_eq(two.size(), 2, "cassette/ 130 minutes is two cassettes")
	var seen := 0
	for g: Dictionary in two:
		seen += int(g.count)
	_eq(seen, 13, "cassette/ every track is on one, once")
	# Uneven tracks: the cut keeps both sides as even as it can.
	var uneven := PackedFloat64Array([30.0 * 60.0, 5.0 * 60.0, 5.0 * 60.0, 5.0 * 60.0, 5.0 * 60.0, 5.0 * 60.0])
	var c := MediaSplitter.split(uneven, MediaSplitter.CASSETTE)
	_eq([c.size(), c[0].side_b_from], [1, 1], "cassette/ a 30-minute track alone on A against five 5s on B")
	var one_track := MediaSplitter.split(_run(1, 20.0), MediaSplitter.CASSETTE)
	_eq([one_track.size(), one_track[0].side_b_from], [1, 1], "cassette/ one song is on side A")
	# A song longer than a side is not cut and not lost.
	var epic := MediaSplitter.split(PackedFloat64Array([70.0 * 60.0, 5.0 * 60.0]), MediaSplitter.CASSETTE)
	var counted := 0
	for g: Dictionary in epic:
		counted += int(g.count)
	_eq(counted, 2, "cassette/ a track longer than a side keeps its place")


func _record() -> void:
	# 8 tracks of 5 minutes = 40: one LP, 4 a side (20 each, inside 22).
	var one := MediaSplitter.split(_run(8, 5.0), MediaSplitter.RECORD)
	_eq([one.size(), one[0].side_b_from, one[0].capacity], [1, 4, 44], "record/ 40 minutes is one LP, 4 tracks a side")
	# 9 tracks of 5 = 45: no cut keeps both sides inside 22, so a second LP.
	var two := MediaSplitter.split(_run(9, 5.0), MediaSplitter.RECORD)
	_eq(two.size(), 2, "record/ 45 minutes is two LPs")
	# 12 tracks of 4 = 48 is also two (24 a side is over 22), where a cassette takes it whole.
	var twelve := MediaSplitter.split(_run(12, 4.0), MediaSplitter.RECORD)
	_eq([twelve.size(), MediaSplitter.split(_run(12, 4.0), MediaSplitter.CASSETTE).size()], [2, 1],
		"record/ 48 minutes is two LPs where one cassette holds it")
	var seen := 0
	var longest_side := 0.0
	var starts := 0
	for g: Dictionary in twelve:
		seen += int(g.count)
		longest_side = maxf(longest_side, minf(float(g.seconds), 22.0 * 60.0))
		_eq(int(g.capacity), 44, "record/ every LP of a set is the same length")
		starts += int(g.from)
	_eq(seen, 12, "record/ every track is on one, once")
	# Where each LP's side B starts, in whole tracks, and no side over 22 minutes (4-minute tracks: 5 a side).
	for g: Dictionary in twelve:
		var n := int(g.count)
		_ok(int(g.side_b_from) > 0 and int(g.side_b_from) <= n and int(g.side_b_from) * 4 <= 22 and (n - int(g.side_b_from)) * 4 <= 22,
			"record/ each side of an LP is inside 22 minutes", str(g))
	# A track longer than a side is not cut and not lost.
	var epic := MediaSplitter.split(PackedFloat64Array([30.0 * 60.0, 5.0 * 60.0]), MediaSplitter.RECORD)
	var counted := 0
	for g: Dictionary in epic:
		counted += int(g.count)
	_eq(counted, 2, "record/ a track longer than a side keeps its place")
	_eq(MediaSplitter.part_title("Abbey Road", MediaSplitter.RECORD, 1, 2), "Abbey Road - Record 1 of 2", "record/ its place in a set")
	_ok(RemoteDownloads.is_audio(MediaSplitter.RECORD), "record/ is music: the music folder and audio files")


func _labels() -> void:
	_eq(MediaSplitter.part_title("Friends S1", MediaSplitter.VHS, 2, 5), "Friends S1 - Tape 2 of 5", "labels/ a tape in a set")
	_eq(MediaSplitter.part_title("Friends S1", MediaSplitter.DVD, 1, 3), "Friends S1 - Disc 1 of 3", "labels/ a disc in a set")
	_eq(MediaSplitter.part_title("OK Computer", MediaSplitter.CASSETTE, 2, 2), "OK Computer - Cassette 2 of 2", "labels/ a cassette")
	_eq(MediaSplitter.part_title("Titanic", MediaSplitter.VHS, 1, 1), "Titanic", "labels/ one carrier keeps the title as it is")
