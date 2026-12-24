## LoadingCardArt — the loading card's picture, drawn a stroke at a time.
##
## The headset's card is drawn twice over: by LoadingPanel's quads and labels in the room, and by this on a layer of
## its own (LoadingCardLayer), which goes on moving while the game is stuck. Both must look the same, so every place
## and size here is read from the panel's own nodes (`layout_of`) and never restated.
##
## `paint` runs on the drawing thread: it touches no node and only reads the state it is handed. What it draws on is
## anything with these methods, in the card's pixels (LoadingPanel.CARD_PIXEL_M each):
##
##     plate(key: String, draw: Callable)     what `draw` draws, kept until the key changes, under the rest
##     box(rect: Rect2, radius: float, color: Color)
##     words(text: String, x: float, middle: float, size: float, color: Color)     x is the left end
##     width_of(text: String, size: float) -> float
##     picture(path: String, from: Rect2i, to: Rect2, smooth: bool)
##
## LoadingCardCanvas is the headset's; loading_overlay_tests writes down what it is told, and loading_card_probe draws
## it in a window.
class_name LoadingCardArt
extends RefCounted

## One of the card's pixels in the room, LoadingPanel.CARD_PIXEL_M (loading_overlay_tests holds the two together).
const PIXEL_M := 0.0125
## The picture: the card, its shadow round it and the robot gamer standing on it.
const SIZE_PX := Vector2(608.0, 480.0)
## Its top edge and its distance, in the panel's Screen.
const TOP_M := 5.08
const AWAY_M := 10.0

const ROWS := {"BrandLabel": "dim", "TitleLabel": "text", "StatusLabel": "dim", "PercentLabel": "soft",
	"DetailLabel": "dim"}
const DOTS_MS := 350
## The shadow is this many boxes one inside the other.
const SHADOW_STEPS := 14


## The picture's size in the room, and its middle in the panel's Screen.
static func size_m() -> Vector2:
	return SIZE_PX * PIXEL_M


static func middle_m() -> Vector3:
	return Vector3(0.0, TOP_M - SIZE_PX.y * PIXEL_M * 0.5, -AWAY_M)


## Where everything stands on the panel, in the card's pixels from the picture's top left.
static func layout_of(screen: Node3D) -> Dictionary:
	var rows := {}
	for id: String in ROWS:
		var label := screen.get_node(id) as Label3D
		rows[id] = {"middle": (TOP_M - label.position.y) / PIXEL_M, "size": label.font_size * label.pixel_size / PIXEL_M,
			"tone": ROWS[id]}
	var card := screen.get_node("Card") as MeshInstance3D
	var look := (card.mesh as QuadMesh).material as ShaderMaterial
	return {
		"rows": rows,
		"brand": (screen.get_node("BrandLabel") as Label3D).text,
		"icon": _rect_of(screen.get_node("Icon") as MeshInstance3D),
		"bar": _rect_of(screen.get_node("ProgressBar") as MeshInstance3D),
		"gamer": _rect_of(screen.get_node("Gamer") as MeshInstance3D),
		"card": _rect(card.position, look.get_shader_parameter("card_size")),
		"radius": float(look.get_shader_parameter("radius")) / PIXEL_M,
		"border": float(look.get_shader_parameter("border")) / PIXEL_M,
		"shadow": float(look.get_shader_parameter("shadow")) / PIXEL_M,
		"shadow_alpha": float(look.get_shader_parameter("shadow_alpha")),
	}


static func _rect_of(quad: MeshInstance3D) -> Rect2:
	return _rect(quad.position, (quad.mesh as QuadMesh).size)


static func _rect(middle: Vector3, size: Vector2) -> Rect2:
	var px := size / PIXEL_M
	return Rect2(Vector2(SIZE_PX.x * 0.5 + middle.x / PIXEL_M, (TOP_M - middle.y) / PIXEL_M) - px * 0.5, px)


