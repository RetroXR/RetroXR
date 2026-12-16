## RoomAmbience — the room's own sound (the Starlight Arcade's rain and hum, the
## Chicago storm's wind) plays on one audio bus, "Ambience", so a view that puts
## the room away can silence it in one place.
##
## A room's ambient player calls `adopt(player)`. A view that wants it quiet takes
## a hold with `silence(owner, true)` and gives it back with `silence(owner, false)`;
## the bus is muted while anyone holds it (focus mode and desktop fullscreen both
## can, and either may end first). Machines, TVs and speakers are never on it.
class_name RoomAmbience
extends RefCounted

const BUS := &"Ambience"

static var _holders: Dictionary = {}


## The Ambience bus's index, made on first use (sending to Master).
static func bus_index() -> int:
	var idx := AudioServer.get_bus_index(BUS)
	if idx >= 0:
		return idx
	idx = AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, BUS)
	AudioServer.set_bus_send(idx, &"Master")
	AudioServer.set_bus_mute(idx, not _holders.is_empty())
	return idx


## Puts a room's ambient player on the Ambience bus.
static func adopt(player: Node) -> void:
	bus_index()
	player.set("bus", BUS)


## Takes (`quiet` true) or gives back `owner`'s hold on the silence.
static func silence(owner: StringName, quiet: bool) -> void:
	var was := not _holders.is_empty()
	if quiet:
		_holders[owner] = true
	else:
		_holders.erase(owner)
	var now := not _holders.is_empty()
	if now == was:
		return
	AudioServer.set_bus_mute(bus_index(), now)
	print("[Ambience] room sound %s (%s)" % ["silenced" if now else "back", owner])


static func is_silenced() -> bool:
	return not _holders.is_empty()
