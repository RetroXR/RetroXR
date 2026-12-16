## The two sets R.O.B. plays with, as the spawn menu hands them out: every piece of
## the set at once, set up as each game's manual lays it out when a robot stands
## near (the pieces keyed into its slots, the hands on its hands) and in a row in
## front of the menu when none does.
##   Gyro Set (Gyromite):  2 gyros parked in the holder (slots 4 and 5), the tray in
##                         slots 2 and 3, the spinner in slot 1, the gyro hands.
##   Block Set (Stack-Up): the five block trays in slots 1 to 5, the blocks in ONE
##                         stack on tray 3 in front of the robot, "from top to bottom
##                         ... red, white, blue, yellow and green" (the manual), the
##                         block hands.
class_name RobSets
extends RefCounted

const SETS := ["rob_gyro_set", "rob_block_set"]

## What a set's tile offers when it is held (SpawnCatalog row "variants"): the whole
## set first (a plain press, as the row comes), then each piece alone, for one lost
## or knocked under the couch. A piece comes to the hand; let go near R.O.B. it keys
## into its slot or slips onto its hand like any other (RobPiece.settle).
const GYRO_SET_PIECES: Array = [
	{"id": "set", "label": "Whole Gyro Set", "color": "#acaba7"},
	{"id": "gyro", "label": "Gyro", "color": "#acaba8"},
	{"id": "gyro_holder", "label": "Gyro Holder", "color": "#c9c7c1"},
	{"id": "gyro_tray", "label": "Gyro Tray", "color": "#828183"},
	{"id": "gyro_spinner", "label": "Gyro Spinner", "color": "#828183"},
	{"id": "gyro_hand_l", "label": "Gyro Hand (left)", "color": "#828183"},
	{"id": "gyro_hand_r", "label": "Gyro Hand (right)", "color": "#828183"},
]
const GYRO_SET_PIECES_HVC: Array = [
	{"id": "set", "label": "Whole Gyro Set", "color": "#e8e3d8"},
	{"id": "gyro", "label": "Gyro", "color": "#ece3be"},
	{"id": "gyro_holder", "label": "Gyro Holder", "color": "#eae0ba"},
	{"id": "gyro_tray", "label": "Gyro Tray", "color": "#76181e"},
	{"id": "gyro_spinner", "label": "Gyro Spinner", "color": "#76181e"},
	{"id": "gyro_hand_l", "label": "Gyro Hand (left)", "color": "#76181e"},
	{"id": "gyro_hand_r", "label": "Gyro Hand (right)", "color": "#76181e"},
]
const BLOCK_SET_PIECES: Array = [
	{"id": "set", "label": "Whole Block Set", "color": "#c4282c"},
	{"id": "block_red", "label": "Block (red)", "color": "#c4282c"},
	{"id": "block_white", "label": "Block (white)", "color": "#eceae2"},
	{"id": "block_blue", "label": "Block (blue)", "color": "#2452aa"},
	{"id": "block_yellow", "label": "Block (yellow)", "color": "#eec428"},
	{"id": "block_green", "label": "Block (green)", "color": "#2c9248"},
	{"id": "block_tray", "label": "Block Tray", "color": "#c9c7c1"},
	{"id": "block_hand_l", "label": "Block Hand (left)", "color": "#828183"},
	{"id": "block_hand_r", "label": "Block Hand (right)", "color": "#828183"},
]
const BLOCK_SET_PIECES_HVC: Array = [
	{"id": "set", "label": "Whole Block Set", "color": "#c4282c"},
	{"id": "block_red", "label": "Block (red)", "color": "#c4282c"},
	{"id": "block_white", "label": "Block (white)", "color": "#eceae2"},
	{"id": "block_blue", "label": "Block (blue)", "color": "#2452aa"},
	{"id": "block_yellow", "label": "Block (yellow)", "color": "#eec428"},
	{"id": "block_green", "label": "Block (green)", "color": "#2c9248"},
	{"id": "block_tray", "label": "Block Tray", "color": "#eae0ba"},
	{"id": "block_hand_l", "label": "Block Hand (left)", "color": "#76181e"},
	{"id": "block_hand_r", "label": "Block Hand (right)", "color": "#76181e"},
]
## A robot this near the spawn spot gets the set.
const NEAR := 2.0

