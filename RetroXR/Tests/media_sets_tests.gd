## media_sets_tests — a season or a multi-disc album as a boxed set: which case holds how many
## discs, how a set bigger than the biggest case is split over boxes, and that every disc of a
## case's seats exists in the case's own contract (so the table cannot promise a seat the model
## lacks).
extends "res://Tests/test_suite.gd"


func _ready() -> void:
	suite_tag = "sets"
	_cases()
	_boxes()
	_contracts()
	_finish()


func _cases() -> void:
	var dvd := [1, 2, 3, 4, 5, 6]
	_eq(dvd.map(func(n: int) -> String: return str(MediaSets.case_for(MediaSplitter.DVD, n).variant)),
		["single", "double", "triple", "multi5", "multi5", "multi5"], "cases/a DVD set takes the smallest keep case that holds it")
	var cd := [1, 2, 3, 4, 5]
	_eq(cd.map(func(n: int) -> String: return str(MediaSets.case_for(MediaSplitter.CD, n).variant)),
		["single", "double", "fatbox4", "fatbox4", "fatbox4"], "cases/a CD set the smallest jewel case")
	_eq([MediaSets.capacity(MediaSplitter.DVD), MediaSets.capacity(MediaSplitter.CD), MediaSets.capacity(MediaSplitter.VHS)],
		[5, 4, 0], "cases/the biggest case of each, and none for a tape")
	_eq(MediaSets.case_for(MediaSplitter.VHS, 3), {}, "cases/a tape has no case")


func _boxes() -> void:
	var items := []
	for i in 7:
		items.append(i)
	var boxes := MediaSets.boxes(MediaSplitter.DVD, items)
	_eq(boxes.map(func(b: Array) -> int: return b.size()), [4, 3], "boxes/seven DVDs are a box of four and a box of three")
	_eq(boxes[0] + boxes[1], items, "boxes/in order, none lost")
	_eq(MediaSets.boxes(MediaSplitter.DVD, [1, 2, 3, 4, 5]).size(), 1, "boxes/five fit the one case")
	_eq(MediaSets.boxes(MediaSplitter.DVD, [1, 2, 3, 4, 5, 6]).map(func(b: Array) -> int: return b.size()), [3, 3],
		"boxes/six are two of three, not five and one")
	_eq(MediaSets.boxes(MediaSplitter.CD, [1, 2, 3, 4, 5]).map(func(b: Array) -> int: return b.size()), [3, 2], "boxes/five CDs are three and two")
	_eq(MediaSets.boxes(MediaSplitter.VHS, [1, 2, 3]).size(), 1, "boxes/tapes are not boxed here: one lot")
	_eq(MediaSets.boxes(MediaSplitter.DVD, []).size(), 0, "boxes/nothing is no box")
	_eq(MediaSets.box_title("Some Show - Season 1", 1, 1), "Some Show - Season 1", "boxes/one box is the set's own title")
	_eq(MediaSets.box_title("Some Show - Season 1", 2, 3), "Some Show - Season 1 (Box 2 of 3)", "boxes/several are numbered")


## The table's variants must have the seats it counts on.
func _contracts() -> void:
	for kind: String in [MediaSplitter.DVD, MediaSplitter.CD]:
		for row: Array in MediaSets.CASES[kind]:
			var contract := GameCaseModel.variant_contract(str(row[1]), str(row[2]))
			var seats: Array = contract.get("seats", [])
			_ok(seats.size() >= int(row[0]), "contracts/%s %s has %d seat(s), the table says %d" % [row[1], row[2], seats.size(), row[0]])