## The whole picture at `now_ms`. `state` is LoadingPanel._card_state().
static func paint(on: Object, state: Dictionary, now_ms: int) -> void:
	var layout: Dictionary = state["layout"]
	var tones: Dictionary = state["tones"]
	on.call("plate", "%s %s" % [layout["card"], tones], _paint_plate.bind(on, state))
	var gamer: Dictionary = state["gamer"]
	var px: Vector2i = gamer["size"]
	var frame := gamer_frame(gamer, maxi(now_ms - int(state["up_ms"]), 0) / 1000.0)
	on.call("picture", str(gamer["sheet"]), Rect2i(frame * px.x, 0, px.x, px.y), layout["gamer"], false)
	_words(on, layout, tones, "TitleLabel", str(state["title"]))
	_paint_status(on, state, now_ms)
	_words(on, layout, tones, "PercentLabel", str(state["percent"]))
	_words(on, layout, tones, "DetailLabel", str(state["detail"]))
	_paint_bar(on, layout["bar"], tones, float(state["progress"]), now_ms)


## The intro once from when the card went up, then the loop.
static func gamer_frame(gamer: Dictionary, seconds: float) -> int:
	var n := int(gamer["frames"])
	var intro := int(gamer["loop_from"])
	var i := int(seconds / float(gamer["frame_s"]))
	return i if i < intro else intro + (i - intro) % (n - intro)


## What does not move: loading_card.gdshader's shadow, border and surface, the logo, the wordmark, the bar's track.
static func _paint_plate(on: Object, state: Dictionary) -> void:
	var layout: Dictionary = state["layout"]
	var tones: Dictionary = state["tones"]
	var card: Rect2 = layout["card"]
	var radius: float = layout["radius"]
	# Each box adds what is missing to the shader's smoothstep at its edge, from the outside in.
	var there := 0.0
	for i in SHADOW_STEPS:
		var out := float(layout["shadow"]) * (1.0 - (i + 0.5) / SHADOW_STEPS)
		var want := (1.0 - smoothstep(0.0, float(layout["shadow"]), out)) * float(layout["shadow_alpha"])
		var add := (want - there) / (1.0 - there)
		there = want
		on.call("box", card.grow(out), radius + out, Color(0, 0, 0, add))
	on.call("box", card, radius, tones["border"])
	var border: float = layout["border"]
	on.call("box", card.grow(-border), radius - border, tones["card"])
	on.call("picture", str(state["logo"]), Rect2i(), layout["icon"], true)
	_words(on, layout, tones, "BrandLabel", str(layout["brand"]))
	var bar: Rect2 = layout["bar"]
	on.call("box", bar, bar.size.y * 0.5, tones["track"])


static func _words(on: Object, layout: Dictionary, tones: Dictionary, row: String, text: String) -> void:
	if text.is_empty():
		return
	var at: Dictionary = layout["rows"][row]
	var size: float = at["size"]
	var lines := text.split("\n")
	for i in lines.size():
		var x := (SIZE_PX.x - float(on.call("width_of", lines[i], size))) * 0.5
		var middle := float(at["middle"]) + (i - (lines.size() - 1) * 0.5) * size * 1.36
		on.call("words", lines[i], x, middle, size, tones[at["tone"]])


## The step and its walking dots, which must not move the words: placed as if all three were there.
static func _paint_status(on: Object, state: Dictionary, now_ms: int) -> void:
	var text := str(state["status"])
	var at: Dictionary = state["layout"]["rows"]["StatusLabel"]
	var size: float = at["size"]
	var x := (SIZE_PX.x - float(on.call("width_of", text + "...", size))) * 0.5
	var dots := (now_ms / DOTS_MS) % 4 if float(state["progress"]) < 1.0 else 0
	on.call("words", text + ".".repeat(dots), x, at["middle"], size, (state["tones"] as Dictionary)[at["tone"]])


## The filled part, never narrower than round, and the sheen crossing it (loading_progress.gdshader, whose 0.22 is
## mixed in linear light: 0.38 of white looks the same on a canvas).
static func _paint_bar(on: Object, bar: Rect2, tones: Dictionary, progress: float, now_ms: int) -> void:
	if progress <= 0.0:
		return
	var h := bar.size.y
	var w := maxf(bar.size.x * progress, h)
	on.call("box", Rect2(bar.position, Vector2(w, h)), h * 0.5, tones["fill"])
	var at := fmod(now_ms / 1000.0 * 0.4, 1.0) * (w + 96.0) - 48.0
	for i in 24:
		var off := (i - 11.5) * 4.0
		var x := at + off - 2.0
		if x < h * 0.5 or x + 4.0 > w - h * 0.5:
			continue
		on.call("box", Rect2(bar.position.x + x, bar.position.y, 4.0, h), 0.0, Color(1, 1, 1, exp(-pow(off / 28.0, 2.0)) * 0.38))