const SCENES := {
	"rob_gyro": "res://Scenes/Objects/peripherals/rob/rob_gyro.tscn",
	"rob_gyro_holder": "res://Scenes/Objects/peripherals/rob/rob_gyro_holder.tscn",
	"rob_gyro_tray": "res://Scenes/Objects/peripherals/rob/rob_gyro_tray.tscn",
	"rob_gyro_spinner": "res://Scenes/Objects/peripherals/rob/rob_gyro_spinner.tscn",
	"rob_hand": "res://Scenes/Objects/peripherals/rob/rob_hand.tscn",
	"rob_block": "res://Scenes/Objects/peripherals/rob/rob_block.tscn",
	"rob_block_tray": "res://Scenes/Objects/peripherals/rob/rob_block_tray.tscn",
}


static func is_set(token: String) -> bool:
	return token.trim_suffix("_hvc") in SETS


## The set as the menu's tile shows it: every piece but the hands, laid out as they
## key round a robot (the robot left out), frozen, under one node never put in a
## room: the holder with its two gyros, the tray and the spinner; or the five block
## trays with the five blocks stacked on tray 3. Placed from the models' anchors
## alone (RobGeometry), so nothing needs to be in a tree first.
static func picture_piece(token: String) -> Node3D:
	var root := Node3D.new()
	root.name = "RobSetPicture"
	var hosts := {}
	var stack: RobPiece = null
	for row: Array in pieces(token):
		var piece := row[0] as RobPiece
		var role := str(row[1])
		if role == "hand":
			piece.free()
			continue
		piece.freeze = true
		piece.set_meta(&"rob_picture", true)
		if role == "slot":
			piece.transform = RobPrim.rest_xform(RobGeometry.ROB, "Slot%dAnchor" % piece.key_slot()) \
				* piece.anchor_local(piece.key_anchor()).affine_inverse()
			hosts[piece.key_slot()] = piece
			if piece is RobGyroHolder:
				hosts["holder"] = piece
		elif role.begins_with("gyro:"):
			var holder := hosts.get("holder") as RobPiece
			if holder != null:
				piece.transform = holder.transform * holder.anchor_local(role.substr(5))
		elif role.begins_with("stack:"):
			var under: RobPiece = stack if stack != null else hosts.get(3) as RobPiece
			var seat := "StackAnchor" if stack != null else "BlockSeatAnchor"
			if under != null:
				piece.transform = under.transform * under.anchor_local(seat)
			stack = piece
		root.add_child(piece)
	return root


## One piece of `token`'s set by its variant id (GYRO_SET_PIECES / BLOCK_SET_PIECES),
## made and not yet in a room, or null for "set" or an id no set has.
static func piece_for(token: String, piece_id: String) -> RobPiece:
	var variant := "hvc" if token.ends_with("_hvc") else "nes"
	var colors := ["red", "white", "blue", "yellow", "green"]
	match piece_id:
		"gyro": return make("rob_gyro", {"variant": variant})
		"gyro_holder": return make("rob_gyro_holder", {"variant": variant})
		"gyro_tray": return make("rob_gyro_tray", {"variant": variant})
		"gyro_spinner": return make("rob_gyro_spinner", {"variant": variant})
		"gyro_hand_l", "gyro_hand_r", "block_hand_l", "block_hand_r":
			var parts := piece_id.split("_")
			return make("rob_hand", {"variant": variant, "kind": parts[0], "side": parts[2]})
	# One tray, as the five real ones are one part; "block_tray_<n>" is what a menu
	# default kept before 2026-12-13 may still name.
	if piece_id == "block_tray" or piece_id.begins_with("block_tray_"):
		return make("rob_block_tray", {"variant": variant})
	if piece_id.begins_with("block_") and colors.has(piece_id.substr(6)):
		return make("rob_block", {"variant": variant, "block_color": colors.find(piece_id.substr(6))})
	return null


static func make(type: String, identity: Dictionary) -> RobPiece:
	var piece := (load(SCENES[type]) as PackedScene).instantiate() as RobPiece
	piece.apply_identity(identity)
	return piece


