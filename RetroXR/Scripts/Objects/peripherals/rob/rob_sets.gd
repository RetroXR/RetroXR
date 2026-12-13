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
