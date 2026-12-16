## AvGraph — what is wired to what, asked once instead of worked out three times.
##
## A cable reports only its OWN cords, so a device told about a change by one lead
## used to learn nothing about the others. A console already worked around that by
## re-walking every port it owns (RetroSystem._all_links); the decks did not, so a
## deck fed by two leads had its whole routing overwritten by whichever of them
## resolved last — picture from one, sound from the other, and the loser silently
## dropped. The walk lives here now, and everything asks it the same way.
##
## Static, and there is no registry to keep in step: RcaPort puts every socket in
## its own group as it enters the tree, so the question is answered from the scene
## rather than from a cache that can drift out of date.
##
## ── Pass-throughs ────────────────────────────────────────────────────────────
## A device can stand in the MIDDLE of a signal: the 32X takes the console's A/V OUT
## into its A/V IN (Sega's Video Link Cable) and the set is cabled to the 32X's A/V
## OUT. It answers `av_through_in()`, `av_through_out()` and `av_passes()`
## (RetroExpansion through ExpansionAv), and every device but the pass-through itself
## sees it spliced out of the wiring, both ways:
##   * a SOURCE whose output reaches a pass-through's input is also given the
##     pass-through's onward links, with its own socket as their `out` -- so the
##     console resolves the set as its sink (AvSource) and the set files the console
##     on its input (TvPanel._input_for_device) with no code of their own;
##   * a SINK whose input is cabled to a pass-through's output sees the socket that
##     feeds the pass-through as the `out` instead -- the arcade cabinet's VIDEO IN
##     and the amplifier read their source off `out.get_device()`.
## Each spliced link names the pass-through it went through as `via`. A pass-through
## that is not passing (its own supply dead) or that nothing feeds is left as it is:
## its output's device is then the unit, which no sink takes a picture from. The
## pass-through itself reads its own sockets unspliced: it is asking which machine
## feeds it.
##
## The cord index carries over unchanged, which is right for the 32X: its two sockets
## and the console's are all MultiAvPorts, the same cord-to-signal map, and one mini-DIN
## lead between two of them carries all of it.
##
## ── A cord map: an adapter whose two sides number their cords differently ───
## The S-Video to phono adapter (SvideoRcaAdapter, 2026-12-16) takes an S-Video lead's
## mini-DIN, ONE cord carrying the picture, and sends it on as TWO phono plugs, luma and
## chroma: its own cords 0 and 1. It answers `av_cord_map()`, {its own cord: the cord in
## the SOURCE's numbering that carries that signal} ({0: 5, 1: 6}, MultiAvPort's luma and
## chroma), and a spliced link through it carries the mapped cord, so the console's
## socket answers channel_for() with luma on the yellow plug and chroma on the red. A
## pass-through with no map keeps the cord as it is. A pure function of the wiring: every
## peer derives the same graph. An adapter that is ITSELF a lead (it has links()) counts
## its own cords among its own links, since no socket of its own holds one of its plugs.
##
## ── A unit that takes the console's outputs over ────────────────────────────
## A console docked in a unit with A/V sockets of its own (the PC Engine in its CD-ROM²)
## is not a pass-through: no lead runs from the console to the unit. The unit's sockets
## answer get_device() with the console (DockAvPort), so they read as the console's
## own; and the console's real outputs are left out of every walk while the unit
## carries it (ExpansionDockAv.superseded), so a set on its RF OUT loses it.
##
## ── Several sockets through ──────────────────────────────────────────────────
## A pass-through can carry more than one socket on: the AV selector (AvSwitch)
## takes a phono trio per input and sends the SELECTED one's video, left and right
## on to its OUT trio, a jack per signal. Such a device answers `av_through_map()`,
## {output socket: the input socket it carries}, already empty for anything it is
## not passing (an input not selected); the 32X's single pair is read as a map of
## one. Every walk below goes through `through_map()`, and every one carries a
## `seen` set, so a chain of selectors works and two cabled into each other's inputs
## end the walk instead of looping.
class_name AvGraph


## Every link on every cable that touches `dev`, as {out, in, cord} dictionaries
## with the direction already resolved, and any pass-through spliced out (above).
## Duplicates are impossible — each cable is visited once — but a cord that reaches
## `dev` twice legitimately appears once per cable.
static func links_for(dev: Node3D) -> Array:
	var own := own_links(dev)
	if is_through(dev):
		return own
	var out: Array = []
	for link: Dictionary in own:
		var from := link["out"] as RcaPort
		var traced := _trace(from, int(link.get("cord", 0)), {})
		var origin := traced[0] as RcaPort
		if origin != from:
			var back := link.duplicate()
			back["out"] = origin
			back["cord"] = traced[1]
			back["via"] = from.get_device()
			out.append(back)
			continue
		out.append(link)
		if from.get_device() == dev:
			out.append_array(_onward(from, link["in"] as RcaPort, {}))
	return out