## The pieces of `token`'s set, made and not yet in a room: [[piece, role]] where
## role is how it goes on a robot ("slot", "seat:<i>", "hand").
static func pieces(token: String) -> Array:
	var variant := "hvc" if token.ends_with("_hvc") else "nes"
	var out: Array = []
	if token.begins_with("rob_gyro_set"):
		out.append([make("rob_gyro_spinner", {"variant": variant}), "slot"])
		out.append([make("rob_gyro_tray", {"variant": variant}), "slot"])
		out.append([make("rob_gyro_holder", {"variant": variant}), "slot"])
		out.append([make("rob_gyro", {"variant": variant}), "gyro:GyroSeat4Anchor"])
		out.append([make("rob_gyro", {"variant": variant}), "gyro:GyroSeat5Anchor"])
		for side: String in ["l", "r"]:
			out.append([make("rob_hand", {"variant": variant, "kind": "gyro", "side": side}), "hand"])
	else:
		for n in range(1, 6):
			out.append([make("rob_block_tray", {"variant": variant, "tray_slot": n}), "slot"])
		# Bottom first: green, yellow, blue, white, red (RobPrim.BLOCK_COLORS order
		# reversed), each on the one before.
		for level in 5:
			out.append([make("rob_block", {"variant": variant, "block_color": 4 - level}), "stack:%d" % level])
		for side: String in ["l", "r"]:
			out.append([make("rob_hand", {"variant": variant, "kind": "block", "side": side}), "hand"])
	return out


## Put `token`'s set into `room` at `at` (the spawn spot, facing the player):
## onto the nearest robot within NEAR, else in a row. Returns the pieces.
static func spawn(token: String, room: Node, at: Transform3D) -> Array[RobPiece]:
	var rob := nearest_rob(room, at.origin)
	var made := pieces(token)
	var out: Array[RobPiece] = []
	var trays: Dictionary = {}
	var stack: Array[RobPiece] = []
	var holder: RobGyroHolder = null
	var i := 0
	for row: Array in made:
		var piece := row[0] as RobPiece
		room.add_child(piece)
		piece.add_to_group("spawned")
		piece.global_transform = at * Transform3D(Basis.IDENTITY, Vector3((i - made.size() * 0.5) * 0.09, 0.02, 0))
		i += 1
		out.append(piece)
		if piece is RobGyroHolder:
			holder = piece
		if piece is RobBlockTray:
			trays[(piece as RobBlockTray).tray_slot] = piece
	if rob != null:
		for row: Array in made:
			var piece := row[0] as RobPiece
			var role := str(row[1])
			if role == "slot" and RobPiece.slot_taker(rob, piece.key_slots(), piece) == null:
				piece.key_into(rob, piece.key_slot())
			elif role == "hand" and rob.hand_on((piece as RobHandAttachment).side) == null:
				(piece as RobHandAttachment).attach_to(rob)
			elif role.begins_with("gyro:") and holder != null and holder.mode == RobPiece.KEYED:
				piece.seat_on(holder, role.substr(5))
			elif role.begins_with("stack:"):
				var tray := trays.get(3) as RobBlockTray
				if stack.is_empty() and tray != null and tray.mode == RobPiece.KEYED:
					piece.seat_on(tray, "BlockSeatAnchor")
					stack.append(piece)
				elif not stack.is_empty():
					piece.seat_on(stack.back(), "StackAnchor")
					stack.append(piece)
		print("[ROB] %s set up on %s" % [token, rob.name])
	else:
		print("[ROB] %s laid out: no R.O.B. within %.1f m" % [token, NEAR])
	return out


## Whether `token`'s set would go onto `rob` whole (spawn keys a piece only into a
## free slot and fits a hand only where none is): both sets use all five slots, so
## one piece already keyed in, or a hand already on, and the set is laid out beside
## it instead (in part). What the menu's green line asks (SpawnMenuSpawnView).
static func fits_on(token: String, rob: NesRob) -> bool:
	if rob == null or not is_set(token):
		return false
	var taker := RobPiece.slot_taker(rob, [1, 2, 3, 4, 5], null)
	if taker != null:
		return false
	return rob.hand_on("l") == null and rob.hand_on("r") == null


static func nearest_rob(room: Node, at: Vector3) -> NesRob:
	var best: NesRob = null
	var best_d := NEAR
	for n: Node in room.get_tree().get_nodes_in_group(NesRob.GROUP):
		var rob := n as NesRob
		if rob == null:
			continue
		var d := rob.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = rob
	return best
