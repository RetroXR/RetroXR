## A set of discs (a season on DVD, an album of several CDs) goes in ONE case that has
## a seat for each, as a boxed set does: the keep case's `double`, `triple` and `multi5`
## for DVDs, the jewel case's `double` and `fatbox4` for CDs. A set bigger than the
## biggest case is split EVENLY over as many cases as it takes (7 DVDs: a box of 4 and
## a box of 3), each titled "... (Box 1 of 2)".
##
## TODO: a disc binder (pages, two discs a page) for the very large sets, and a slipcase
## for a season of tapes / a cassette box; until then tapes and cassettes spawn loose.
class_name MediaSets
extends RefCounted

## kind -> [[largest set the variant holds, family, variant], ...] smallest first.
const CASES := {
	MediaSplitter.DVD: [[1, "keep", "single"], [2, "keep", "double"], [3, "keep", "triple"], [5, "keep", "multi5"]],
	MediaSplitter.CD: [[1, "jewel", "single"], [2, "jewel", "double"], [4, "jewel", "fatbox4"]],
}


## How many discs the biggest case of `kind` holds (0: that kind has no case).
static func capacity(kind: String) -> int:
	var rows: Array = CASES.get(kind, [])
	return int((rows.back() as Array)[0]) if not rows.is_empty() else 0


## {family, variant, seats} of the smallest case that holds `discs` of `kind`; the biggest when
## there are more (the caller splits first, `boxes`).
static func case_for(kind: String, discs: int) -> Dictionary:
	var rows: Array = CASES.get(kind, [])
	for row: Array in rows:
		if discs <= int(row[0]):
			return {"family": row[1], "variant": row[2], "seats": int(row[0])}
	if rows.is_empty():
		return {}
	var last: Array = rows.back()
	return {"family": last[1], "variant": last[2], "seats": int(last[0])}


## `items` split into as few boxes as `kind`'s biggest case allows, as even as can be, in order.
static func boxes(kind: String, items: Array) -> Array[Array]:
	var out: Array[Array] = []
	var cap := capacity(kind)
	if items.is_empty():
		return out
	if cap <= 0:
		out.append(items)
		return out
	var count := ceili(float(items.size()) / cap)
	var at := 0
	for i in count:
		# The first boxes take the extra one: 7 over 2 is 4 and 3.
		var take := items.size() / count + (1 if i < items.size() % count else 0)
		out.append(items.slice(at, at + take))
		at += take
	return out


## "Show - Season 1" for a set, "Show - Season 1 (Box 2 of 3)" for one of several boxes.
static func box_title(title: String, box: int, boxes_total: int) -> String:
	return title if boxes_total <= 1 else "%s (Box %d of %d)" % [title, box, boxes_total]