## The links on every cable seated in one of `dev`'s own sockets, nothing spliced.
static func own_links(dev: Node3D) -> Array:
	var out: Array = []
	if not is_instance_valid(dev) or not dev.is_inside_tree():
		return out
	var seen := {}
	# An in-line adapter that is a lead itself (SvideoRcaAdapter): its own cords, which
	# leave from a port no plug of its own is seated in.
	if is_through(dev) and dev.has_method("links"):
		seen[dev] = true
		for link: Dictionary in dev.call("links"):
			out.append(link)
	for node in dev.get_tree().get_nodes_in_group(RcaPort.GROUP):
		var port := node as RcaPort
		if port == null or port.get_device() != dev:
			continue
		var plug := port.seated_plug() as RcaPlug
		if plug == null or not is_instance_valid(plug.cable):
			continue
		if seen.has(plug.cable):
			continue
		seen[plug.cable] = true
		# Duck-typed, NOT `as CompositeCable`. RcaPlug.cable is a Node3D and
		# anything at all can be set as one — the RF switch is a DEVICE with two
		# captive leads that registers itself as its own plugs' cable — and a cast
		# that misses turns a perfectly good link list into a null dereference in
		# the routing hot path.
		if not plug.cable.has_method("links"):
			continue
		for link: Dictionary in plug.cable.call("links"):
			# A console docked in a unit that carries its picture (ExpansionDockAv: the
			# CD-ROM²) puts nothing out of its own sockets: the set is cabled to the unit.
			if ExpansionDockAv.superseded(link["out"] as RcaPort):
				continue
			out.append(link)
	return out


## Whether `dev` is a pass-through: it has an A/V IN that it carries on to an A/V OUT,
## or several inputs it carries one of (`av_through_map`).
static func is_through(dev: Node) -> bool:
	if not is_instance_valid(dev):
		return false
	if dev.has_method("av_through_map"):
		return true
	return dev.has_method("av_through_in") and dev.call("av_through_in") != null


## What `through` carries on right now, {output socket: input socket}: empty when it
## is not passing. A single A/V IN and OUT (the 32X) is a map of one.
static func through_map(through: Node) -> Dictionary:
	if not is_through(through):
		return {}
	if through.has_method("av_through_map"):
		return through.call("av_through_map")
	if not bool(through.call("av_passes")):
		return {}
	return {through.call("av_through_out"): through.call("av_through_in")}


## The output that is really sending what leaves `port`: the socket feeding the
## pass-through `port` is the output of, followed back through any chain of them,
## or `port` itself when it belongs to no pass-through, the pass-through is not
## passing, or nothing is cabled into it.
static func source_of(port: RcaPort) -> RcaPort:
	return _trace(port, 0, {})[0] as RcaPort


## source_of, and the cord the signal on `cord` leaving `port` is in the source's own
## numbering: [origin, cord], mapped at every pass-through that has a cord map.
static func _trace(port: RcaPort, cord: int, seen: Dictionary) -> Array:
	if port == null:
		return [port, cord]
	var through := port.get_device()
	if not is_through(through) or seen.has(through):
		return [port, cord]
	var map := through_map(through)
	if not map.has(port):
		return [port, cord]
	seen[through] = true
	var feed := feeding_at(through, map[port] as RcaPort)
	if feed == null:
		return [port, cord]
	return _trace(feed, map_cord(through, cord), seen)


## The cord a pass-through's own cord `cord` is in the numbering of what feeds it
## (av_cord_map), or `cord` itself for one with no map.
static func map_cord(through: Node, cord: int) -> int:
	if not is_instance_valid(through) or not through.has_method("av_cord_map"):
		return cord
	var map: Dictionary = through.call("av_cord_map")
	return int(map.get(cord, cord))


## The output cabled into a pass-through's A/V IN, or null.
static func feeding(through: Node3D) -> RcaPort:
	if not is_through(through) or not through.has_method("av_through_in"):
		return null
	return feeding_at(through, through.call("av_through_in") as RcaPort)


## The output cabled into `at`, one of `through`'s own input sockets, or null.
static func feeding_at(through: Node3D, at: RcaPort) -> RcaPort:
	if at == null:
		return null
	for link: Dictionary in own_links(through):
		if link["in"] == at and (link["out"] as RcaPort).get_device() != through:
			return link["out"] as RcaPort
	return null


## What `from` reaches beyond the input it is cabled to, when that input is a
## pass-through's: the pass-through's own onward links, re-sourced at `from`, and on
## through any pass-through those reach in turn.
static func _onward(from: RcaPort, to: RcaPort, seen: Dictionary) -> Array:
	var out: Array = []
	var through := to.get_device() if to != null else null
	if not is_through(through) or seen.has(through):
		return out
	var map := through_map(through)
	var outs: Array = []
	for o: Variant in map:
		if map[o] == to:
			outs.append(o)
	if outs.is_empty():
		return out
	seen[through] = true
	for link: Dictionary in own_links(through):
		if not outs.has(link["out"]):
			continue
		out.append({"out": from, "in": link["in"],
			"cord": map_cord(through, int(link.get("cord", 0))), "via": through})
		out.append_array(_onward(from, link["in"] as RcaPort, seen))
	return out
