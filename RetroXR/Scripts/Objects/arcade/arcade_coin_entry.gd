## ArcadeCoinEntry — a coin entry unit: the lit entry a coin goes in by and the coin mechanism behind it, as one thing that seats on the
## back of a cabinet's coin door, behind a slot (ArcadeCoinEntries). An operator opens the door, lifts it out and drops in another to
## set the slot for another currency (the owner, 2026-12-08: "entry + mechanism together", by hand or from the cabinet's menu). Every
## slot still takes every coin; the unit says which it is set for, in its window's print and on its mechanism's plate.
##
## One per coin kind (ArcadeCoins): the game's own models are built in RetroXR-models (generic/coin-entry) and copied to
## imported-assets/arcade/coin_entry/; a mod's coin may bring its own (ModApi.add_coin's "entry"), and one that does not wears the
## generic unit, printed COIN. The model's frame: +Z out of the entry's face, X to the right of a player facing it, the origin at the
## middle of the entry's back, where it seats on its door.
class_name ArcadeCoinEntry
extends XRToolsPickable

const GROUP := &"arcade_coin_entry"
## The spawn token of a unit: this and its coin kind ("coin_entry:us_quarter").
const SPAWN_PREFIX := "coin_entry:"
const GLB := "res://imported-assets/arcade/coin_entry/coin_entry_%s.glb"
## The kinds the game has a model for; any other (a mod's coin with no model of its own) wears the generic one.
const OWN_MODELS: Array[String] = [ArcadeCoins.TOKEN, ArcadeCoins.US_QUARTER, ArcadeCoins.JP_100_YEN]
const GENERIC := "generic"
## The slit's middle on the entry's face, in the unit's frame, and its length (build_entry.py: SLIT_X, ET, SLIT_L): where a coin goes in.
const SLIT := Vector3(-0.008646, 0.0, 0.0025)
const SLIT_LENGTH := 0.0284
## A mechanism is zinc and steel: about half a kilogram (a Coin Controls mech in a parts listing, 0.45 to 0.6 kg).
const MASS := 0.5

## Which coin it is set for.
var coin_kind := ArcadeCoins.TOKEN


## A unit for `kind` (the token's for an unknown one), not yet in the tree.
static func build(kind: String) -> ArcadeCoinEntry:
	if not ArcadeCoins.has_kind(kind):
		kind = ArcadeCoins.TOKEN
	var unit := ArcadeCoinEntry.new()
	unit.name = "CoinEntry"
	unit.coin_kind = kind
	unit.collision_layer = 4
	unit.collision_mask = 1 | 4
	unit.mass = MASS
	var pm := PhysicsMaterial.new()
	pm.friction = 0.7
	pm.bounce = 0.05
	unit.physics_material_override = pm
	var model := _instance_model(kind)
	model.name = "Model"
	unit.add_child(model)
	var box := _bounds(model)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position = box.get_center()
	unit.add_child(col)
	# What a pointer's ray meets (the desktop pointer and the laser look on layers 21 and 23, not the pickable layer): without it
	# the unit could be taken only by a hand (the owner, 2026-12-08: "can't seem to remove the coin mechanism with the desktop pointer").
	var pointer := StaticBody3D.new()
	pointer.name = "PointerArea"
	pointer.collision_layer = ArcadeCoinSlot.POINTABLE_LAYER
	pointer.collision_mask = 0
	var pcol := CollisionShape3D.new()
	pcol.name = "CollisionShape3D"
	pcol.shape = shape
	pcol.position = box.get_center()
	pointer.add_child(pcol)
	unit.add_child(pointer)
	var highlight := Node3D.new()
	highlight.name = "PickableHighlight"
	highlight.set_script(load("res://Scripts/Objects/highlights/pickable_highlight.gd"))
	unit.add_child(highlight)
	return unit


## The model a kind's unit wears: a mod's own, the game's, or the generic one; a box when none loads.
static func _instance_model(kind: String) -> Node3D:
	for path: String in [model_path(kind), GLB % GENERIC]:
		if not path.is_empty() and ResourceLoader.exists(path):
			var scene := load(path) as PackedScene
			if scene != null:
				var root := scene.instantiate() as Node3D
				if root != null:
					for m in root.find_children("*", "GeometryInstance3D", true, false):
						(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					return root
	var stand_in := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.037, 0.102, 0.107)
	stand_in.mesh = bm
	stand_in.position = Vector3(0.002, -0.031, -0.054)
	var holder := Node3D.new()
	holder.add_child(stand_in)
	return holder


## The model file for `kind`'s unit: a mod coin's own ("entry"), the game's, or "" (the generic one is worn).
static func model_path(kind: String) -> String:
	var own := str(ArcadeCoins.spec(kind).get("entry", "")) if ArcadeCoins.mod_kinds().has(kind) else ""
	if not own.is_empty():
		return own
	return GLB % kind if OWN_MODELS.has(kind) else ""


## The slit of `kind`'s unit, in the unit's frame: a mod's model may put it elsewhere ("entry_slit").
static func slit_of(kind: String) -> Vector3:
	if ArcadeCoins.mod_kinds().has(kind):
		var at: Variant = ArcadeCoins.spec(kind).get("entry_slit")
		if at is Vector3:
			return at
	return SLIT


## What the spawn menu and the cabinet's menu call a unit for `kind`.
static func label_for(kind: String) -> String:
	return "Coin Entry: %s" % str(ArcadeCoins.spec(kind).get("label", kind))


## Every kind a unit can be set for: the game's coins, then the mods'.
static func kinds() -> Array[String]:
	var out: Array[String] = [ArcadeCoins.US_QUARTER, ArcadeCoins.JP_100_YEN, ArcadeCoins.TOKEN]
	for k: Variant in ArcadeCoins.mod_kinds():
		out.append(str(k))
	return out


static func _bounds(node: Node3D) -> AABB:
	var out := AABB()
	var have := false
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var to_unit := node.transform * _to_ancestor(mi, node)
		var b := to_unit * mi.mesh.get_aabb()
		out = b if not have else out.merge(b)
		have = true
	return out if have else AABB(Vector3(-0.02, -0.08, -0.11), Vector3(0.04, 0.10, 0.115))


static func _to_ancestor(n: Node3D, ancestor: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != ancestor:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _ready() -> void:
	super()
	add_to_group(GROUP)
